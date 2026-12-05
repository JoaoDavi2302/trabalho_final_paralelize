CC       = gcc
CFLAGS   = -O2 -Wall -Wextra -Iinclude
OMPFLAGS = -fopenmp

# Codigo comum aos niveis (raiz do repositorio)
INC_DIR  = include
SRC_GERA = src/geracao
SRC_COM  = src/comum
SRC_SEQ  = src/sequencial

# Codigo exclusivo de cada nivel
BRONZE   = nivel_bronze
PRATA    = nivel_prata

BIN_DIR  = bin
DATA_DIR = dados

BIN_GERA = $(BIN_DIR)/gera_csv
BIN_SEQ  = $(BIN_DIR)/sequencial
BIN_OMP  = $(BIN_DIR)/openmp

COMUM_SRC = $(SRC_COM)/entrada.c $(SRC_COM)/ocorrencias.c
COMUM_INC = $(INC_DIR)/entrada.h $(INC_DIR)/ocorrencias.h $(INC_DIR)/generate_data.h

all: $(BIN_GERA) $(BIN_SEQ) $(BIN_OMP)

gera_csv: $(BIN_GERA)
sequencial: $(BIN_SEQ)
openmp: $(BIN_OMP)

$(BIN_DIR):
	mkdir -p $@

# Gerador de dados (comum)
$(BIN_GERA): $(SRC_GERA)/gera_csv.c $(SRC_GERA)/generate_data.c $(INC_DIR)/generate_data.h | $(BIN_DIR)
	$(CC) $(CFLAGS) -o $@ $(SRC_GERA)/gera_csv.c $(SRC_GERA)/generate_data.c

# Versao sequencial de referencia (comum)
$(BIN_SEQ): $(SRC_SEQ)/ocorrencias_seq.c $(COMUM_SRC) $(COMUM_INC) | $(BIN_DIR)
	$(CC) $(CFLAGS) -o $@ $(SRC_SEQ)/ocorrencias_seq.c $(COMUM_SRC)

# Versao OpenMP inicial (Nivel Bronze)
$(BIN_OMP): $(BRONZE)/src/ocorrencias_par.c $(COMUM_SRC) $(COMUM_INC) | $(BIN_DIR)
	$(CC) $(CFLAGS) $(OMPFLAGS) -o $@ $(BRONZE)/src/ocorrencias_par.c $(COMUM_SRC)

# Gera os tres arquivos de entrada com a semente 42
dados: $(BIN_GERA)
	mkdir -p $(DATA_DIR)
	./$(BIN_GERA) 10000 42 $(DATA_DIR)/pequeno.csv
	./$(BIN_GERA) 1000000 42 $(DATA_DIR)/medio.csv
	./$(BIN_GERA) 10000000 42 $(DATA_DIR)/grande.csv

# Validacao do Nivel Bronze (sequencial x OpenMP inicial)
valida: all
	./$(BRONZE)/valida.sh

clean:
	rm -rf $(BIN_DIR) $(BRONZE)/resultados/saida_*.csv

.PHONY: all gera_csv sequencial openmp dados valida clean
