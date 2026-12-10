# Projeto Final Integrador - Nível Ouro (OpenMPI) - Equipe 02

- **Integrantes:** João Davi Costa de Souza, Khey Niwa, Henrique Mascarenhas dos Prazeres da Silva
- **Disciplina:** Programação Paralela
- **Escopo deste diretório:** versão paralela em memória distribuída com OpenMPI (`ocorrencias_mpi.c`), script de validação automatizada (`valida_mpi.sh`) e documentação do Nível Ouro. O código comum em `src/comum/` e `include/`, assim como as versões sequencial, OpenMP inicial (Bronze) e OpenMP revisada (Prata), permanecem preservados intactos.

## Requisitos

- OpenMPI (`mpicc` e `mpirun`)
  - No Void Linux: `sudo xbps-install -S openmpi openmpi-devel`
- `gcc`, `make`, `bash`
- Utilitários padrão usados na validação: `cmp`, `awk`, `wc`, `rm`

## Ambiente de execução

- **Equipamento:** ThinkPad T480
- **Processador:** Intel Core i5-8350U (8ª geração, **4 núcleos físicos / 8 threads lógicas**)
- **Sistema operacional:** Void Linux (x86_64)
- **Flags de compilação:** `mpicc -O2 -Wall -Wextra -Iinclude` (mesmas flags de otimização das versões anteriores)

> **Nota sobre `-np 8` em 4 núcleos físicos:** por padrão, o OpenMPI contabiliza 1 slot por núcleo físico (`4` slots) e recusa lançar `8` processos sem opção explícita. Para utilizar as `8` threads lógicas do i5-8350U, execute `mpirun` com `--use-hwthread-cpus` (ou `--oversubscribe` caso queira ultrapassar o total de slots expostos pelo sistema). Acima de 4 processos há compartilhamento de núcleos físicos via Hyper-Threading (SMT).

## Estrutura

Todos os comandos devem ser executados **na raiz do repositório**:

```text
nivel_ouro/
├── README.md                 # Este documento
├── src/
│   └── ocorrencias_mpi.c     # Implementação distribuída em OpenMPI
├── valida_mpi.sh             # Script automatizado de validação (sequencial x OpenMPI)
├── resultados/               # Saídas de execuções manuais (.csv ignorados no git)
└── saidas_validacao/         # Saídas temporárias geradas pelo valida_mpi.sh (não versionado)
```

## Arquitetura distribuída

A versão OpenMPI segue o modelo **SPMD** com decomposição de domínio sobre o vetor de entregas `v[N]`:

1. **Entrada centralizada no `rank 0` (fora do cronômetro):** somente o `rank 0` valida os argumentos e lê o CSV via `le_entregas()` (`src/comum/entrada.c`). Eventuais erros de entrada são difundidos com `MPI_Bcast` para encerramento limpo em todos os processos.
2. **Tipo derivado `MPI_ENTREGA`:** definido com `MPI_Type_create_struct` + `MPI_Type_create_resized` sobre os 7 campos de `Entrega` (`include/generate_data.h`), garantindo portabilidade e contagens expressas diretamente em número de registros.
3. **Distribuição equilibrada (`N % size != 0`):**
   - `MPI_Bcast` difunde `N` a todos os processos.
   - Os primeiros `N % size` processos recebem `N / size + 1` registros e os demais recebem `N / size`, com deslocamentos contíguos e disjuntos (diferença máxima de 1 registro, sem omissões nem duplicações).
   - `MPI_Scatterv` distribui as fatias; o `rank 0` usa `MPI_IN_PLACE` para processar sua própria fatia diretamente sobre `v[0 .. local_n - 1]` sem alocação nem cópia redundante.
4. **Processamento local:** cada processo acumula em sua matriz privada `Celula M_local[6][5]` reutilizando integralmente `classifica()`, `calcula_atraso()` e `calcula_custo()` de `src/comum/ocorrencias.c`.
5. **Consolidação global:** como cada `Celula` armazena 3 campos `int64_t` contíguos (verificado via `_Static_assert`), toda a matriz de 30 células é consolidada no `rank 0` com uma única chamada `MPI_Reduce(..., 90, MPI_INT64_T, MPI_SUM, 0, MPI_COMM_WORLD)`.
6. **Cronometragem (Protocolo Seção 8.2):**
   - Alinhamento com `MPI_Barrier(MPI_COMM_WORLD)` imediatamente antes de `MPI_Wtime()`.
   - A região medida cobre `MPI_Bcast` de `N`, preparação/distribuição (`MPI_Scatterv`), processamento local e consolidação (`MPI_Reduce`).
   - O maior tempo local entre os processos é obtido via `MPI_Reduce(&t_local, &t_max, 1, MPI_DOUBLE, MPI_MAX, 0, MPI_COMM_WORLD)` e impresso em `stderr` apenas pelo `rank 0`.
7. **Saída centralizada no `rank 0` (fora do cronômetro):** apenas o `rank 0` grava o CSV final via `grava_csv()`.

## Compilação e execução

Na raiz do repositório:

```bash
# Compila bin/openmpi com mpicc -O2 -Wall -Wextra -Iinclude
make openmpi

# Gera dados/pequeno.csv, medio.csv e grande.csv (semente 42), se ainda nao existirem
make dados
```

Execução manual:

```bash
mkdir -p nivel_ouro/resultados
mpirun -np 4 ./bin/openmpi dados/medio.csv nivel_ouro/resultados/saida_medio_mpi.csv

# Com 8 processos no ThinkPad T480 (4 nucleos fisicos / 8 threads logicas)
mpirun --use-hwthread-cpus -np 8 ./bin/openmpi dados/grande.csv nivel_ouro/resultados/saida_grande_mpi.csv
```

Formato da medição impressa em `stderr` pelo `rank 0`:

```text
registros: <N> | processos: <P> | tempo de processamento: <T> s
```

## Validação automatizada

O script `nivel_ouro/valida_mpi.sh` testa `caso_conhecido.csv`, `pequeno.csv`, `nao_divisivel.csv` (10.007 registros), `medio.csv` e `grande.csv` com `1`, `2`, `4` e `8` processos (3 repetições por configuração), exigindo:

- Igualdade exata byte a byte (`cmp`) contra `bin/sequencial` (e contra `dados/esperado_conhecido.csv` no caso conhecido).
- Conservação exata da soma da coluna `contagem` (`sum == N`).

Comandos:

```bash
# Validacao completa (inclui grande.csv)
make valida_mpi
# ou diretamente:
./nivel_ouro/valida_mpi.sh

# Validacao rapida sem grande.csv
./nivel_ouro/valida_mpi.sh --sem-grande

# Personalizacao de processos, repeticoes ou flags do mpirun
PROCS="1 2 4 8" REPETICOES=1 MPI_FLAGS="--oversubscribe" ./nivel_ouro/valida_mpi.sh

# Remove saidas temporarias da validacao
./nivel_ouro/valida_mpi.sh --limpa
```
