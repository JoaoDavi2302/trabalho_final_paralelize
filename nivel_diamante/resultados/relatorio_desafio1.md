# Relatório Experimental — Nível Diamante (Desafio 1: Benchmark da Versão OpenMPI Inicial) — Equipe 02

- **Disciplina:** Programação Paralela — Projeto Final Integrador
- **Equipe 02:** João Davi Costa de Souza, Khey Niwa, Henrique Mascarenhas dos Prazeres da Silva
- **Cenário:** Consolidação de entregas logísticas em matriz de ocorrências (`6` tipos × `5` regiões), em C (`docs/cenario_matriz_ocorrencias.md`)
- **Escopo deste relatório:** Avaliação experimental rigorosa da versão **OpenMPI inicial** (produzida no Nível Ouro e preservada intacta em `nivel_ouro/src/ocorrencias_mpi.c`) em comparação com a **referência sequencial** (`src/sequencial/ocorrencias_seq.c`), em conformidade com o Protocolo Experimental (Seção 8).
- **Data da coleta experimental:** `2026-12-11`

---

## 1. Objetivo e Preservação do Código

O Desafio 1 do Nível Diamante estabelece a linha de base (*baseline*) de desempenho em memória distribuída da solução OpenMPI inicial sob condições controladas e reproduzíveis.

- **Preservação integral:** o código-fonte `nivel_ouro/src/ocorrencias_mpi.c` foi mantido **100% intacto**, sem qualquer alteração de lógica ou instrumentação, pois já implementava integralmente o protocolo da Seção 8 (`MPI_Barrier`, `MPI_Wtime()` cobrindo distribuição, processamento local e redução, e consolidação do maior tempo local via `MPI_Reduce(..., MPI_MAX)`).
- **Separação de artefatos:** todos os scripts de coleta, execução e análise, bem como as medições brutas e tabelas de síntese desta etapa, foram isolados em `nivel_diamante/`.

---

## 2. Ambiente Experimental e Reprodutibilidade

Dados extraídos integralmente de `nivel_diamante/resultados/ambiente.txt` (coletado em `2026-12-11 19:45:54 -03`, carga do sistema no início: `load average: 0,42, 0,88, 0,79`).

### 2.1 Hardware e Sistema Operacional

| Componente | Especificação |
| :--- | :--- |
| **Equipamento (DMI)** | Lenovo ThinkPad T480 (`20L6SAT500`) |
| **Processador** | `Intel(R) Core(TM) i5-8350U CPU @ 1.70GHz` (`x86_64`) |
| **Topologia de CPU** | **4 núcleos físicos** (`Core(s) per socket: 4`, `Socket(s): 1`) / **8 threads lógicas** (`CPU(s): 8`, `Thread(s) per core: 2`, SMT/Hyper-Threading ativo), 1 nó NUMA |
| **Frequência** | Mínima `400,0000 MHz` / Máxima `3600,0000 MHz` (`scaling MHz: 60%` na coleta) |
| **Hierarquia de cache** | L1d `128 KiB` (4×32 KiB), L1i `128 KiB` (4×32 KiB), L2 `1 MiB` (4×256 KiB), L3 `6 MiB` (compartilhada) |
| **Gerenciamento de energia** | Driver `intel_pstate`, governor `powersave`, `energy_performance_preference: balance_performance` |
| **Memória RAM** | `8.005.712 kB` (`7,6 GiB` no `free -h`; `4,2 GiB` disponíveis na coleta; `Swap: 0 B`) |
| **Sistema operacional** | Void Linux (`ID="void"`), kernel `Linux 6.18.60_1 x86_64 GNU/Linux` |

### 2.2 Toolchain, Flags e Comandos Exatos

