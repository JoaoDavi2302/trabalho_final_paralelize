// entrada.c - Leitura do arquivo CSV de entregas
#include "entrada.h"
#include <stdio.h>
#include <stdlib.h>

Entrega *le_entregas(const char *arquivo, int *n) {
  FILE *f = fopen(arquivo, "r");
  if (f == NULL) {
    fprintf(stderr, "nao foi possivel abrir %s\n", arquivo);
    return NULL;
  }

  char linha[128];
  // Descarta cabeçalho
  if (fgets(linha, sizeof linha, f) == NULL) {
    fclose(f);
    return NULL;
  }

  int capacidade = 1024, total = 0;
  Entrega *v = malloc(sizeof(Entrega) * capacidade);

  int id, regiao, volume, prazo, dias, tentativas, status;
  while (v != NULL && fscanf(f, "%d,%d,%d,%d,%d,%d,%d", &id, &regiao, &volume,
                             &prazo, &dias, &tentativas, &status) == 7) {
    if (total == capacidade) {
      capacidade *= 2;
      Entrega *novo = realloc(v, sizeof(Entrega) * capacidade);
      if (novo == NULL) {
        free(v);
        v = NULL;
        break;
      }
      v = novo;
    }
    v[total].id = id;
    v[total].regiao = regiao;
    v[total].volume = volume;
    v[total].prazo_dias = prazo;
    v[total].dias = dias;
    v[total].tentativas = tentativas;
    v[total].status = status;
    total++;
  }

  if (v != NULL && !feof(f))
    fprintf(stderr, "aviso: leitura de %s interrompida em uma linha invalida\n",
            arquivo);

  fclose(f);
  *n = total;
  return v;
}
