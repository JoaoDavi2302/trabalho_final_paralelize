# Projeto Final Integrador - Nível Prata (OpenMP) - Equipe 02

- **Integrantes:** João Davi Costa de Souza, Khey Niwa, Henrique Mascarenhas dos Prazeres da Silva
- **Disciplina:** Programação Paralela
- **Escopo deste diretório:** experimentação, otimização (`ocorrencias_par_rev.c`), scripts de benchmark/análise e resultados (tabelas, medições brutas, logs de validação e gráficos). A versão OpenMP inicial permanece preservada intacta em `nivel_bronze/src/ocorrencias_par.c`.

## Ambiente experimental utilizado

Registro completo em [`nivel_prata/resultados/ambiente.txt`](resultados/ambiente.txt):

- **Processador:** AMD Ryzen 5 5600GT with Radeon Graphics (`6` núcleos físicos / `12` threads lógicas com SMT)
- **Memória RAM:** 16 GB (`16.158.228 kB`, exibido como `15 GiB` em `free -h`)
- **Sistema operacional:** Arch Linux (kernel `Linux 7.1.8-arch1-3 x86_64`)
- **Compilador e runtime:** `gcc (GCC) 16.2.1 20260810`, `libgomp` (`_OPENMP = 202111`)
- **Flags de compilação:** `-O2 -Wall -Wextra -Iinclude` (acrescido de `-fopenmp` nas versões OpenMP)
- **Análise e gráficos:** Python 3.14.7 + `matplotlib 3.11.2`

## Estrutura

Todos os comandos devem ser executados **na raiz do projeto**.

```text
nivel_prata/
├── README.md                          # Este documento (comandos e reprodução)
├── docs/
│   └── requisitos_nivel_prata.md      # Contexto e protocolo experimental
├── implementacao/
│   └── ocorrencias_par_rev.c          # Versão OpenMP revisada (schedule dynamic, CHUNK_SIZE=65536)
├── benchmark/
│   ├── requirements.txt               # Dependência Python (matplotlib>=3.8)
│   ├── coleta_ambiente.sh             # Gera resultados/ambiente.txt
│   ├── valida_rev.sh                  # Revalidação de bin/openmp_rev contra sequencial e caso conhecido
│   ├── benchmark.sh                   # Executor genérico (aquecimento + repetições + validação)
│   └── analisa.py                     # Cálculo de mediana/speedup/eficiência, tabelas e gráficos
└── resultados/                        # Separado da implementação e dos scripts
    ├── ambiente.txt                   # Registro completo de hardware, SO, GCC, flags e governor
    ├── validacao/valida_rev.txt       # Log de validação de openmp_rev (CHUNK_SIZE=65536)
    ├── validacao/valida_rev_c3.txt    # Log de validação complementar com CHUNK_SIZE=3
    ├── brutos/                        # Tabela 1: principal.csv, piloto_chunk.csv, comparacao.csv
    ├── tabelas/                       # Tabela 2, omp1_vs_seq, piloto_chunk e comparacao (.csv e .md)
    └── graficos/                      # Gráficos PNG gerados pelo analisa.py
```

## Preparação do ambiente

1. Compilar os executáveis (`bin/gera_csv`, `bin/sequencial`, `bin/openmp`, `bin/openmp_rev`) com `gcc -O2 -Wall -Wextra -Iinclude` (e `-fopenmp` nas versões OpenMP):

```bash
make
```

Execução direta dos binários (após gerar os dados):

```bash
./bin/sequencial dados/grande.csv saida_seq.csv
./bin/openmp     dados/grande.csv saida_omp.csv 8
./bin/openmp_rev dados/grande.csv saida_rev.csv 8
```

2. Gerar as três entradas sintéticas (semente `42`: `pequeno.csv` com 10.000, `medio.csv` com 1.000.000 e `grande.csv` com 10.000.000 registros):

```bash
make dados
```

3. Criar o ambiente virtual Python e instalar `matplotlib` para geração dos gráficos:

```bash
python3 -m venv nivel_prata/.venv
nivel_prata/.venv/bin/pip install -r nivel_prata/benchmark/requirements.txt
```

4. Registrar o ambiente de execução em `nivel_prata/resultados/ambiente.txt`:

