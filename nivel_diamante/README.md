# Projeto Final Integrador - Nível Diamante (OpenMPI + Comparação Integrada) - Equipe 02

- **Integrantes:** João Davi Costa de Souza, Khey Niwa, Henrique Mascarenhas dos Prazeres da Silva
- **Disciplina:** Programação Paralela
- **Escopo deste diretório:** experimentação, diagnóstico por fases (`ocorrencias_mpi_diag.c`), otimização em blocos (`ocorrencias_mpi_rev.c`), scripts de benchmark/revalidação/análise/gráficos e resultados (medições brutas, tabelas e gráficos). A versão OpenMPI inicial permanece preservada intacta em `nivel_ouro/src/ocorrencias_mpi.c` (`bin/openmpi`).

## Estrutura

Todos os comandos abaixo devem ser executados **na raiz do projeto**.

```text
nivel_diamante/
├── README.md                                  # Este documento (estrutura e reprodução)
├── src/
│   ├── ocorrencias_mpi_rev.c                  # OpenMPI revisada (chunked MPI_Scatterv, BLOCO_POR_RANK=65536)
│   └── ocorrencias_mpi_diag.c                 # Cópia diagnóstica isolada para breakdown por fase (Desafio 2)
├── benchmark/
│   ├── requirements.txt                       # Dependência opcional para gráficos (matplotlib>=3.8)
│   ├── coleta_ambiente.sh                     # Gera resultados/ambiente.txt
│   ├── valida_rev.sh                          # Revalidação exata de bin/openmpi_rev (padrão e BLOCO_POR_RANK=3)
│   ├── benchmark.sh                           # Executor genérico (seq, omp_rev, mpi, mpi_rev)
│   ├── diagnostico.sh                         # Executor do breakdown por fase em grande.csv (Desafio 2)
│   ├── analisa.py                             # Tabelas CSV e Markdown (somente Python stdlib)
│   └── gera_graficos.py                       # Gera os 5 gráficos PNG em 300 DPI
└── resultados/
    ├── ambiente.txt                           # Registro completo de hardware, SO, GCC, OpenMPI e flags
    ├── execucao.log                           # Log integral da bateria oficial (300/300 execuções OK)
    ├── validacao/
    │   ├── valida_mpi_rev.txt                 # Log de revalidação padrão (BLOCO_POR_RANK=65536)
    │   └── valida_mpi_rev_b3.txt              # Log complementar (BLOCO_POR_RANK=3)
    ├── brutos/                                # Tabela 1: principal_mpi, diagnostico_fases, comparacao_mpi, comparacao_integrada
    ├── tabelas/                               # Sínteses (.csv e .md) geradas pelo analisa.py
    └── graficos/                              # 5 gráficos PNG em 300 DPI gerados pelo gera_graficos.py
```

## Preparação do ambiente

1. Compilar os executáveis (`bin/gera_csv`, `bin/sequencial`, `bin/openmp_rev`, `bin/openmpi`, `bin/openmpi_rev` e `bin/openmpi_diag`) com flags equivalentes (`-O2 -Wall -Wextra -Iinclude`, mais `-fopenmp` no OpenMP):

```bash
make -B gera_csv sequencial openmp_rev openmpi openmpi_rev openmpi_diag
```

Execução direta dos binários (após gerar os dados):

```bash
./bin/sequencial dados/grande.csv saida_seq.csv
./bin/openmp_rev dados/grande.csv saida_omp_rev.csv 8
mpirun -np 4 ./bin/openmpi dados/grande.csv saida_mpi.csv
mpirun -np 4 ./bin/openmpi_rev dados/grande.csv saida_mpi_rev.csv
```

*(Nota: em CPUs com menos de 8 núcleos físicos e 8+ threads lógicas, `benchmark.sh`, `diagnostico.sh` e `valida_rev.sh` aplicam automaticamente `--use-hwthread-cpus` apenas quando `p` excede o número de núcleos físicos.)*

2. Gerar as três entradas sintéticas (semente `42`: `pequeno.csv` com `10.000`, `medio.csv` com `1.000.000` e `grande.csv` com `10.000.000` registros):

```bash
make dados
```

3. Registrar o ambiente de execução em `nivel_diamante/resultados/ambiente.txt`:

```bash
./nivel_diamante/benchmark/coleta_ambiente.sh
```

## Reprodução dos experimentos

### 1. Desafio 1 — Sequencial × OpenMPI inicial

1 execução de aquecimento (descartada das métricas) + 5 repetições medidas por configuração (`pequeno`, `medio`, `grande`; `p = 1, 2, 4, 8`):

```bash
VERSOES="seq mpi" ENTRADAS="pequeno medio grande" PROCS="1 2 4 8" \
AQUEC=1 REPS=5 SAIDA=nivel_diamante/resultados/brutos/principal_mpi.csv \
./nivel_diamante/benchmark/benchmark.sh

python3 nivel_diamante/benchmark/analisa.py principal
```

### 2. Desafio 2 — Diagnóstico por fase (*breakdown*)

Mede separadamente `T_prep_alloc`, `T_scatterv`, `T_processa` (`min` e `max`), `T_reduce` e `T_total` em `dados/grande.csv` (`p = 2, 4, 8`):

