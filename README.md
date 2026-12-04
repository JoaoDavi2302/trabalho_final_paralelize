# Projeto Final Integrador - Nível Bronze - Equipe 02

- **Integrantes:** João Davi Costa de Souza, Khey Niwa, Henrique Mascarenhas dos Prazeres da Silva
- **Disciplina:** Programação Paralela

Consolidação de entregas logísticas em uma matriz de ocorrências (6 tipos x 5 regiões) em C, com versões sequencial e paralela em OpenMP.

## Cenário

O programa analisa o desempenho de entregas logísticas a partir de um arquivo CSV com registros de entregas.
Para cada registro, classifica o tipo de ocorrência segundo regras fixas de precedência, calcula os dias de atraso e determina o custo correspondente.
Os valores são acumulados em uma matriz fixa de 6 tipos de ocorrência por 5 regiões do país.
A saída é um arquivo CSV com 30 linhas contendo contagem, soma de dias de atraso e custo total de cada célula.
Todos os custos são expressos em reais, em aritmética inteira exata (`int64_t`), sem uso de ponto flutuante.
A especificação completa do problema está em `docs/cenario_matriz_ocorrencias.md`.

## Requisitos

- `gcc` com suporte a OpenMP (testado com `gcc (GCC) 16.2.1 20260810`)
- `make`
- `bash`
- Utilitários usados pelo `valida.sh` e `Makefile`: `cmp`, `diff`, `awk`, `wc`, `mkdir`, `rm`
- Sistema operacional: Arch Linux (Linux 7.1.8-arch1-3 x86_64)
- Hardware: AMD Ryzen 5 5600GT with Radeon Graphics (6 núcleos / 12 threads), 16 GB de RAM

## Estrutura do projeto

```text
nivel_bronze/
├── Makefile                              # Regras de compilação, geração de dados, limpeza e validação
├── README.md                             # Documentação de uso, build e validação do projeto
├── valida.sh                             # Script de validação automática (sequencial x OpenMP)
├── docs/
│   └── cenario_matriz_ocorrencias.md     # Especificação do cenário, regras e fórmulas de custo
├── include/
│   ├── generate_data.h                   # Struct Entrega, códigos de status e protótipo do gerador
│   ├── entrada.h                         # Interface de leitura do CSV de entregas
│   └── ocorrencias.h                     # Struct Celula, tipos de ocorrência, custos e gravação do CSV
├── src/
│   ├── geracao/
│   │   ├── generate_data.c               # Gerador sintético de entregas com semente
│   │   └── gera_csv.c                    # Executável gerador de arquivos CSV de entrada
│   └── processamento/
│       ├── entrada.c                     # Leitura do CSV de entrada para vetor em memória
│       ├── ocorrencias.c                 # Regras de classificação, cálculo de atraso/custo e saída CSV
│       ├── ocorrencias_seq.c             # Programa principal da versão sequencial
│       └── ocorrencias_par.c             # Programa principal da versão OpenMP
├── dados/
│   ├── caso_conhecido.csv                # Entrada de validação com 20 registros (versionada)
│   └── esperado_conhecido.csv            # Saída esperada calculada à mão para o caso de 20 registros
├── bin/                                  # Executáveis gerados na compilação (não versionado)
├── resultados/                           # Saídas geradas em execuções manuais (CSVs não versionados)
└── saidas_validacao/                     # Saídas temporárias geradas pelo valida.sh (não versionado)
```

Arquivos gerados que não ficam no repositório (ignorados pelo `.gitignore`):

- `bin/gera_csv`, `bin/sequencial` e `bin/openmp`: obtidos pela compilação (seção abaixo).
- `dados/pequeno.csv`, `dados/medio.csv`, `dados/grande.csv`: gerados com `make dados` ou `./bin/gera_csv`.
- `dados/nao_divisivel.csv`: gerado com `./bin/gera_csv` ou automaticamente pelo `./valida.sh`.
- `resultados/*.csv`: gerados pelas execuções manuais.
- `saidas_validacao/`: criada pelo `./valida.sh` e removida com `./valida.sh --limpa`.

## Compilação

Na raiz do projeto:

```bash
make
```

Alvos disponíveis no `Makefile`:

- `make` (ou `make all`): compila `bin/gera_csv` e `bin/sequencial`.
- `make gera_csv`: compila apenas `bin/gera_csv`.
- `make sequencial`: compila apenas `bin/sequencial`.
- `make dados`: compila `bin/gera_csv` e gera `dados/pequeno.csv`, `dados/medio.csv` e `dados/grande.csv`.
- `make valida`: executa `./valida.sh`.
- `make clean`: remove `bin/` e `resultados/saida_*.csv`.

A versão OpenMP ainda não tem alvo dedicado no `Makefile`. Para compilá-la manualmente (o `./valida.sh` também faz isso automaticamente):

```bash
mkdir -p bin
gcc -O2 -Wall -Wextra -fopenmp -Iinclude -o bin/openmp src/processamento/ocorrencias_par.c src/processamento/entrada.c src/processamento/ocorrencias.c
```