```bash
./nivel_prata/benchmark/coleta_ambiente.sh
```

## Reprodução dos experimentos

### 1. Cenário principal (Sequencial × OpenMP inicial)

1 execução de aquecimento (descartada das métricas) + 5 repetições medidas por configuração, nos tamanhos `pequeno`, `medio` e `grande`, com `1 2 4 8` threads:

```bash
VERSOES="seq omp" ENTRADAS="pequeno medio grande" THREADS="1 2 4 8" \
AQUEC=1 REPS=5 SAIDA=nivel_prata/resultados/brutos/principal.csv \
./nivel_prata/benchmark/benchmark.sh
```

Gerar Tabela 2 (`sintese_principal`), comparação 1 thread × sequencial (`omp1_vs_seq`) e gráficos:

```bash
nivel_prata/.venv/bin/python nivel_prata/benchmark/analisa.py principal
```

### 2. Revalidação da versão OpenMP revisada

Verifica igualdade exata (`cmp`) contra a versão sequencial e contra `dados/esperado_conhecido.csv` em `caso_conhecido`, `pequeno`, `nao_divisivel` (10.007 registros), `medio` e `grande` (`1 2 4 8` threads):

```bash
./nivel_prata/benchmark/valida_rev.sh --grande | tee nivel_prata/resultados/validacao/valida_rev.txt
```

Para exercitar múltiplos blocos concorrentes também nas entradas menores (`caso_conhecido`, `pequeno` e `nao_divisivel`, cujos tamanhos são inferiores ao padrão `CHUNK_SIZE = 65536`), a revalidação é repetida com `CHUNK_SIZE = 3`:

```bash
CHUNK_SIZE=3 ./nivel_prata/benchmark/valida_rev.sh | tee nivel_prata/resultados/validacao/valida_rev_c3.txt
```

### 3. Piloto de tamanho de bloco (`schedule(dynamic, C)`)

Avaliação exploratória na entrada `grande` com `8` threads para `C` em `{1024, 4096, 16384, 65536, 262144}`:

```bash
for c in 1024 4096 16384 65536 262144; do
  gcc -O2 -Wall -Wextra -Iinclude -fopenmp -DCHUNK_SIZE=$c \
    -o /tmp/omp_c$c nivel_prata/implementacao/ocorrencias_par_rev.c \
    src/comum/entrada.c src/comum/ocorrencias.c
done

VERSOES="omp omp_rev_c1024=/tmp/omp_c1024 omp_rev_c4096=/tmp/omp_c4096 omp_rev_c16384=/tmp/omp_c16384 omp_rev_c65536=/tmp/omp_c65536 omp_rev_c262144=/tmp/omp_c262144" \
ENTRADAS="grande" THREADS="8" AQUEC=1 REPS=5 \
SAIDA=nivel_prata/resultados/brutos/piloto_chunk.csv \
./nivel_prata/benchmark/benchmark.sh

nivel_prata/.venv/bin/python nivel_prata/benchmark/analisa.py piloto
```

O menor tempo mediano foi obtido com `CHUNK_SIZE = 65536`, fixado como padrão em `nivel_prata/implementacao/ocorrencias_par_rev.c`.

### 4. Comparação oficial (OpenMP inicial × OpenMP revisada)

Execuções intercaladas (`INTERCALAR=1`) na entrada `grande` com `4` e `8` threads (1 aquecimento + 5 repetições), acompanhadas da referência sequencial na mesma sessão:

```bash
VERSOES="seq" ENTRADAS="grande" THREADS="1" AQUEC=1 REPS=5 INTERCALAR=0 \
SAIDA=/tmp/comp_seq.csv ./nivel_prata/benchmark/benchmark.sh

VERSOES="omp omp_rev" ENTRADAS="grande" THREADS="4 8" AQUEC=1 REPS=5 INTERCALAR=1 \
SAIDA=/tmp/comp_omp.csv ./nivel_prata/benchmark/benchmark.sh

{ cat /tmp/comp_seq.csv; tail -n +2 /tmp/comp_omp.csv; } > nivel_prata/resultados/brutos/comparacao.csv

nivel_prata/.venv/bin/python nivel_prata/benchmark/analisa.py comparacao
```
