// Versao sequencial (referencia). Uso: ./bin/sequencial entrada.csv saida.csv
#include "entrada.h"
#include "ocorrencias.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

// Devolve o tempo atual em segundos
double agora(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

// Percorre as n entregas e acumula o resultado na matriz M, que ja vem zerada
void processa(const Entrega *v, int n, Celula M[N_TIPOS][N_REGIOES]) {
  for (int i = 0; i < n; i++) {
    // tipo de ocorrencia da entrega
    int tipo = classifica(&v[i]);
    // dias de atraso
    int atraso = calcula_atraso(&v[i]);
    // custo em centavos
    int64_t custo = calcula_custo(&v[i], tipo, atraso);
    // celula da matriz: linha pelo tipo e coluna pela regiao
    Celula *c = &M[tipo][v[i].regiao];
    // acumula na celula
    c->contagem += 1;
    c->soma_atraso += atraso;
    c->custo_cent += custo;
  }
}

int main(int argc, char **argv) {
  if (argc != 3) {
    fprintf(stderr, "uso: %s entrada.csv saida.csv\n", argv[0]);
    return 1;
  }

  // le o CSV de entrada para um vetor
  int n;
  Entrega *v = le_entregas(argv[1], &n);
  if (v == NULL || n == 0) {
    fprintf(stderr, "entrada vazia ou invalida\n");
    return 1;
  }

  // matriz de acumuladores, toda zerada
  Celula M[N_TIPOS][N_REGIOES];
  memset(M, 0, sizeof M);

  // o tempo conta so o processamento: depois da leitura e antes de gravar a
  // saida
  double inicio = agora();
  processa(v, n, M);
  double fim = agora();
  fprintf(stderr, "registros: %d | tempo de processamento: %.6f s\n", n,
          fim - inicio);

  int ok = grava_csv(argv[2], M);
  free(v);
  return ok ? 0 : 1;
}