- **Compilador C:** `gcc (GCC) 14.2.1 20250405` (também utilizado internamente pelo `mpicc`)
- **Runtime MPI:** `Open MPI 5.0.11` (`mpicc --showme`: `cc -I/usr/include -Wl,-rpath -Wl,/usr/lib64 -Wl,--enable-new-dtags -lmpi`)
- **Variáveis de ambiente MPI (`OMPI_*`, `PMIX_*`, `PRTE_*`, `MPI_*`):** nenhuma definida (configuração padrão do OpenMPI 5.0.11)
- **Flags de compilação equivalentes (`Makefile`):** `-O2 -Wall -Wextra -Iinclude`
- **Análise:** `Python 3.14.8` (biblioteca padrão)

**Compilação (na raiz do repositório):**
```bash
make -B sequencial openmpi
# Expande para:
gcc   -O2 -Wall -Wextra -Iinclude -o bin/sequencial src/sequencial/ocorrencias_seq.c src/comum/entrada.c src/comum/ocorrencias.c
mpicc -O2 -Wall -Wextra -Iinclude -o bin/openmpi    nivel_ouro/src/ocorrencias_mpi.c src/comum/entrada.c src/comum/ocorrencias.c
```

**Geração das entradas sintéticas (semente `42`):**
```bash
make dados
# ./bin/gera_csv 10000 42 dados/pequeno.csv
# ./bin/gera_csv 1000000 42 dados/medio.csv
# ./bin/gera_csv 10000000 42 dados/grande.csv
```

**Coleta de ambiente, benchmark e análise:**
```bash
./nivel_diamante/benchmark/coleta_ambiente_mpi.sh

VERSOES="seq mpi" ENTRADAS="pequeno medio grande" PROCS="1 2 4 8" \
AQUEC=1 REPS=5 SAIDA=nivel_diamante/resultados/brutos/principal_mpi.csv \
./nivel_diamante/benchmark/benchmark_mpi.sh

python3 nivel_diamante/benchmark/analisa_mpi.py
```

**Comandos individuais executados por repetição:**
```bash
# Referência sequencial
./bin/sequencial dados/<entrada>.csv nivel_diamante/saidas_tmp/out_seq_<entrada>_p1.csv

# OpenMPI com p em {1, 2, 4} (mapeamento padrão por núcleo físico)
mpirun -np <p> ./bin/openmpi dados/<entrada>.csv nivel_diamante/saidas_tmp/out_mpi_<entrada>_p<p>.csv

# OpenMPI com p = 8 (threads lógicas SMT sobre 4 núcleos físicos)
mpirun --use-hwthread-cpus -np 8 ./bin/openmpi dados/<entrada>.csv nivel_diamante/saidas_tmp/out_mpi_<entrada>_p8.csv
```

### 2.3 Notas Metodológicas de Ambiente

1. **Limitação de núcleos físicos e política para `p = 8` (SMT):** a CPU possui **4 núcleos físicos** e **8 threads lógicas (SMT/Hyper-Threading)**. No OpenMPI 5.0.11 (PRRTE), o número padrão de *slots* corresponde aos 4 núcleos físicos, recusando `-np 8` sem opção explícita. Para manter a grade completa `1, 2, 4, 8` (em consonância com o protocolo e com o Nível Prata), adotou-se `mpirun -np P` para `P ∈ {1, 2, 4}` (garantindo mapeamento por núcleo físico, sem colocar dois processos em irmãos SMT) e `mpirun --use-hwthread-cpus -np 8` exclusivamente para `P = 8`. Assim, `p = 8` executa sem *oversubscribe* lógico, porém compartilhando 2 processos por núcleo físico (SMT).
2. **Referência sequencial ($T_s$) no mesmo ambiente:** o Nível Prata havia sido executado em outra máquina (AMD Ryzen 5 5600GT, 6C/12T, Arch Linux, GCC 16.2.1). Em cumprimento estrito à Seção 8, a referência sequencial (`bin/sequencial`) foi executada **nesta mesma máquina e sessão** para todas as entradas, fornecendo o $T_s$ utilizado no cálculo de $S(p)$ e $E(p)$.

---

## 3. Entradas, Arquitetura e Protocolo de Medição

### 3.1 Entradas Experimentais

Cada registro da struct `Entrega` (`include/generate_data.h`) ocupa `12 bytes` (`int32_t id`, `int16_t dias`, `uint16_t regiao`, `uint8_t volume`, `uint8_t prazo_dias`, `uint8_t tentativas`, `uint8_t status`).

