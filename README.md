# Matriz de Ocorrências de Entregas — Nível Bronze

Consolidação de registros de entregas em uma matriz de **tipo de ocorrência × região** (contagem, soma de atrasos e custo total em centavos), com geração de dados sintéticos em CSV e processamento sequencial em C.

## Estrutura do projeto

```text
nivel_bronze/
├── Makefile              # Regras de compilação, geração de dados e limpeza
├── docs/                 # Documentação do cenário e regras de negócio
├── include/              # Cabeçalhos (.h) compartilhados entre os módulos
├── src/                  # Códigos-fonte (.c) separados por responsabilidade
│   ├── geracao/          # Geração dos dados sintéticos em CSV
│   └── processamento/    # Leitura da entrada e consolidação da matriz
├── dados/                # Arquivos CSV de entrada (pequeno, medio e grande)
├── bin/                  # Executáveis gerados pela compilação
└── resultados/           # Arquivos CSV de saída produzidos pelo programa
```

### Detalhes dos diretórios

- **`docs/`**: contém a especificação do problema (`cenario_matriz_ocorrencias.md`), incluindo formato de entrada/saída, regras de classificação e cálculo de custo.
- **`include/`**: declarações de structs, constantes e funções:
  - `generate_data.h`: definição de `Entrega`, status e protótipo do gerador.
  - `entrada.h`: interface de leitura do CSV de entregas.
  - `ocorrencias.h`: tipos de ocorrência, `Celula`, tabelas de custo e escrita da saída.
- **`src/`**: implementações em C divididas em dois subdiretórios:
  - **`src/geracao/`**: geração dos conjuntos de entrada (`generate_data.c` e `gera_csv.c`).
  - **`src/processamento/`**: leitura do CSV (`entrada.c`), regras de classificação/custo e saída (`ocorrencias.c`) e programa principal da versão sequencial (`ocorrencias_seq.c`).
- **`dados/`**: conjuntos de entrada gerados com semente `42`:
  - `pequeno.csv` (10.000 registros)
  - `medio.csv` (1.000.000 registros)
  - `grande.csv` (10.000.000 registros)
- **`bin/`**: diretório criado pelo `make` com os binários `gera_csv` e `sequencial`.
- **`resultados/`**: diretório onde são gravados os CSVs consolidados (30 linhas: 6 tipos × 5 regiões).

## Como compilar e executar

### Requisitos
- `gcc`
- `make`

### 1. Compilar

Na raiz do projeto (`nivel_bronze/`):

```bash
make
```

Isso gera `bin/gera_csv` e `bin/sequencial`. Também é possível compilar separadamente com `make gera_csv` ou `make sequencial`.

### 2. Gerar os dados de entrada (opcional, caso precise regerar)

```bash
make dados
```

Ou gerar um arquivo específico manualmente:

```bash
./bin/gera_csv <N> <semente> <caminho_saida.csv>
```

### 3. Executar a versão sequencial

```bash
./bin/sequencial dados/pequeno.csv resultados/saida_pequeno.csv
./bin/sequencial dados/medio.csv resultados/saida_medio.csv
./bin/sequencial dados/grande.csv resultados/saida_grande.csv
```

Ao final da execução, o programa exibe no terminal a quantidade de registros e o tempo de processamento, e grava a matriz consolidada no arquivo de saída informado.

### 4. Limpar binários e saídas

```bash
make clean
```

Remove `bin/` e os arquivos `resultados/saida_*.csv`, mantendo os arquivos de entrada em `dados/`.
