CC       = gcc
CFLAGS   = -O2 -Wall -Wextra -Iinclude

SRC_DIR  = src
SRC_GERA = $(SRC_DIR)/geracao
SRC_PROC = $(SRC_DIR)/processamento
INC_DIR  = include
BIN_DIR  = bin
DATA_DIR = dados
OUT_DIR  = resultados

BIN_GERA = $(BIN_DIR)/gera_csv
BIN_SEQ  = $(BIN_DIR)/sequencial
BIN_OMP  = $(BIN_DIR)/openmp

all: $(BIN_GERA) $(BIN_SEQ) $(BIN_OMP) | $(OUT_DIR)

gera_csv: $(BIN_GERA)
sequencial: $(BIN_SEQ)
openmp: $(BIN_OMP)

$(BIN_DIR) $(OUT_DIR):
	mkdir -p $@

$(BIN_GERA): $(SRC_GERA)/gera_csv.c $(SRC_GERA)/generate_data.c $(INC_DIR)/generate_data.h | $(BIN_DIR)
	$(CC) $(CFLAGS) -o $@ $(SRC_GERA)/gera_csv.c $(SRC_GERA)/generate_data.c

$(BIN_SEQ): $(SRC_PROC)/ocorrencias_seq.c $(SRC_PROC)/entrada.c $(SRC_PROC)/ocorrencias.c \
            $(INC_DIR)/entrada.h $(INC_DIR)/ocorrencias.h $(INC_DIR)/generate_data.h | $(BIN_DIR)
	$(CC) $(CFLAGS) -o $@ $(SRC_PROC)/ocorrencias_seq.c $(SRC_PROC)/entrada.c $(SRC_PROC)/ocorrencias.c

$(BIN_OMP): $(SRC_PROC)/ocorrencias_par.c $(SRC_PROC)/entrada.c $(SRC_PROC)/ocorrencias.c \
            $(INC_DIR)/entrada.h $(INC_DIR)/ocorrencias.h $(INC_DIR)/generate_data.h | $(BIN_DIR)
	$(CC) $(CFLAGS) -fopenmp -o $@ $(SRC_PROC)/ocorrencias_par.c $(SRC_PROC)/entrada.c $(SRC_PROC)/ocorrencias.c

# Gera os tres arquivos de entrada com a semente 42
dados: $(BIN_GERA)
	mkdir -p $(DATA_DIR)
	./$(BIN_GERA) 10000 42 $(DATA_DIR)/pequeno.csv
	./$(BIN_GERA) 1000000 42 $(DATA_DIR)/medio.csv
	./$(BIN_GERA) 10000000 42 $(DATA_DIR)/grande.csv

# Roda a sequencial no caso pequeno e compara com a saida esperada
testa: $(BIN_SEQ) | $(OUT_DIR)
	./$(BIN_SEQ) $(DATA_DIR)/pequeno.csv $(OUT_DIR)/saida_pequeno.csv
	diff $(OUT_DIR)/saida_pequeno.csv $(DATA_DIR)/esperado_pequeno.csv && echo "OK: saida igual a esperada"

clean:
	rm -rf $(BIN_DIR) $(OUT_DIR)/saida_*.csv

valida:
	./valida.sh

.PHONY: all gera_csv sequencial openmp dados testa clean valida