| Entrada | Arquivo | Registros ($N$) | Memória do vetor `Entrega[N]` | Tamanho em disco | Semente |
| :--- | :--- | ---: | ---: | ---: | :---: |
| **Pequeno** | `dados/pequeno.csv` | `10.000` | `120.000 B` (~117,2 KiB) | 180 KiB | `42` |
| **Médio** | `dados/medio.csv` | `1.000.000` | `12.000.000 B` (~11,44 MiB) | 20 MiB | `42` |
| **Grande** | `dados/grande.csv` | `10.000.000` | `120.000.000 B` (~114,44 MiB) | 204 MiB | `42` |
| *Caso conhecido (validação)* | `dados/caso_conhecido.csv` | `20` | `240 B` | 357 B | Fixo |

### 3.2 Fluxo de Execução e Escopo da Cronometragem

- **Referência sequencial (`src/sequencial/ocorrencias_seq.c`):** lê o CSV para `Entrega *v` (`le_entregas`), zera a matriz `Celula M[6][5]` (`720 B` = 30 células × 3 `int64_t`) e mede com `clock_gettime(CLOCK_MONOTONIC)` exclusivamente a função `processa(v, n, M)`, antes de gravar a saída com `grava_csv`.
- **OpenMPI inicial (`nivel_ouro/src/ocorrencias_mpi.c`):**
  1. **Fora do cronômetro:** apenas `rank 0` executa `le_entregas`, propaga o status de leitura (`MPI_Bcast(&ok, ...)`) e todos os ranks criam o tipo derivado `mpi_entrega` (`MPI_Type_create_struct` + `MPI_Type_create_resized`).
  2. **Alinhamento inicial:** `MPI_Barrier(MPI_COMM_WORLD)` seguido imediatamente de `t_ini = MPI_Wtime()`.
  3. **Dentro do cronômetro:**
     - `MPI_Bcast(&n, 1, MPI_INT, 0, MPI_COMM_WORLD)`;
     - Cálculo do particionamento equilibrado (`local_n = n/p + (rank < n%p)`) e alocação dinâmica de `sendcounts`/`displs` (`rank 0`) e `v_local` (`ranks > 0`);
     - Distribuição das fatias via `MPI_Scatterv` (com `MPI_IN_PLACE` no `rank 0`, transferindo $(p-1)/p$ do vetor para os demais ranks);
     - Processamento local da fatia em `Celula M_local[6][5]` (`processa`);
     - Consolidação da matriz global no `rank 0` via `MPI_Reduce(M_local, M_global, 90, MPI_INT64_T, MPI_SUM, 0, MPI_COMM_WORLD)`.
  4. **Fechamento da medição:** cada rank calcula `t_local = MPI_Wtime() - t_ini` e consolida o maior tempo local via `MPI_Reduce(&t_local, &t_max, 1, MPI_DOUBLE, MPI_MAX, 0, MPI_COMM_WORLD)`, reportando `t_max` em `stderr`.
  5. **Fora do cronômetro:** `rank 0` grava o CSV final (`grava_csv`).

### 3.3 Repetições, Métricas e Validação

- **Repetições:** `1` execução de aquecimento (registrada como `aquecimento` no CSV bruto e descartada das métricas) + `5` repetições medidas por configuração (`15` configurações × `6` execuções = **`90` execuções**).
- **Métricas:** mediana $T_p$ das 5 repetições medidas (em segundos), Speedup $S(p) = T_s / T_p$ e Eficiência $E(p) = (S(p) / p) \times 100\%$.
- **Critério de validação:** toda a aritmética da matriz (`contagem`, `soma_atraso`, `custo_reais`) usa inteiros exatos de 64 bits (`int64_t`), dispensando tolerância numérica de ponto flutuante. Antes da bateria, `bin/sequencial` é conferido byte a byte contra `dados/esperado_conhecido.csv` (`dados/caso_conhecido.csv`). Em cada uma das 90 execuções, a saída é conferida por **igualdade exata byte a byte (`cmp -s`)** contra o gabarito sequencial da respectiva entrada e pela invariante `soma(contagem) == N`.

