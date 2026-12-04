#ifndef GERADOR_H
#define GERADOR_H

#include <stdint.h>

#define N_REGIOES 5
#define N_STATUS 7

enum {
  ST_EM_ESTOQUE = 0,
  ST_EM_TRANSLADO = 1,
  ST_ENTREGUE = 2,
  ST_AVARIADA = 3,
  ST_EXTRAVIADA = 4,
  ST_RECUSADA = 5,
  ST_ENDERECO_INVALIDO = 6
};

typedef struct {
  int32_t id;
  int16_t dias;
  uint16_t regiao;
  uint8_t volume;
  uint8_t prazo_dias;
  uint8_t tentativas;
  uint8_t status;
} Entrega;

void gera_entregas(Entrega *v, int n, unsigned int semente);

#endif
