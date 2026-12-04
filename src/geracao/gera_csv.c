#include "generate_data.h"
#include <stdio.h>
#include <stdlib.h>

int main(int argc, char **argv) {
  if (argc != 4) {
    fprintf(stderr, "uso: %s N SEMENTE ARQUIVO.csv\n", argv[0]);
    return 1;
  }
  int n = atoi(argv[1]);
  unsigned int semente = (unsigned int)strtoul(argv[2], NULL, 10);
  if (n <= 0) {
    fprintf(stderr, "N invalido\n");
    return 1;
  }

  Entrega *v = malloc(sizeof(Entrega) * n);
  FILE *f = fopen(argv[3], "w");
  if (v == NULL || f == NULL) {
    fprintf(stderr, "erro ao alocar memoria ou abrir %s\n", argv[3]);
    return 1;
  }

  gera_entregas(v, n, semente);

  fprintf(f, "id,regiao,volume_kg,prazo_dias,dias,tentativas,status\n");
  for (int i = 0; i < n; i++)
    fprintf(f, "%d,%d,%d,%d,%d,%d,%d\n", v[i].id, v[i].regiao, v[i].volume,
            v[i].prazo_dias, v[i].dias, v[i].tentativas, v[i].status);

  fclose(f);
  free(v);
  return 0;
}