---

## 4. Validação e Correção

| Verificação | Escopo | Critério | Resultado |
| :--- | :--- | :--- | :--- |
| Pré-validação do gabarito conhecido | `bin/sequencial` em `caso_conhecido.csv` | `cmp -s` vs. `esperado_conhecido.csv` | **OK** |
| Referência sequencial nas entradas | `pequeno`, `medio`, `grande` (`18` execuções) | `cmp -s` + `soma(contagem) == N` | **18/18 OK (0 falhas)** |
| OpenMPI inicial (`p = 1, 2, 4, 8`) | `pequeno`, `medio`, `grande` (`72` execuções) | `cmp -s` vs. `seq` + `soma(contagem) == N` | **72/72 OK (0 falhas)** |
| **Total geral** | **Todas as configurações (aquec. + medidas)** | **Igualdade exata + conservação** | **90/90 OK (0 falhas)** |

---

## 5. Resultados Experimentais

### 5.1 Tabela 1 — Medições Brutas (Todas as 90 Execuções)

Fonte integral (formato longo, uma linha por repetição): `nivel_diamante/resultados/brutos/principal_mpi.csv`. Abaixo estão transcritas todas as 90 medições (15 aquecimentos descartados + 75 repetições medidas), em segundos:

| Versão | Entrada ($N$) | Procs ($p$) | Aquec. (desc.) | Rep 1 (s) | Rep 2 (s) | Rep 3 (s) | Rep 4 (s) | Rep 5 (s) | Validação |
| :--- | :--- | :---: | ---: | ---: | ---: | ---: | ---: | ---: | :---: |
| Sequencial | `pequeno` (10.000) | 1 | 0,000099 | 0,000096 | 0,000098 | 0,000096 | 0,000101 | 0,000107 | 6/6 OK |
| OpenMPI inicial | `pequeno` (10.000) | 1 | 0,000107 | 0,000108 | 0,000119 | 0,000107 | 0,000103 | 0,000104 | 6/6 OK |
| OpenMPI inicial | `pequeno` (10.000) | 2 | 0,000118 | 0,000100 | 0,000102 | 0,000100 | 0,000159 | 0,000130 | 6/6 OK |
| OpenMPI inicial | `pequeno` (10.000) | 4 | 0,000105 | 0,000119 | 0,000101 | 0,000105 | 0,000105 | 0,000108 | 6/6 OK |
| OpenMPI inicial | `pequeno` (10.000) | 8 | 0,000191 | 0,000201 | 0,000218 | 0,000214 | 0,000209 | 0,000206 | 6/6 OK |
| Sequencial | `medio` (1.000.000) | 1 | 0,010475 | 0,011200 | 0,011136 | 0,011018 | 0,011041 | 0,010875 | 6/6 OK |
| OpenMPI inicial | `medio` (1.000.000) | 1 | 0,011666 | 0,011576 | 0,011422 | 0,011558 | 0,011251 | 0,011240 | 6/6 OK |
| OpenMPI inicial | `medio` (1.000.000) | 2 | 0,010116 | 0,009742 | 0,009544 | 0,009524 | 0,009513 | 0,009772 | 6/6 OK |
| OpenMPI inicial | `medio` (1.000.000) | 4 | 0,010147 | 0,008941 | 0,008844 | 0,009010 | 0,009079 | 0,009150 | 6/6 OK |
| OpenMPI inicial | `medio` (1.000.000) | 8 | 0,012153 | 0,011768 | 0,011693 | 0,011952 | 0,011944 | 0,011932 | 6/6 OK |
| Sequencial | `grande` (10.000.000) | 1 | 0,101711 | 0,102680 | 0,108354 | 0,109170 | 0,108433 | 0,107591 | 6/6 OK |
| OpenMPI inicial | `grande` (10.000.000) | 1 | 0,108899 | 0,108698 | 0,109084 | 0,111999 | 0,106473 | 0,108767 | 6/6 OK |
| OpenMPI inicial | `grande` (10.000.000) | 2 | 0,095067 | 0,136351 | 0,180397 | 0,103762 | 0,106044 | 0,157088 | 6/6 OK |
| OpenMPI inicial | `grande` (10.000.000) | 4 | 0,137684 | 0,109142 | 0,111839 | 0,113883 | 0,113193 | 0,125930 | 6/6 OK |
| OpenMPI inicial | `grande` (10.000.000) | 8 | 0,489318 | 0,315915 | 0,253749 | 0,415603 | 0,531439 | 0,320863 | 6/6 OK |

