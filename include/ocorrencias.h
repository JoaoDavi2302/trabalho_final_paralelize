#ifndef OCORRENCIAS_H
#define OCORRENCIAS_H

#include "generate_data.h"
#include <stdint.h>

// Numero de tipos de ocorrencia
#define N_TIPOS 6

// Tipos de ocorrencia, na ordem das linhas do CSV de saida
enum {
  SEM_OCORRENCIA,
  ATRASO,
  AVARIA,
  EXTRAVIO,
  RECUSA_AUSENTE,
  ENDERECO_INVALIDO
};

// Acumuladores de uma celula da matriz (tipo x regiao)
typedef struct {
  int64_t contagem;
  int64_t soma_atraso;
  int64_t custo_cent;
} Celula;

// Nomes dos tipos e das regioes, usados na saida CSV
extern const char *NOME_TIPO[N_TIPOS];
extern const char *NOME_REGIAO[N_REGIOES];

// Tabela de custo em centavos: custo = FIXO + POR_KG * volume_kg + POR_DIA *
// atraso
extern const int64_t FIXO[N_TIPOS];
extern const int64_t POR_KG[N_TIPOS];
extern const int64_t POR_DIA[N_TIPOS];

// Devolve o tipo de ocorrencia da entrega
int classifica(const Entrega *e);

// Devolve os dias de atraso da entrega (0 se nao houve atraso)
int calcula_atraso(const Entrega *e);

// Devolve o custo da entrega em centavos, dado o tipo e o atraso
int64_t calcula_custo(const Entrega *e, int tipo, int atraso);

// Grava a matriz em CSV, 30 linhas na ordem tipo e regiao. Devolve 1 se gravou
// e 0 se deu erro
int grava_csv(const char *arquivo, Celula M[N_TIPOS][N_REGIOES]);

#endif
