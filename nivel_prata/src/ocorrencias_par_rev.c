// Versao OpenMP revisada (Nivel Prata).
// Uso: ./bin/openmp_rev entrada.csv saida.csv threads
//
// Alteracao em relacao a versao inicial (Bronze): substituicao de
// schedule(static) por schedule(dynamic, CHUNK_SIZE) para mitigar o
// desequilibrio de carga causado por SMT quando o numero de threads supera os
// nucleos fisicos (ex.: 8 threads em 6 nucleos fisicos). O trabalho
// computacional por registro e a combinacao final permanecem identicos.
#include "entrada.h"
#include "ocorrencias.h"
#include <omp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef CHUNK_SIZE
#define CHUNK_SIZE 65536
#endif

// Percorre as n entregas em paralelo e acumula o resultado na matriz M, que ja
// vem zerada
void processa(const Entrega *v, int n, Celula M[N_TIPOS][N_REGIOES]) {
// cria o grupo de threads
#pragma omp parallel
  {
    // matriz privada da thread (fica na pilha dela), toda zerada
    Celula M_local[N_TIPOS][N_REGIOES];
    memset(M_local, 0, sizeof M_local);

// distribui blocos dinamicamente para equilibrar threads em nucleos com SMT
#pragma omp for schedule(dynamic, CHUNK_SIZE)
    for (int i = 0; i < n; i++) {
      // tipo de ocorrencia da entrega
      int tipo = classifica(&v[i]);
      // dias de atraso
      int atraso = calcula_atraso(&v[i]);
      // custo em reais
      int64_t custo = calcula_custo(&v[i], tipo, atraso);
      // celula da matriz privada: linha pelo tipo e coluna pela regiao
      Celula *c = &M_local[tipo][v[i].regiao];
      // acumula na celula privada, sem disputa com outras threads
      c->contagem += 1;
      c->soma_atraso += atraso;
      c->custo_reais += custo;
    }

// soma a matriz privada na global, uma thread por vez
#pragma omp critical
    {
      for (int t = 0; t < N_TIPOS; t++) {
        for (int r = 0; r < N_REGIOES; r++) {
          M[t][r].contagem += M_local[t][r].contagem;
          M[t][r].soma_atraso += M_local[t][r].soma_atraso;
          M[t][r].custo_reais += M_local[t][r].custo_reais;
        }
      }
    }
  }
}

int main(int argc, char **argv) {
  if (argc != 4) {
    fprintf(stderr, "uso: %s entrada.csv saida.csv threads\n", argv[0]);
    return 1;
  }

  // numero de threads informado na linha de comando
  int threads = atoi(argv[3]);
  if (threads < 1) {
    fprintf(stderr, "numero de threads invalido\n");
    return 1;
  }
  // define o numero de threads das proximas regioes paralelas
  omp_set_num_threads(threads);

  // le o CSV de entrada para um vetor
  int n;
  Entrega *v = le_entregas(argv[1], &n);
  if (v == NULL || n == 0) {
    fprintf(stderr, "entrada vazia ou invalida\n");
    return 1;
  }

  // matriz global de acumuladores, toda zerada
  Celula M[N_TIPOS][N_REGIOES];
  memset(M, 0, sizeof M);

  // o tempo conta so o processamento, incluindo a regiao paralela e a
  // combinacao
  double inicio = omp_get_wtime();
  processa(v, n, M);
  double fim = omp_get_wtime();
  fprintf(stderr,
          "registros: %d | threads: %d | tempo de processamento: %.6f s\n", n,
          omp_get_max_threads(), fim - inicio);

  int ok = grava_csv(argv[2], M);
  free(v);
  return ok ? 0 : 1;
}