### 5.2 Tabela 2 — Síntese Experimental (Sequencial × OpenMPI Inicial)

Fonte: `nivel_diamante/resultados/tabelas/sintese_mpi.csv` e `sintese_mpi.md`.

| Versão | Entrada (registros) | Processos ($p$) | Mediana (s) | Mín (s) | Máx (s) | Desvio-padrão (s) | CV | Speedup $S(p)$ | Eficiência $E(p)$ |
| :--- | :--- | :---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Sequencial | `pequeno` (10.000) | 1 | 0,000098 | 0,000096 | 0,000107 | 0,000005 | 4,7% | 1,00 | 100,0% |
| OpenMPI inicial | `pequeno` (10.000) | 1 | 0,000107 | 0,000103 | 0,000119 | 0,000006 | 6,0% | 0,92 | 91,6% |
| OpenMPI inicial | `pequeno` (10.000) | 2 | 0,000102 | 0,000100 | 0,000159 | 0,000026 | 25,6% | 0,96 | 48,0% |
| OpenMPI inicial | `pequeno` (10.000) | 4 | 0,000105 | 0,000101 | 0,000119 | 0,000007 | 6,5% | 0,93 | 23,3% |
| OpenMPI inicial | `pequeno` (10.000) | 8 | 0,000209 | 0,000201 | 0,000218 | 0,000007 | 3,2% | 0,47 | 5,9% |
| Sequencial | `medio` (1.000.000) | 1 | 0,011041 | 0,010875 | 0,011200 | 0,000124 | 1,1% | 1,00 | 100,0% |
| OpenMPI inicial | `medio` (1.000.000) | 1 | 0,011422 | 0,011240 | 0,011576 | 0,000161 | 1,4% | 0,97 | 96,7% |
| OpenMPI inicial | `medio` (1.000.000) | 2 | 0,009544 | 0,009513 | 0,009772 | 0,000127 | 1,3% | **1,16** | 57,8% |
| OpenMPI inicial | `medio` (1.000.000) | 4 | 0,009010 | 0,008844 | 0,009150 | 0,000119 | 1,3% | **1,23** | 30,6% |
| OpenMPI inicial | `medio` (1.000.000) | 8 | 0,011932 | 0,011693 | 0,011952 | 0,000119 | 1,0% | 0,93 | 11,6% |
| Sequencial | `grande` (10.000.000) | 1 | 0,108354 | 0,102680 | 0,109170 | 0,002613 | 2,4% | 1,00 | 100,0% |
| OpenMPI inicial | `grande` (10.000.000) | 1 | 0,108767 | 0,106473 | 0,111999 | 0,001971 | 1,8% | 1,00 | 99,6% |
| OpenMPI inicial | `grande` (10.000.000) | 2 | 0,136351 | 0,103762 | 0,180397 | 0,032977 | 24,2% | 0,79 | 39,7% |
| OpenMPI inicial | `grande` (10.000.000) | 4 | 0,113193 | 0,109142 | 0,125930 | 0,006482 | 5,7% | 0,96 | 23,9% |
| OpenMPI inicial | `grande` (10.000.000) | 8 | 0,320863 | 0,253749 | 0,531439 | 0,108357 | 33,8% | 0,34 | 4,2% |

*(Valores exatos com 4 casas decimais no CSV: `pequeno` $S = 0{,}9159 / 0{,}9608 / 0{,}9333 / 0{,}4689$; `medio` $S = 0{,}9666 / 1{,}1569 / 1{,}2254 / 0{,}9253$; `grande` $S = 0{,}9962 / 0{,}7947 / 0{,}9573 / 0{,}3377$.)*

