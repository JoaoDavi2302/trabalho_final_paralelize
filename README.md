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
└── nivel_ouro/              # versão OpenMPI distribuída, valida_mpi.sh e README do Ouro
```

| Executável | Fonte | Nível |
|---|---|---|
| `bin/gera_csv` | `src/geracao/` | comum |
| `bin/sequencial` | `src/sequencial/ocorrencias_seq.c` | comum (referência) |
| `bin/openmp` | `nivel_bronze/src/ocorrencias_par.c` | Bronze (OpenMP inicial) |
| `bin/openmp_rev` | `nivel_prata/implementacao/ocorrencias_par_rev.c` | Prata (OpenMP revisada) |
| `bin/openmpi` | `nivel_ouro/src/ocorrencias_mpi.c` | Ouro (OpenMPI) |

A versão OpenMP inicial do Nível Bronze permanece preservada intacta em `nivel_bronze/src/ocorrencias_par.c` (`bin/openmp`), enquanto a versão OpenMP revisada do Nível Prata está em `nivel_prata/implementacao/ocorrencias_par_rev.c` (`bin/openmp_rev`).

## Uso rápido

Todos os comandos abaixo devem ser executados na raiz do projeto:

```bash
make            # compila gera_csv, sequencial, openmp e openmp_rev em bin/
make openmpi    # compila bin/openmpi com mpicc (Nível Ouro)
make dados      # gera dados/pequeno.csv, medio.csv e grande.csv (semente 42)
make valida     # validação do Bronze (sequencial x OpenMP inicial)
make valida_rev # revalidação do Prata (sequencial x OpenMP revisada)
make valida_mpi # validação do Ouro (sequencial x OpenMPI)
```

Os comandos completos do Nível Prata (ambiente, benchmarks, piloto de bloco, comparação oficial, revalidação com `CHUNK_SIZE=3` e geração de tabelas/gráficos) estão documentados em [`nivel_prata/README.md`](nivel_prata/README.md).

Detalhes de cada nível:

- [Nível Bronze](nivel_bronze/README.md)
- [Nível Prata](nivel_prata/README.md)
- [Nível Ouro](nivel_ouro/README.md)
