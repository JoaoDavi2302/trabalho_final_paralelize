CC       = gcc
MPICC    = mpicc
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
OURO     = nivel_ouro
DIAMANTE = nivel_diamante

BIN_DIR  = bin
DATA_DIR = dados

BIN_GERA    = $(BIN_DIR)/gera_csv
BIN_SEQ     = $(BIN_DIR)/sequencial
BIN_OMP     = $(BIN_DIR)/openmp
BIN_OMP_REV = $(BIN_DIR)/openmp_rev
BIN_MPI     = $(BIN_DIR)/openmpi
BIN_MPI_REV = $(BIN_DIR)/openmpi_rev
BIN_MPI_DIAG = $(BIN_DIR)/openmpi_diag

COMUM_SRC = $(SRC_COM)/entrada.c $(SRC_COM)/ocorrencias.c
COMUM_INC = $(INC_DIR)/entrada.h $(INC_DIR)/ocorrencias.h $(INC_DIR)/generate_data.h

all: $(BIN_GERA) $(BIN_SEQ) $(BIN_OMP) $(BIN_OMP_REV)

gera_csv: $(BIN_GERA)
sequencial: $(BIN_SEQ)
openmp: $(BIN_OMP)
openmp_rev: $(BIN_OMP_REV)
openmpi: $(BIN_MPI)
openmpi_rev: $(BIN_MPI_REV)
openmpi_diag: $(BIN_MPI_DIAG)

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

# Versao OpenMP revisada (Nivel Prata)
$(BIN_OMP_REV): $(PRATA)/implementacao/ocorrencias_par_rev.c $(COMUM_SRC) $(COMUM_INC) | $(BIN_DIR)
	$(CC) $(CFLAGS) $(OMPFLAGS) -o $@ $(PRATA)/implementacao/ocorrencias_par_rev.c $(COMUM_SRC)

# Versao OpenMPI (Nivel Ouro)
$(BIN_MPI): $(OURO)/src/ocorrencias_mpi.c $(COMUM_SRC) $(COMUM_INC) | $(BIN_DIR)
	$(MPICC) $(CFLAGS) -o $@ $(OURO)/src/ocorrencias_mpi.c $(COMUM_SRC)

# Versao OpenMPI revisada (Nivel Diamante)
$(BIN_MPI_REV): $(DIAMANTE)/implementacao/ocorrencias_mpi_rev.c $(COMUM_SRC) $(COMUM_INC) | $(BIN_DIR)
	$(MPICC) $(CFLAGS) -o $@ $(DIAMANTE)/implementacao/ocorrencias_mpi_rev.c $(COMUM_SRC)

# Versao OpenMPI diagnostica por fases (Nivel Diamante)
$(BIN_MPI_DIAG): $(DIAMANTE)/implementacao/ocorrencias_mpi_diag.c $(COMUM_SRC) $(COMUM_INC) | $(BIN_DIR)
	$(MPICC) $(CFLAGS) -o $@ $(DIAMANTE)/implementacao/ocorrencias_mpi_diag.c $(COMUM_SRC)

# Gera os tres arquivos de entrada com a semente 42
dados: $(BIN_GERA)
	mkdir -p $(DATA_DIR)
	./$(BIN_GERA) 10000 42 $(DATA_DIR)/pequeno.csv
	./$(BIN_GERA) 1000000 42 $(DATA_DIR)/medio.csv
	./$(BIN_GERA) 10000000 42 $(DATA_DIR)/grande.csv

# Validacao do Nivel Bronze (sequencial x OpenMP inicial)
valida: all
	./$(BRONZE)/valida.sh

# Validacao do Nivel Prata (sequencial x OpenMP revisada)
valida_rev: all
	./$(PRATA)/benchmark/valida_rev.sh

# Validacao do Nivel Ouro (sequencial x OpenMPI)
valida_mpi: $(BIN_GERA) $(BIN_SEQ) $(BIN_MPI)
	./$(OURO)/valida_mpi.sh

# Validacao do Nivel Diamante (sequencial x OpenMPI revisada)
valida_mpi_rev: $(BIN_GERA) $(BIN_SEQ) $(BIN_MPI_REV)
	./$(DIAMANTE)/benchmark/valida_rev.sh

clean:
	rm -rf $(BIN_DIR) $(BRONZE)/resultados/saida_*.csv $(OURO)/resultados/saida_*.csv

.PHONY: all gera_csv sequencial openmp openmp_rev openmpi openmpi_rev openmpi_diag dados valida valida_rev valida_mpi valida_mpi_rev clean