### 5.3 Sobrecusto de 1 Processo OpenMPI vs. Sequencial

Fonte: `nivel_diamante/resultados/tabelas/mpi1_vs_seq.csv` e `mpi1_vs_seq.md`.

| Versão | Entrada ($N$) | Mediana Seq $T_s$ (s) | Mediana MPI 1 proc $T_1$ (s) | Diferença ($T_1 - T_s$) | Razão ($T_1 / T_s$) | Sobrecusto |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: |
| OpenMPI inicial | `pequeno` (10.000) | 0,000098 | 0,000107 | +0,000009 s (+9 µs) | 1,092 | **+9,2%** |
| OpenMPI inicial | `medio` (1.000.000) | 0,011041 | 0,011422 | +0,000381 s (+381 µs) | 1,035 | **+3,5%** |
| OpenMPI inicial | `grande` (10.000.000) | 0,108354 | 0,108767 | +0,000413 s (+413 µs) | 1,004 | **+0,4%** |

Com `p = 1`, o `rank 0` usa `MPI_IN_PLACE` no `MPI_Scatterv` e não realiza transferências entre processos; o sobrecusto absoluto permanece abaixo de `0,5 ms` e dilui-se rapidamente com o tamanho da entrada (`9,2% → 3,5% → 0,4%`), confirmando que a versão MPI com 1 processo tem desempenho praticamente idêntico ao sequencial na carga grande (`S(1) = 1,00`, `E(1) = 99,6%`).

---

## 6. Análise Crítica de Desempenho, Gargalos e Variabilidade

### 6.1 Comportamento por Regime de Entrada

1. **Entrada `pequeno` (`10.000` registros, ~117 KiB) — Regime dominado por latência:**
   - O processamento sequencial dura apenas `98 µs`. Mesmo com dados minúsculos, o custo fixo das operações coletivas (`MPI_Barrier`, `MPI_Bcast`, `MPI_Scatterv` e dois `MPI_Reduce`) equivale ou supera o tempo economizado na computação, mantendo o tempo MPI entre `102 µs` (`p=2`) e `105 µs` (`p=4`) e saltando para `209 µs` (`p=8`, `S = 0,47`, `E = 5,9%`) quando os 8 processos disputam sincronização sobre 4 núcleos físicos.

2. **Entrada `medio` (`1.000.000` registros, ~11,44 MiB) — Regime com ganho moderado limitado por comunicação:**
   - Foi a única entrada que obteve speedup acima de 1: **`1,16x`** em `p=2` (`E = 57,8%`) e **`1,23x`** em `p=4` (`E = 30,6%`), com baixíssima variabilidade entre repetições (`CV ≤ 1,4%` em todas as configurações).
   - O teto modesto de `1,23x` em 4 núcleos físicos (contra um limite computacional ideal de ~4x) mostra que, mesmo com `12 MB`, a distribuição centralizada já consome mais da metade do tempo total: se a computação cair de `11,04 ms` para `~2,76 ms` em 4 núcleos, os `~6,25 ms` restantes em `0,009010 s` correspondem majoritariamente à alocação e transferência dos `9 MB` pelo `MPI_Scatterv`.
   - Em `p = 8`, o aumento do volume total transferido (`10,5 MB`), o maior *fan-out* do `rank 0` e a contenção SMT sobre 4 núcleos físicos revertem o ganho (`0,011932 s`, `S = 0,93`, `E = 11,6%`).

