// Copia diagnostica isolada da versao OpenMPI inicial (Nivel Ouro) para
// medicao por fase (Desafio 2 - Nivel Diamante).
// Uso: mpirun -np P ./nivel_diamante/diagnostico/openmpi_diag entrada.csv saida.csv
#include "entrada.h"
#include "ocorrencias.h"
#include <mpi.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Garante layout contiguo de 90 int64_t na matriz para reducao direta
_Static_assert(sizeof(Celula) == 3 * sizeof(int64_t),
               "Celula deve conter 3 campos int64_t contiguos");
_Static_assert(sizeof(Celula[N_TIPOS][N_REGIOES]) ==
                   N_TIPOS * N_REGIOES * 3 * sizeof(int64_t),
               "Matriz de celulas deve ser contigua em memoria");

// Cria tipo derivado MPI correspondente a struct Entrega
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

// Percorre a fatia local de entregas e acumula na matriz local zerada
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
  double t0 = MPI_Wtime();

  // --- Fase 1: T_prep_alloc (Bcast de N + calculo sendcounts/displs + malloc v_local) ---
  MPI_Bcast(&n, 1, MPI_INT, 0, MPI_COMM_WORLD);
  int base = n / size;
  int resto = n % size;
  int local_n = base + (rank < resto ? 1 : 0);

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
    for (int r = 0; r < size; r++) {
      sendcounts[r] = base + (r < resto ? 1 : 0);
      displs[r] = r * base + (r < resto ? r : resto);
    }
  } else if (local_n > 0) {
    v_local = malloc((size_t)local_n * sizeof(Entrega));
    if (v_local == NULL) {
      fprintf(stderr, "erro de alocacao no rank %d\n", rank);
      MPI_Abort(MPI_COMM_WORLD, 1);
    }
  }

  Celula M_local[N_TIPOS][N_REGIOES];
  memset(M_local, 0, sizeof M_local);
  Celula M_global[N_TIPOS][N_REGIOES];
  double t1 = MPI_Wtime();

  // --- Fase 2: T_scatterv (exclusivamente MPI_Scatterv) ---
  if (rank == 0) {
    MPI_Scatterv(v, sendcounts, displs, mpi_entrega, MPI_IN_PLACE, 0,
                 mpi_entrega, 0, MPI_COMM_WORLD);
  } else {
    MPI_Scatterv(NULL, NULL, NULL, mpi_entrega, v_local, local_n, mpi_entrega,
                 0, MPI_COMM_WORLD);
  }
  double t2 = MPI_Wtime();

  // --- Fase 3: T_processa (exclusivamente o laco processa) ---
  const Entrega *fatia = (rank == 0) ? v : v_local;
  processa(fatia, local_n, M_local);
  double t3 = MPI_Wtime();

  // --- Fase 4: T_reduce (exclusivamente MPI_Reduce final M_local -> M_global) ---
  MPI_Reduce(M_local, (rank == 0) ? M_global : NULL, N_TIPOS * N_REGIOES * 3,
             MPI_INT64_T, MPI_SUM, 0, MPI_COMM_WORLD);
  double t4 = MPI_Wtime();

  // Tempos locais de cada fase e total
  double t_prep_alloc = t1 - t0;
  double t_scatterv   = t2 - t1;
  double t_processa   = t3 - t2;
  double t_reduce     = t4 - t3;
  double t_total      = t4 - t0;

  // Agregacao entre ranks (fora do cronometro principal)
  double max_prep_alloc = 0.0;
  double max_scatterv   = 0.0;
  double max_processa   = 0.0;
  double min_processa   = 0.0;
  double max_reduce     = 0.0;
  double max_total      = 0.0;

  MPI_Reduce(&t_prep_alloc, &max_prep_alloc, 1, MPI_DOUBLE, MPI_MAX, 0, MPI_COMM_WORLD);
  MPI_Reduce(&t_scatterv,   &max_scatterv,   1, MPI_DOUBLE, MPI_MAX, 0, MPI_COMM_WORLD);
  MPI_Reduce(&t_processa,   &max_processa,   1, MPI_DOUBLE, MPI_MAX, 0, MPI_COMM_WORLD);
  MPI_Reduce(&t_processa,   &min_processa,   1, MPI_DOUBLE, MPI_MIN, 0, MPI_COMM_WORLD);
  MPI_Reduce(&t_reduce,     &max_reduce,     1, MPI_DOUBLE, MPI_MAX, 0, MPI_COMM_WORLD);
  MPI_Reduce(&t_total,      &max_total,      1, MPI_DOUBLE, MPI_MAX, 0, MPI_COMM_WORLD);

  if (rank == 0) {
    fprintf(stderr,
            "DIAG|registros=%d|processos=%d|t_prep_alloc=%.6f|t_scatterv=%.6f|"
            "t_processa_min=%.6f|t_processa_max=%.6f|t_reduce=%.6f|t_total=%.6f\n",
            n, size, max_prep_alloc, max_scatterv, min_processa, max_processa,
            max_reduce, max_total);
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
