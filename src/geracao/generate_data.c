#include "generate_data.h"
#include <stdlib.h>

// Inteiro aleatorio em [0, n)
static int sorteia(int n) { return (int)(rand() / (RAND_MAX + 1.0) * n); }

// Regiao com pesos: N 10%, NE 20%, CO 10%, SE 40%, S 20%
static int sorteia_regiao(void) {
  int r = sorteia(100);
  if (r < 10)
    return 0;
  if (r < 30)
    return 1;
  if (r < 40)
    return 2;
  if (r < 80)
    return 3;
  return 4;
}

// Status com pesos: estoque 10%, translado 15%, entregue 55%, avariada 5%,
// extraviada 3%, recusada 7%, endereco invalido 5% */
static int sorteia_status(void) {
  int r = sorteia(100);
  if (r < 10)
    return ST_EM_ESTOQUE;
  if (r < 25)
    return ST_EM_TRANSLADO;
  if (r < 80)
    return ST_ENTREGUE;
  if (r < 85)
    return ST_AVARIADA;
  if (r < 88)
    return ST_EXTRAVIADA;
  if (r < 95)
    return ST_RECUSADA;
  return ST_ENDERECO_INVALIDO;
}

void gera_entregas(Entrega *v, int n, unsigned int semente) {
  srand(semente);

  for (int i = 0; i < n; i++) {
    Entrega *e = &v[i];
    int dias;

    // A ordem destes sorteios nao deve mudar, senao os dados mudam
    e->id = i;
    e->regiao = sorteia_regiao();
    e->status = sorteia_status();
    e->prazo_dias = 1 + sorteia(15);
    e->volume = 1 + sorteia(50);

    // tentativas e dias dependem do status, para os campos serem coerentes
    switch (e->status) {
    case ST_EM_ESTOQUE:
      e->tentativas = 0;
      dias = sorteia(e->prazo_dias + 4);
      break;
    case ST_EM_TRANSLADO: // 3 ou mais tentativas => recusa/ausente
      e->tentativas = sorteia(5);
      dias = 1 + sorteia(e->prazo_dias + 4);
      break;
    default: // entrega ja encerrada
      if (e->status == ST_ENTREGUE || e->status == ST_RECUSADA)
        e->tentativas = 1 + sorteia(3);
      else if (e->status == ST_EXTRAVIADA)
        e->tentativas = sorteia(3);
      else
        e->tentativas = 1 + sorteia(2);
      dias = e->prazo_dias - 5 + sorteia(8);
      if (dias < 0)
        dias = 0;
      break;
    }
    e->dias = dias;
  }
}
