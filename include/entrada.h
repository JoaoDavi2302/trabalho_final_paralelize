// entrada.h - Leitura do arquivo CSV de entregas
#ifndef ENTRADA_H
#define ENTRADA_H

#include "generate_data.h"

// Le o CSV gerado por gera_csv. Devolve um vetor alocado (liberar com free)
// e grava em *n o numero de registros lidos. Devolve NULL se der erro.
Entrega *le_entregas(const char *arquivo, int *n);

#endif