3. **Entrada `grande` (`10.000.000` registros, ~114,44 MiB) — Inversão de escalabilidade (*slowdown*) por gargalo de distribuição e memória:**
   - Diferentemente da intuição comum de que entradas maiores sempre escalam melhor, em `grande` a versão OpenMPI inicial apresentou **slowdown em todas as contagens paralelas**: `S(2) = 0,79` (`0,136 s`), `S(4) = 0,96` (`0,113 s`) e `S(8) = 0,34` (`0,321 s`).
   - **Análise quantitativa da causa:**
     - **Baixa intensidade aritmética (custo por byte muito baixo):** o sequencial processa `10^7` registros (`120 MB`) em `0,108354 s`, ou seja, apenas **`10,84 ns/registro`** (~`1,11 GB/s` de vazão de processamento). A computação por entrega envolve somente comparações de inteiros e poucas adições/multiplicações em `int64_t`.
     - **Volume centralizado no `MPI_Scatterv`:** enquanto `p = 1` evita cópia (`MPI_IN_PLACE`), `p = 2, 4, 8` obrigam o `rank 0` a enviar **`60 MB` (`p=2`), `90 MB` (`p=4`) e `105 MB` (`p=8`)** para os demais processos dentro da janela cronometrada. Como o problema tem intensidade aritmética muito baixa, o custo de transferir cada byte por IPC entre processos rivais na mesma máquina ultrapassa facilmente os `10,8 ns/registro` economizados ao paralelizar o laço `processa`.
     - **Tipo derivado `MPI_Type_create_struct`:** `ocorrencias_mpi.c` transfere o vetor usando um tipo derivado estruturado de 7 campos (em vez de um bloco contíguo de bytes/struct), o que pode acionar empacotamento/desempacotamento (*pack/unpack*) ou impedir caminhos otimizados de cópia direta de memória (*single-copy* CMA/KNEM/XPMEM) no OpenMPI 5.
     - **Alocação (`malloc`) e *first-touch page faults* dentro da janela cronometrada:** nos `ranks > 0`, `v_local` é alocado via `malloc` (`15 MB` a `60 MB` por rank) já dentro do cronômetro; o Linux só mapeia fisicamente essas páginas sob demanda durante a escrita do `MPI_Scatterv`, gerando milhares de *minor page faults* concorrentes (em `60 MB`, são ~`15.360` páginas de 4 KiB).
     - **Contenção de memória, cache L3 e SMT em `p = 8`:** com 8 processos simultâneos em um Intel Core i5-8350U (4 núcleos físicos, cache L3 de apenas `6 MiB`, CPU mobile de 15 W sob governor `powersave`), o *working set* somado (`~225 MB` entre `v` no rank 0 e os `v_local` nos ranks 1..7) estoura amplamente a L3 e satura o barramento de memória e as unidades compartilhadas em SMT, degradando o tempo mediano para `0,320863 s` (~`3×` mais lento que o sequencial).
     - **Nota sobre a redução final (`MPI_Reduce`):** cada matriz `M_local` ocupa apenas **`720 bytes`** (`90 × int64_t`). Portanto, a consolidação final **não** é o gargalo em `medio` nem em `grande`; o gargalo dominante é a **distribuição inicial da entrada**.

### 6.2 Análise da Variabilidade Entre Repetições

O script de análise sinalizou variabilidade elevada (`CV ≥ 5%` ou amplitude `≥ 15%`) em dois grupos distintos:

- **Regime de microssegundos (`pequeno`):** `p=1` (CV `6,0%`), `p=2` (CV `25,6%`, com pico isolado de `0,000159 s` na rep. 4 frente à mediana de `0,000102 s`) e `p=4` (CV `6,5%`). Como o tempo total é ~`100 µs`, qualquer preempção breve do escalonador do SO ou jitter na barreira adiciona dezenas de microssegundos, elevando o CV relativo.
- **Regime de alta pressão de memória/IPC (`grande`):**
  - `mpi grande p=2`: `0,103762 s` a `0,180397 s` (**CV = 24,2%**, amplitude `56,2%`) — curiosamente a mediana de `p=2` (`0,136 s`) ficou até pior que a de `p=4` (`0,113 s`), refletindo forte sensibilidade do protocolo *rendezvous* / cópia de `60 MB` em uma única mensagem ponto-a-ponto e oscilações de frequência (`powersave` / boost dinâmico).
  - `mpi grande p=4`: `0,109142 s` a `0,125930 s` (**CV = 5,7%**, amplitude `14,8%`).
  - `mpi grande p=8`: `0,253749 s` a `0,531439 s` (**CV = 33,8%**, amplitude `86,5%`) — forte instabilidade decorrente da contenção simultânea de 8 processos disputando 4 núcleos físicos (SMT), barramento de RAM e limite térmico/de potência do notebook durante a transferência de `105 MB`.

