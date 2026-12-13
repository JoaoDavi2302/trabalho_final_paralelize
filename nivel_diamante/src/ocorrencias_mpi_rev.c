// Versao OpenMPI revisada (Nivel Diamante - Desafio 3).
// Uso: mpirun -np P ./bin/openmpi_rev entrada.csv saida.csv
//
// Alteracao isolada em relacao a versao inicial (nivel_ouro/src/ocorrencias_mpi.c):
// substituicao do MPI_Scatterv unico de toda a fatia por distribuicao em blocos
// (chunked MPI_Scatterv) de tamanho BLOCO_POR_RANK registros por processo, usando
// buffer v_local pequeno e reutilizavel (~768 KiB/rank para 65536 registros,
// cabendo folgadamente na cache L3 de 32 MiB do ambiente oficial; 6 MiB totais
// em p=8) e mantendo MPI_IN_PLACE no rank 0.
// O tipo derivado, o trabalho computacional (processa), o MPI_Reduce unico final
// e a janela de cronometragem permanecem equivalentes a versao inicial.
#include "entrada.h"
#include "ocorrencias.h"
#include <mpi.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef BLOCO_POR_RANK
#define BLOCO_POR_RANK 65536
#endif

_Static_assert(BLOCO_POR_RANK > 0, "BLOCO_POR_RANK deve ser positivo");

// Garante layout contiguo de 90 int64_t na matriz para reducao direta
_Static_assert(sizeof(Celula) == 3 * sizeof(int64_t),
               "Celula deve conter 3 campos int64_t contiguos");
_Static_assert(sizeof(Celula[N_TIPOS][N_REGIOES]) ==
                   N_TIPOS * N_REGIOES * 3 * sizeof(int64_t),
               "Matriz de celulas deve ser contigua em memoria");

// Cria tipo derivado MPI correspondente a struct Entrega (identico a versao inicial)
static MPI_Datatype cria_tipo_entrega(void) {
  int blocklengths[7] = {1, 1, 1, 1, 1, 1, 1};
  MPI_Aint displs[7] = {
      offsetof(Entrega, id), offsetof(Entrega, dias),
      offsetof(Entrega, regiao), offsetof(Entrega, volume),
      offsetof(Entrega, prazo_dias), offsetof(Entrega, tentativas),
      offsetof(Entrega, status),
  };
  MPI_Datatype types[7] = {MPI_INT32_T, MPI_INT16_T, MPI_UINT16_T, MPI_UINT8_T,
                           MPI_UINT8_T, MPI_UINT8_T, MPI_UINT8_T};

  MPI_Datatype tipo_base, tipo_entrega;
  MPI_Type_create_struct(7, blocklengths, displs, types, &tipo_base);
  MPI_Type_create_resized(tipo_base, 0, sizeof(Entrega), &tipo_entrega);
  MPI_Type_commit(&tipo_entrega);
  MPI_Type_free(&tipo_base);
  return tipo_entrega;
}

// Percorre a fatia local de entregas e acumula na matriz local (identico a versao inicial)
static void processa(const Entrega *v, int n, Celula M[N_TIPOS][N_REGIOES]) {
  for (int i = 0; i < n; i++) {
    int tipo = classifica(&v[i]);
    int atraso = calcula_atraso(&v[i]);
    int64_t custo = calcula_custo(&v[i], tipo, atraso);
    Celula *c = &M[tipo][v[i].regiao];
    c->contagem += 1;
    c->soma_atraso += atraso;
    c->custo_reais += custo;
  }
}