## Dados de entrada

### Formato do CSV

Cabeçalho:

```csv
id,regiao,volume_kg,prazo_dias,dias,tentativas,status
```

| Coluna | Tipo | Domínio | Descrição |
|---|---|---|---|
| `id` | inteiro | `0..N-1` | Identificador da entrega |
| `regiao` | inteiro | `0..4` | `0=N`, `1=NE`, `2=CO`, `3=SE`, `4=S` |
| `volume_kg` | inteiro | `1..50` | Volume da encomenda em kg |
| `prazo_dias` | inteiro | `1..15` | Prazo contratado em dias |
| `dias` | inteiro | `>= 0` | Dias corridos até entrega ou data de referência |
| `tentativas` | inteiro | `0..5` | Número de tentativas de entrega realizadas |
| `status` | inteiro | `0..6` | Código de estado da entrega |

Códigos de `status`:

| Código | Nome | Significado |
|---|---|---|
| `0` | `EM_ESTOQUE` | Aguardando despacho no centro de distribuição |
| `1` | `EM_TRANSLADO` | Em transporte |
| `2` | `ENTREGUE` | Concluída |
| `3` | `AVARIADA` | Entregue ou apurada com dano |
| `4` | `EXTRAVIADA` | Perdida |
| `5` | `RECUSADA` | Recusada pelo destinatário |
| `6` | `ENDERECO_INVALIDO` | Destino não localizado |

### Como gerar os arquivos

Para gerar os três tamanhos sintéticos padrão (`pequeno`, `medio` e `grande`) com semente `42`:

```bash
make dados
```

Para gerar cada arquivo individualmente com semente `42`:

```bash
mkdir -p dados
./bin/gera_csv 10000 42 dados/pequeno.csv
./bin/gera_csv 10007 42 dados/nao_divisivel.csv
./bin/gera_csv 1000000 42 dados/medio.csv
./bin/gera_csv 10000000 42 dados/grande.csv
```

O quinto arquivo de entrada, `dados/caso_conhecido.csv` (20 registros), não é gerado pelo `gera_csv`: ele já acompanha o repositório junto com `dados/esperado_conhecido.csv`.

### Reprodutibilidade

O gerador em `src/geracao/generate_data.c` usa `srand()` e `rand()` da biblioteca padrão C. Por isso, a mesma semente só garante exatamente os mesmos registros quando executado com a mesma implementação da biblioteca C.

A referência de correção são os arquivos de saída esperada (como `dados/esperado_conhecido.csv` e eventuais arquivos `dados/esperado_<nome>.csv`). Para conferir se uma entrada regenerada ou existente produz o mesmo resultado da saída esperada correspondente, execute a versão sequencial e compare com `cmp` (exemplo com o caso de 20 registros):

```bash
mkdir -p resultados
./bin/sequencial dados/caso_conhecido.csv resultados/saida_caso_conhecido.csv
cmp resultados/saida_caso_conhecido.csv dados/esperado_conhecido.csv
```

## Execução

Sintaxe dos executáveis:

- Gerador: `./bin/gera_csv <N> <semente> <arquivo_saida.csv>`
  - `N`: quantidade de registros (`N > 0`)
  - `semente`: inteiro não negativo passado para `srand()`
  - `arquivo_saida.csv`: caminho do CSV de entrada a gerar
- Versão sequencial: `./bin/sequencial <entrada.csv> <saida.csv>`
  - `entrada.csv`: CSV de entregas
  - `saida.csv`: CSV da matriz consolidada
- Versão OpenMP: `./bin/openmp <entrada.csv> <saida.csv> <threads>`
  - `entrada.csv`: CSV de entregas
  - `saida.csv`: CSV da matriz consolidada
  - `threads`: número de threads OpenMP (`>= 1`)

Exemplo com `dados/pequeno.csv`:

```bash
mkdir -p resultados
./bin/sequencial dados/pequeno.csv resultados/saida_pequeno.csv
./bin/openmp dados/pequeno.csv resultados/saida_pequeno_omp.csv 4
```

O tempo de processamento é impresso em `stderr`:

```text
registros: <N> | tempo de processamento: <T> s
registros: <N> | threads: <P> | tempo de processamento: <T> s
```

A medição cobre apenas a etapa de processamento (classificação, cálculo, acumulação e, no OpenMP, a combinação das matrizes locais na matriz global), excluindo a leitura do arquivo de entrada e a gravação do arquivo de saída.

## Formato da saída

A saída é um CSV com cabeçalho e exatamente 30 linhas de dados (6 tipos x 5 regiões), incluindo células zeradas. A ordem das linhas é fixa: primeiro por tipo de ocorrência (`SEM_OCORRENCIA`, `ATRASO`, `AVARIA`, `EXTRAVIO`, `RECUSA_AUSENTE`, `ENDERECO_INVALIDO`) e, dentro de cada tipo, por região (`N`, `NE`, `CO`, `SE`, `S`).

Cabeçalho:

