# Projeto Final Integrador — Programação Paralela — Equipe 02

- **Integrantes:** João Davi Costa de Souza, Khey Niwa, Henrique Mascarenhas dos Prazeres da Silva
- **Cenário:** consolidação de entregas logísticas em uma matriz de ocorrências (6 tipos × 5 regiões), em C. A especificação está em [`docs/cenario_matriz_ocorrencias.md`](docs/cenario_matriz_ocorrencias.md).

## Organização do repositório

A raiz guarda o que é **comum** a todos os níveis. Cada nível tem uma pasta própria com o que é **exclusivo** dele.

```text
.
├── Makefile                 # compila todos os executáveis em bin/ e gera os dados
├── docs/                    # especificação do cenário
├── include/                 # cabeçalhos comuns
├── src/
│   ├── geracao/             # gerador sintético de entradas (semente)
│   ├── comum/               # leitura do CSV e regras de negócio
│   └── sequencial/          # versão sequencial de referência
├── dados/                   # caso conhecido + saída esperada (os demais CSVs são gerados)
├── nivel_bronze/            # versão OpenMP inicial, valida.sh e README do Bronze
├── nivel_prata/             # versão OpenMP revisada, benchmark e resultados do Prata
├── nivel_ouro/              # versão OpenMPI inicial, valida_mpi.sh e README do Ouro
└── nivel_diamante/          # versão OpenMPI revisada, diagnóstico, benchmark, gráficos e resultados do Diamante
```

| Executável | Fonte | Nível |
|---|---|---|
| `bin/gera_csv` | `src/geracao/` | comum |
| `bin/sequencial` | `src/sequencial/ocorrencias_seq.c` | comum (referência) |
| `bin/openmp` | `nivel_bronze/src/ocorrencias_par.c` | Bronze (OpenMP inicial) |
| `bin/openmp_rev` | `nivel_prata/implementacao/ocorrencias_par_rev.c` | Prata (OpenMP revisada) |
| `bin/openmpi` | `nivel_ouro/src/ocorrencias_mpi.c` | Ouro (OpenMPI inicial) |
| `bin/openmpi_rev` | `nivel_diamante/implementacao/ocorrencias_mpi_rev.c` | Diamante (OpenMPI revisada) |
| `bin/openmpi_diag` | `nivel_diamante/implementacao/ocorrencias_mpi_diag.c` | Diamante (diagnóstico por fases) |

As versões iniciais do Nível Bronze (`nivel_bronze/src/ocorrencias_par.c`) e do Nível Ouro (`nivel_ouro/src/ocorrencias_mpi.c`) permanecem preservadas intactas, enquanto as versões revisadas residem em `nivel_prata/implementacao/ocorrencias_par_rev.c` (`bin/openmp_rev`) e `nivel_diamante/implementacao/ocorrencias_mpi_rev.c` (`bin/openmpi_rev`).

## Uso rápido

Todos os comandos abaixo devem ser executados na raiz do projeto:

```bash
make            # compila gera_csv, sequencial, openmp e openmp_rev em bin/
make openmpi    # compila bin/openmpi com mpicc (Nível Ouro)
make openmpi_rev # compila bin/openmpi_rev com mpicc (Nível Diamante)
make dados      # gera dados/pequeno.csv, medio.csv e grande.csv (semente 42)
make valida     # validação do Bronze (sequencial x OpenMP inicial)
make valida_rev # revalidação do Prata (sequencial x OpenMP revisada)
make valida_mpi # validação do Ouro (sequencial x OpenMPI inicial)
make valida_mpi_rev # revalidação do Diamante (sequencial x OpenMPI revisada)
```

Os comandos completos de reprodução estão documentados em [`nivel_prata/README.md`](nivel_prata/README.md) e [`nivel_diamante/README.md`](nivel_diamante/README.md).

Detalhes de cada nível:

- [Nível Bronze](nivel_bronze/README.md)
- [Nível Prata](nivel_prata/README.md)
- [Nível Ouro](nivel_ouro/README.md)
- [Nível Diamante](nivel_diamante/README.md)