int main(int argc, char **argv) {
  int rank = 0, size = 1;
  MPI_Init(&argc, &argv);
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);
  MPI_Comm_size(MPI_COMM_WORLD, &size);

  // Leitura centralizada no rank 0, fora do cronometro
  int n = 0;
  int ok = 1;
  Entrega *v = NULL;
  if (rank == 0) {
    if (argc != 3) {
      fprintf(stderr, "uso: %s entrada.csv saida.csv\n", argv[0]);
      ok = 0;
    } else {
      v = le_entregas(argv[1], &n);
      if (v == NULL || n <= 0) {
        fprintf(stderr, "entrada vazia ou invalida\n");
        free(v);
        v = NULL;
        ok = 0;
      }
    }
  }

  // Propaga falha de argumentos ou leitura para encerramento limpo em todos os ranks
  MPI_Bcast(&ok, 1, MPI_INT, 0, MPI_COMM_WORLD);
  if (!ok) {
    MPI_Finalize();
    return 1;
  }

  MPI_Datatype mpi_entrega = cria_tipo_entrega();

  // Alinha todos os processos antes de iniciar a cronometragem
  MPI_Barrier(MPI_COMM_WORLD);
  double t_ini = MPI_Wtime();

  // Difunde N para coordenar as rodadas de blocos sem comunicacao extra de controle
  MPI_Bcast(&n, 1, MPI_INT, 0, MPI_COMM_WORLD);

  int64_t bloco_global64 = (int64_t)BLOCO_POR_RANK * (int64_t)size;
  int bloco_global = (bloco_global64 > (int64_t)n) ? n : (int)bloco_global64;

  // Alocacao unica: metadados no rank 0 e buffer reutilizavel pequeno nos ranks > 0
  int *sendcounts = NULL;
  int *displs = NULL;
  Entrega *v_local = NULL;

  if (rank == 0) {
    sendcounts = malloc((size_t)size * sizeof(int));
    displs = malloc((size_t)size * sizeof(int));
    if (sendcounts == NULL || displs == NULL) {
      fprintf(stderr, "erro de alocacao no rank 0\n");
      MPI_Abort(MPI_COMM_WORLD, 1);
    }
  } else {
    int max_por_rank = (n + size - 1) / size;
    int cap_local = (max_por_rank < BLOCO_POR_RANK) ? max_por_rank : BLOCO_POR_RANK;
    if (cap_local > 0) {
      v_local = malloc((size_t)cap_local * sizeof(Entrega));
      if (v_local == NULL) {
        fprintf(stderr, "erro de alocacao no rank %d\n", rank);
        MPI_Abort(MPI_COMM_WORLD, 1);
      }
    }
  }

  // Matriz local acumula todas as rodadas e e reduzida uma unica vez ao final
  Celula M_local[N_TIPOS][N_REGIOES];
  memset(M_local, 0, sizeof M_local);

  // Distribuicao e processamento em blocos (chunked MPI_Scatterv)
  int offset = 0;
  while (offset < n) {
    int restante = n - offset;
    int rodada = (restante < bloco_global) ? restante : bloco_global;

    int base = rodada / size;
    int resto = rodada % size;
    int meu_count = base + (rank < resto ? 1 : 0);

    if (rank == 0) {
      for (int r = 0; r < size; r++) {
        sendcounts[r] = base + (r < resto ? 1 : 0);
        displs[r] = r * base + (r < resto ? r : resto);
      }
      // Rank 0 usa MPI_IN_PLACE e processa sua fatia diretamente em v + offset
      MPI_Scatterv(v + offset, sendcounts, displs, mpi_entrega, MPI_IN_PLACE, 0,
                   mpi_entrega, 0, MPI_COMM_WORLD);
      processa(v + offset, meu_count, M_local);
    } else {
      MPI_Scatterv(NULL, NULL, NULL, mpi_entrega, v_local, meu_count,
                   mpi_entrega, 0, MPI_COMM_WORLD);
      processa(v_local, meu_count, M_local);
    }

    offset += rodada;
  }

  // Consolida as 30 celulas (90 inteiros int64_t contiguos) em um unico MPI_Reduce
  Celula M_global[N_TIPOS][N_REGIOES];
  MPI_Reduce(M_local, (rank == 0) ? M_global : NULL, N_TIPOS * N_REGIOES * 3,
             MPI_INT64_T, MPI_SUM, 0, MPI_COMM_WORLD);

  // Reporta o maior tempo local entre os processos
  double t_local = MPI_Wtime() - t_ini;
  double t_max = 0.0;
  MPI_Reduce(&t_local, &t_max, 1, MPI_DOUBLE, MPI_MAX, 0, MPI_COMM_WORLD);

  if (rank == 0) {
    fprintf(stderr,
            "registros: %d | processos: %d | tempo de processamento: %.6f s\n",
            n, size, t_max);
  }

  // Gravacao da saida apenas no rank 0, fora do cronometro
  int gravou = 1;
  if (rank == 0) {
    gravou = grava_csv(argv[2], M_global);
  }
  MPI_Bcast(&gravou, 1, MPI_INT, 0, MPI_COMM_WORLD);

  free(sendcounts);
  free(displs);
  free(v_local);
  free(v);
  MPI_Type_free(&mpi_entrega);
  MPI_Finalize();
  return gravou ? 0 : 1;
}
