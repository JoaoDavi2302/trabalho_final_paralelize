#include "ocorrencias.h"
#include <stdio.h>

const char *NOME_TIPO[N_TIPOS] = {"SEM_OCORRENCIA", "ATRASO",
                                  "AVARIA",         "EXTRAVIO",
                                  "RECUSA_AUSENTE", "ENDERECO_INVALIDO"};

const char *NOME_REGIAO[N_REGIOES] = {"N", "NE", "CO", "SE", "S"};

const int64_t FIXO[N_TIPOS] = {0, 500, 3000, 5000, 2500, 1500};
const int64_t POR_KG[N_TIPOS] = {0, 0, 400, 800, 100, 0};
const int64_t POR_DIA[N_TIPOS] = {0, 300, 0, 0, 0, 0};

// Aplica as regras na ordem de precedencia, valendo a primeira que for
// verdadeira
int classifica(const Entrega *e) {
  // extravio tem a maior precedencia
  if (e->status == ST_EXTRAVIADA) {
    return EXTRAVIO;
  }
  // avaria vem em seguida
  if (e->status == ST_AVARIADA) {
    return AVARIA;
  }
  // endereco invalido
  if (e->status == ST_ENDERECO_INVALIDO) {
    return ENDERECO_INVALIDO;
  }
  // recusada, ou em translado com 3 ou mais tentativas
  if (e->status == ST_RECUSADA ||
      (e->status == ST_EM_TRANSLADO && e->tentativas >= 3)) {
    return RECUSA_AUSENTE;
  }
  // passou do prazo, em qualquer outro status
  if (e->dias > e->prazo_dias) {
    return ATRASO;
  }
  // nenhuma das anteriores
  return SEM_OCORRENCIA;
}

int calcula_atraso(const Entrega *e) {
  // dentro do prazo nao ha atraso
  if (e->dias <= e->prazo_dias) {
    return 0;
  }
  // fora do prazo, o atraso e a diferenca
  return e->dias - e->prazo_dias;
}

int64_t calcula_custo(const Entrega *e, int tipo, int atraso) {
  return FIXO[tipo] + POR_KG[tipo] * e->volume + POR_DIA[tipo] * atraso;
}

int grava_csv(const char *arquivo, Celula M[N_TIPOS][N_REGIOES]) {
  FILE *f = fopen(arquivo, "w");
  if (f == NULL) {
    fprintf(stderr, "nao foi possivel criar %s\n", arquivo);
    return 0;
  }
  // cabecalho
  fprintf(f, "tipo,regiao,contagem,soma_atraso,custo_cent\n");
  // uma linha por celula, na ordem tipo e regiao
  for (int t = 0; t < N_TIPOS; t++) {
    for (int r = 0; r < N_REGIOES; r++) {
      fprintf(f, "%s,%s,%lld,%lld,%lld\n", NOME_TIPO[t], NOME_REGIAO[r],
              (long long)M[t][r].contagem, (long long)M[t][r].soma_atraso,
              (long long)M[t][r].custo_cent);
    }
  }
  fclose(f);
  return 1;
}