O uso da **mediana** (como exigido pela Seção 8) foi essencial para evitar que picos extremos (como `0,531 s` em `grande p=8` ou `0,180 s` em `grande p=2`) distorcessem ainda mais a métrica central.

---

## 7. Direcionamento para os Próximos Desafios do Nível Diamante

Os resultados do Desafio 1 fornecem evidências claras e quantitativas para orientar a etapa de diagnóstico fino e otimização do OpenMPI:

1. **Instrumentação de diagnóstico (sem alterar a versão inicial):** medir separadamente `T_alloc`, `T_scatterv`, `T_processa` e `T_reduce` em uma cópia diagnóstica para quantificar exatamente quanto dos `113 ms` (`p=4`) e `321 ms` (`p=8`) em `grande` vem da comunicação, dos *page faults* e da computação.
2. **Hipóteses candidatas de otimização (preservando o trabalho computacional e a versão inicial):**
   - **Substituição do tipo derivado `MPI_Type_create_struct` por transferência contígua (`MPI_BYTE` / `MPI_Type_contiguous`):** como `sizeof(Entrega) == 12` tem layout contíguo em memória na mesma arquitetura homogênea, verificar se a eliminação do *datatype* estruturado reduz o custo de *pack/unpack* no `MPI_Scatterv`.
   - **Eliminação da distribuição centralizada via leitura particionada/paralela (`MPI_File` ou leitura por fatia de arquivo fora do cronômetro) ou pré-alocação/pipeline com `MPI_Iscatterv` em blocos:** avaliar, dentro dos limites do protocolo experimental, estratégias que reduzam o volume trafegado por *rank* ou sobreponham comunicação e computação em blocos que caibam na cache L2/L3.
   - **Comparação final justa (Sequencial × OpenMP revisada × OpenMPI):** reexecutar `bin/openmp_rev` neste mesmo hardware (ThinkPad T480) quando chegar a etapa de comparação entre modelos, para contrastar memória compartilhada (zero cópia do vetor de `120 MB`) versus memória distribuída (custo explícito de envio de dados).

---

## 8. Inventário de Artefatos Gerados (Desafio 1)

| Arquivo | Descrição |
| :--- | :--- |
| `nivel_diamante/benchmark/coleta_ambiente_mpi.sh` | Script de coleta de hardware, SO, GCC, OpenMPI, flags e comandos |
| `nivel_diamante/benchmark/benchmark_mpi.sh` | Executor de benchmark (`seq` + `mpi`, 1 aquec. + 5 reps, validação `cmp -s` + `soma(contagem)`) |
| `nivel_diamante/benchmark/analisa_mpi.py` | Script Python (stdlib) que gera Tabela 2, `mpi1_vs_seq` e diagnóstico de variabilidade |
| `nivel_diamante/resultados/ambiente.txt` | Registro completo do ambiente de execução (incluindo nota de SMT para `p = 8`) |
| `nivel_diamante/resultados/brutos/principal_mpi.csv` | Tabela 1 — medições brutas das 90 execuções |
| `nivel_diamante/resultados/tabelas/sintese_mpi.csv` | Tabela 2 — síntese experimental em CSV |
| `nivel_diamante/resultados/tabelas/sintese_mpi.md` | Tabela 2 — síntese experimental em Markdown |
| `nivel_diamante/resultados/tabelas/mpi1_vs_seq.csv` | Comparação OpenMPI 1 processo × Sequencial em CSV |
| `nivel_diamante/resultados/tabelas/mpi1_vs_seq.md` | Comparação OpenMPI 1 processo × Sequencial em Markdown |
| `nivel_diamante/resultados/relatorio_desafio1.md` | Este relatório consolidado do Desafio 1 |