```bash
PROCS="2 4 8" SAIDA=nivel_diamante/resultados/brutos/diagnostico_fases.csv \
./nivel_diamante/benchmark/diagnostico.sh

python3 nivel_diamante/benchmark/analisa.py diagnostico
```

### 3. Revalidação da versão OpenMPI revisada (`ocorrencias_mpi_rev.c`)

Verifica igualdade exata byte a byte (`cmp -s`) contra `bin/sequencial` e `dados/esperado_conhecido.csv` + invariante `soma(contagem) == N`:

```bash
# Padrão (BLOCO_POR_RANK=65536)
./nivel_diamante/benchmark/valida_rev.sh | tee nivel_diamante/resultados/validacao/valida_mpi_rev.txt

# Complementar (BLOCO_POR_RANK=3, exercitando múltiplos blocos também nas entradas pequenas)
BLOCO_POR_RANK=3 ./nivel_diamante/benchmark/valida_rev.sh --sem-grande | tee nivel_diamante/resultados/validacao/valida_mpi_rev_b3.txt
```

### 4. Desafio 4 — Comparação controlada (OpenMPI inicial × OpenMPI revisada)

Execuções intercaladas (`INTERCALAR=1`) em `dados/grande.csv` com `p = 2` e `p = 4`, acompanhadas da referência sequencial na mesma sessão:

```bash
VERSOES="seq" ENTRADAS="grande" PROCS="1" AQUEC=1 REPS=5 INTERCALAR=0 \
SAIDA=nivel_diamante/saidas_tmp/comp_seq.csv ./nivel_diamante/benchmark/benchmark.sh

VERSOES="mpi mpi_rev" ENTRADAS="grande" PROCS="2 4" AQUEC=1 REPS=5 INTERCALAR=1 \
SAIDA=nivel_diamante/saidas_tmp/comp_mpi.csv ./nivel_diamante/benchmark/benchmark.sh

{ cat nivel_diamante/saidas_tmp/comp_seq.csv; tail -n +2 nivel_diamante/saidas_tmp/comp_mpi.csv; } \
  > nivel_diamante/resultados/brutos/comparacao_mpi.csv

python3 nivel_diamante/benchmark/analisa.py comparacao
```

### 5. Desafio 5 — Comparação integrada (Sequencial × OpenMP revisada × OpenMPI revisada)

Executa as versões finais selecionadas do Prata (`bin/openmp_rev`) e do Diamante (`bin/openmpi_rev`) com a referência sequencial na mesma máquina e sessão (`pequeno`, `medio`, `grande`; `1, 2, 4, 8` recursos):

```bash
VERSOES="seq omp_rev mpi_rev" ENTRADAS="pequeno medio grande" PROCS="1 2 4 8" \
AQUEC=1 REPS=5 SAIDA=nivel_diamante/resultados/brutos/comparacao_integrada.csv \
./nivel_diamante/benchmark/benchmark.sh

python3 nivel_diamante/benchmark/analisa.py integrada
```

### 6. Geração dos gráficos (300 DPI)

```bash
python3 -m venv nivel_diamante/.venv
nivel_diamante/.venv/bin/pip install -r nivel_diamante/benchmark/requirements.txt
nivel_diamante/.venv/bin/python nivel_diamante/benchmark/gera_graficos.py
```

## Nota sobre os registros históricos (`ambiente.txt` e `execucao.log`)

Os arquivos `nivel_diamante/resultados/ambiente.txt` e `nivel_diamante/resultados/execucao.log` são preservados literalmente como foram gerados durante a coleta experimental oficial, sem edição posterior. Após a coleta, o repositório passou por padronização estrutural para alinhar todos os níveis; assim, os caminhos registrados naqueles logs correspondem aos caminhos atuais abaixo:

| Caminho registrado nos logs | Caminho atual no repositório |
|---|---|
| `nivel_prata/implementacao/ocorrencias_par_rev.c` | `nivel_prata/src/ocorrencias_par_rev.c` |
| `nivel_diamante/implementacao/ocorrencias_mpi_rev.c` | `nivel_diamante/src/ocorrencias_mpi_rev.c` |
| `nivel_diamante/diagnostico/ocorrencias_mpi_diag.c` (`openmpi_diag`) | `nivel_diamante/src/ocorrencias_mpi_diag.c` (`bin/openmpi_diag` via `make openmpi_diag`) |
| `nivel_diamante/diagnostico/roda_diagnostico.sh` | `nivel_diamante/benchmark/diagnostico.sh` |
| `nivel_diamante/benchmark/coleta_ambiente_mpi.sh` | `nivel_diamante/benchmark/coleta_ambiente.sh` |
| `nivel_diamante/benchmark/benchmark_mpi.sh` | `nivel_diamante/benchmark/benchmark.sh` |
| `nivel_diamante/benchmark/valida_mpi_rev.sh` | `nivel_diamante/benchmark/valida_rev.sh` |
| `nivel_diamante/benchmark/analisa_mpi.py` | `nivel_diamante/benchmark/analisa.py` |
| `nivel_diamante/rodar_tudo_diamante.sh` | Script auxiliar temporário usado na coleta unificada e removido após a organização final |