```csv
tipo,regiao,contagem,soma_atraso,custo_reais
```

Trecho de exemplo retirado de uma execução sobre `dados/pequeno.csv`:

```csv
tipo,regiao,contagem,soma_atraso,custo_reais
SEM_OCORRENCIA,N,527,0,0
SEM_OCORRENCIA,NE,1112,0,0
...
ATRASO,N,205,336,2033
ATRASO,NE,434,767,4471
```

## Regras do cenário em resumo

Tipos de ocorrência (códigos `0` a `5`): `SEM_OCORRENCIA`, `ATRASO`, `AVARIA`, `EXTRAVIO`, `RECUSA_AUSENTE`, `ENDERECO_INVALIDO`.

Ordem de precedência na classificação (vale a primeira regra satisfeita):

1. `status == 4` (`EXTRAVIADA`) -> `EXTRAVIO`
2. `status == 3` (`AVARIADA`) -> `AVARIA`
3. `status == 6` (`ENDERECO_INVALIDO`) -> `ENDERECO_INVALIDO`
4. `status == 5` (`RECUSADA`) ou (`status == 1` (`EM_TRANSLADO`) e `tentativas >= 3`) -> `RECUSA_AUSENTE`
5. `dias > prazo_dias` -> `ATRASO`
6. Caso contrário -> `SEM_OCORRENCIA`

Cálculo do atraso e do custo (valores inteiros em reais):

```text
atraso = max(0, dias - prazo_dias)
custo = FIXO[tipo] + POR_KG[tipo] * volume_kg + POR_DIA[tipo] * atraso
```

| Tipo | `FIXO` (R$) | `POR_KG` (R$/kg) | `POR_DIA` (R$/dia) |
|---|---|---|---|
| `SEM_OCORRENCIA` | 0 | 0 | 0 |
| `ATRASO` | 5 | 0 | 3 |
| `AVARIA` | 30 | 4 | 0 |
| `EXTRAVIO` | 50 | 8 | 0 |
| `RECUSA_AUSENTE` | 25 | 1 | 0 |
| `ENDERECO_INVALIDO` | 15 | 0 | 0 |

Todos os acumuladores (`contagem`, `soma_atraso` e `custo_reais`) usam `int64_t`: o pior custo unitário é R$ 450 (extravio de 50 kg), que em 10 milhões de registros chega a R$ 4,5 bilhões e excede inteiros de 32 bits.

## Validação

O script `valida.sh` verifica automaticamente:

- O caso de 20 registros (`dados/caso_conhecido.csv`) contra a saída calculada à mão (`dados/esperado_conhecido.csv`).
- A equivalência entre as versões sequencial e OpenMP com 1 e várias threads (`1 2 4 8` por padrão, repetido 3 vezes cada), exigindo igualdade exata byte a byte via `cmp` e soma da coluna `contagem` igual ao número de registros da entrada.
- A entrada `dados/nao_divisivel.csv` (10007 registros, gerada automaticamente se não existir), para exercitar a divisão não uniforme da carga entre threads.

Comandos de execução e opções:

```bash
# Valida pequeno.csv, nao_divisivel.csv, medio.csv e caso_conhecido.csv
./valida.sh
# Ou via Makefile
make valida

# Inclui dados/grande.csv na validação
./valida.sh --grande

# Personaliza a lista de threads e o número de repetições
THREADS="1 2 4" REPETICOES=5 ./valida.sh

# Remove a pasta saidas_validacao/
./valida.sh --limpa
```

A saída exibe uma tabela com quatro colunas (`entrada`, `threads`, `resultado` e `tempo`): cada linha corresponde à execução sequencial (`seq`) ou ao conjunto de repetições do OpenMP para uma quantidade de threads, com `OK` ou `FALHOU` e o tempo médio extraído do `stderr` (ou `-` se não houver). O script termina com código `0` se todos os testes passarem e com código diferente de zero se qualquer teste falhar.

A coluna de tempo só é informativa para entradas grandes (`medio.csv` e `grande.csv`). O caso de 20 registros (`dados/caso_conhecido.csv`) existe apenas para verificação de correção, cobrindo os 6 tipos de ocorrência, as regras de precedência e o pior caso de custo unitário (R$ 450), com saída de referência em `dados/esperado_conhecido.csv`.

## Limitações conhecidas

- A leitura do CSV (`src/processamento/entrada.c`) não valida os domínios dos campos (por exemplo, `regiao` fora de `0..4` pode acessar fora dos limites da matriz) e descarta o cabeçalho em um buffer fixo de 128 bytes.
- A geração de dados sintéticos depende de `rand()`/`srand()` da biblioteca C; a mesma semente pode produzir entradas diferentes entre bibliotecas C distintas.
- Todos os registros são carregados em memória antes do processamento e o número de registros é armazenado em `int` (32 bits).
- O `Makefile` ainda não define um alvo próprio para compilar `bin/openmp`, e o alvo `make testa` pressupõe a existência de `dados/esperado_pequeno.csv`, que não acompanha o repositório.
