# Relatório Completo — Nível Diamante (Desafios 1 a 5) — Equipe 02

- **Disciplina:** Programação Paralela — Projeto Final Integrador
- **Equipe 02:** João Davi Costa de Souza, Khey Niwa, Henrique Mascarenhas dos Prazeres da Silva
- **Cenário:** Consolidação de entregas logísticas em matriz de ocorrências (`6` tipos × `5` regiões), em C (`docs/cenario_matriz_ocorrencias.md`)
- **Fonte dos dados:** bateria unificada executada em **`2026-12-12`** (`18:53:34` a `18:59:50 -03`, duração total `6 min 16 s`) no ambiente **AMD Ryzen 7 5700X (8C/16T)** (`~/resultados_diamante_ryzen/nivel_diamante/resultados/`)

---

## 1. Auditoria de Integridade dos Resultados (`~/resultados_diamante_ryzen`)

### 1.1 Verificação de completude e validação (`300/300 OK`)

Todas as etapas da bateria automatizada (`rodar_tudo_diamante.sh`) concluíram com código de saída `0`, compilação limpa (sem avisos) e **zero falhas de validação** (igualdade exata byte a byte via `cmp -s` contra `bin/sequencial`, pré-validado contra `dados/esperado_conhecido.csv`, além da invariante `soma(contagem) == N`):

| Etapa / Desafio | Arquivo bruto (`brutos/`) | Tabelas geradas (`tabelas/`) | Execuções | Validação | Status |
| :--- | :--- | :--- | ---: | :---: | :---: |
| **Ambiente** | — | `ambiente.txt` | — | — | **OK** |
| **Desafio 1** (`seq` × `mpi`) | `principal_mpi.csv` | `sintese_mpi.{csv,md}`, `mpi1_vs_seq.{csv,md}` | `90` (15 aquec. + 75 med.) | **90/90 OK** | **OK** |
| **Desafio 2** (`openmpi_diag`) | `diagnostico_fases.csv` | `diagnostico_fases.{csv,md}` | `18` (3 aquec. + 15 med.) | **18/18 OK** | **OK** |
| **Desafio 4** (`seq` + `mpi` × `mpi_rev`) | `comparacao_mpi.csv` | `comparacao_mpi.{csv,md}` | `30` (5 aquec. + 25 med.) | **30/30 OK** | **OK** |
| **Desafio 5** (`seq` × `omp_rev` × `mpi_rev`) | `comparacao_integrada.csv` | `comparacao_integrada.{csv,md}` | `162` (27 aquec. + 135 med.) | **162/162 OK** | **OK** |
| **Log integral** | `execucao.log` (385 linhas) | — | **300 execuções totais** | **300/300 OK (0 falhas)** | **OK** |

### 1.2 Pontos de atenção encontrados na auditoria (higiene dos dados)

1. **Arquivos herdados do clone anterior (ThinkPad T480) presentes na pasta:**
   - Os arquivos `validacao/valida_mpi_rev.txt`, `validacao/valida_mpi_rev_b3.txt` e `relatorio_desafio1.md` **não foram regerados** por `rodar_tudo_diamante.sh`; eles vieram do repositório clonado (foram gerados anteriormente no ThinkPad T480, com `seq grande ≈ 0,117 s` / `2026-12-11`).
   - **Impacto:** nenhum sobre os dados dos Desafios 1, 2, 4 e 5 do Ryzen (todos recém-gerados em `2026-12-12 18:53–18:59`), pois **todas as 192 execuções de `openmpi_rev`** nos Desafios 4 e 5 foram validadas byte a byte contra `bin/sequencial` no próprio Ryzen (`0` falhas). Ainda assim, **não misture** os tempos de `valida_mpi_rev.txt` nem `relatorio_desafio1.md` no relatório final baseado no Ryzen (e, se desejar o log dedicado de `valida_mpi_rev.sh` no Ryzen, basta rodá-lo separadamente).
2. **Execução em WSL2 (Ubuntu 26.04 LTS sobre Windows):**
   - O kernel reportado é `Linux 6.18.58.1-microsoft-standard-WSL2 x86_64`.
   - A RAM visível pela VM WSL2 é **`7,7 GiB`** (`8.091.524 kB`, com `7,1 GiB` livres e `2,0 GiB` de Swap com `0 B` em uso) — comportamento padrão do WSL2 ao alocar ~50% dos 16 GB físicos do host. Isso é mais que suficiente para o pico de ~306 MiB da entrada `grande.csv` (`204 MiB` em disco).
   - Em WSL2, os arquivos `/sys/class/dmi/id/*` (modelo da placa) e `/sys/devices/system/cpu/.../cpufreq` (governor) não são expostos pelo kernel virtualizado — por isso essas duas seções ficaram vazias em `ambiente.txt` (comportamento normal e esperado).
   - `mpirun --version` exibiu aviso cosmético de arquivo de ajuda ausente do pacote Ubuntu (`help-schizo-ompi.txt`), sem qualquer efeito nas execuções; `ompi_info --version` confirmou **`Open MPI v5.0.10`**.
3. **Sem contaminação por SMT:**
   - Como o Ryzen 7 5700X expõe **8 núcleos físicos** (`16` threads lógicas), **todas** as configurações `p ∈ {1, 2, 4, 8}` executaram com `mpirun -np P` padrão em **núcleos físicos dedicados** (sem `--use-hwthread-cpus` e sem oversubscribe).

---

## 2. Ambiente Experimental e Reprodutibilidade

Extraído de `~/resultados_diamante_ryzen/nivel_diamante/resultados/ambiente.txt` (`2026-12-12 18:53:34 -03`, `load average: 0,30, 0,13, 0,05`):

| Componente | Especificação |
| :--- | :--- |
| **Processador** | `AMD Ryzen 7 5700X 8-Core Processor` (`x86_64`) |
| **Topologia de CPU** | **8 núcleos físicos** (`Core(s) per socket: 8`, `Socket(s): 1`) / **16 threads lógicas** (`CPU(s): 16`, `Thread(s) per core: 2`), 1 nó NUMA |
| **Hierarquia de cache** | L1d `256 KiB` (8×32 KiB), L1i `256 KiB` (8×32 KiB), L2 `4 MiB` (8×512 KiB), **L3 `32 MiB`** (1 instância compartilhada) |
| **Memória RAM (VM WSL2)** | `8.091.524 kB` (`7,7 GiB` visíveis na VM; `7,1 GiB` disponíveis; `Swap: 2,0 GiB` com `0 B` em uso; host com 16 GB) |
| **Sistema operacional** | `Ubuntu 26.04 LTS` em **WSL2** — kernel `Linux 6.18.58.1-microsoft-standard-WSL2 x86_64 GNU/Linux` |
| **Compilador e OpenMP** | `gcc (Ubuntu 15.2.0-16ubuntu1) 15.2.0`, `libgomp`, `_OPENMP = 201511` |
| **OpenMPI** | `Open MPI v5.0.10` (`mpicc` usando o mesmo `gcc 15.2.0`) |
| **Variáveis de ambiente** | Nenhuma variável `OMP_*`/`GOMP_*`/`OMPI_*`/`PMIX_*`/`PRTE_*` definida (padrão dos runtimes) |
| **Flags de compilação** | `-O2 -Wall -Wextra -Iinclude` (acrescido de `-fopenmp` em `bin/openmp_rev`) |
| **Análise** | `Python 3.14.4` (somente biblioteca padrão) |

### Comandos exatos executados
```bash
# Compilação limpa
make -B gera_csv sequencial openmp_rev openmpi openmpi_rev
mpicc -O2 -Wall -Wextra -Iinclude -o nivel_diamante/diagnostico/openmpi_diag \
  nivel_diamante/diagnostico/ocorrencias_mpi_diag.c src/comum/entrada.c src/comum/ocorrencias.c

# Entradas sintéticas (semente 42): pequeno (10.000), medio (1.000.000), grande (10.000.000)
make dados

# Execução (todos os p em {1, 2, 4, 8} em núcleos físicos, sem --use-hwthread-cpus)
./bin/sequencial dados/<entrada>.csv <saida.csv>
./bin/openmp_rev dados/<entrada>.csv <saida.csv> <threads>
mpirun -np <p> ./bin/<openmpi|openmpi_rev> dados/<entrada>.csv <saida.csv>
```

---

## 3. Desafio 1 — Benchmark da Versão OpenMPI Inicial

Fonte: `brutos/principal_mpi.csv` (`90/90 OK`), `tabelas/sintese_mpi.csv` e `tabelas/mpi1_vs_seq.csv`. O código `nivel_ouro/src/ocorrencias_mpi.c` permaneceu intacto, medindo com `MPI_Barrier` + `MPI_Wtime()` + `MPI_Reduce(..., MPI_MAX)` após leitura e antes da gravação.

### 3.1 Tabela 2 — Síntese Experimental (Sequencial × OpenMPI inicial)

| Versão | Entrada (registros) | Processos ($p$) | Mediana (s) | Mín (s) | Máx (s) | Desvio (s) | CV | Speedup $S(p)$ | Eficiência $E(p)$ |
| :--- | :--- | :---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Sequencial | `pequeno` (10.000) | 1 | 0,000074 | 0,000074 | 0,000087 | 0,000006 | 7,9% | 1,00 | 100,0% |
| OpenMPI inicial | `pequeno` (10.000) | 1 | 0,000081 | 0,000080 | 0,000097 | 0,000007 | 9,1% | 0,91 | 91,4% |
| OpenMPI inicial | `pequeno` (10.000) | 2 | 0,000085 | 0,000084 | 0,000088 | 0,000002 | 2,0% | 0,87 | 43,5% |
| OpenMPI inicial | `pequeno` (10.000) | 4 | 0,000096 | 0,000093 | 0,000099 | 0,000002 | 2,4% | 0,77 | 19,3% |
| OpenMPI inicial | `pequeno` (10.000) | 8 | 0,000143 | 0,000140 | 0,000229 | 0,000038 | 26,7% | 0,52 | 6,5% |
| Sequencial | `medio` (1.000.000) | 1 | 0,007412 | 0,007339 | 0,007451 | 0,000042 | 0,6% | 1,00 | 100,0% |
| OpenMPI inicial | `medio` (1.000.000) | 1 | 0,007913 | 0,007827 | 0,008123 | 0,000111 | 1,4% | 0,94 | 93,7% |
| OpenMPI inicial | `medio` (1.000.000) | 2 | 0,006716 | 0,006586 | 0,006837 | 0,000090 | 1,3% | 1,10 | 55,2% |
| OpenMPI inicial | `medio` (1.000.000) | 4 | 0,006197 | 0,005995 | 0,006872 | 0,000355 | 5,7% | 1,20 | 29,9% |
| OpenMPI inicial | `medio` (1.000.000) | 8 | 0,007122 | 0,007021 | 0,007998 | 0,000425 | 6,0% | 1,04 | 13,0% |
| Sequencial | `grande` (10.000.000) | 1 | 0,074774 | 0,074133 | 0,090057 | 0,006911 | 9,2% | 1,00 | 100,0% |
| OpenMPI inicial | `grande` (10.000.000) | 1 | 0,079163 | 0,078741 | 0,081923 | 0,001288 | 1,6% | 0,94 | 94,5% |
| OpenMPI inicial | `grande` (10.000.000) | 2 | 0,071784 | 0,070585 | 0,095534 | 0,010648 | 14,8% | 1,04 | 52,1% |
| OpenMPI inicial | `grande` (10.000.000) | 4 | 0,062936 | 0,062551 | 0,097471 | 0,015051 | 23,9% | 1,19 | 29,7% |
| OpenMPI inicial | `grande` (10.000.000) | 8 | 0,080710 | 0,071542 | 0,112175 | 0,016265 | 20,2% | **0,93** | **11,6%** |

### 3.2 Sobrecusto de 1 processo OpenMPI vs. Sequencial

| Entrada (registros) | Mediana Seq $T_s$ (s) | Mediana MPI 1 proc $T_1$ (s) | $T_{\text{mpi1}} / T_{\text{seq}}$ | Sobrecusto |
| :--- | ---: | ---: | ---: | ---: |
| `pequeno` (10.000) | 0,000074 | 0,000081 | 1,095 | **+9,5%** |
| `medio` (1.000.000) | 0,007412 | 0,007913 | 1,068 | **+6,8%** |
| `grande` (10.000.000) | 0,074774 | 0,079163 | 1,059 | **+5,9%** |

### 3.3 Interpretação do Desafio 1
- **`pequeno` (`74 µs` sequencial):** dominado por latência fixa de sincronização e coletivas MPI (`S` cai de `0,91` até `0,52` em `p = 8`).
- **`medio` (`7,41 ms`) e `grande` (`74,77 ms`):** mesmo com **8 núcleos físicos dedicados e 32 MiB de cache L3**, a versão OpenMPI inicial atingiu teto modesto em `p = 4` (`S = 1,20` em `medio`, `S = 1,19` em `grande`) e **piorou em `p = 8`** (`S = 1,04` em `medio`; **`S = 0,93` em `grande`**, mais lenta que o sequencial!), acompanhada de alta variabilidade (`CV` de `14,8%` a `23,9%` em `grande`).
- Esse resultado elimina a hipótese de limitação de hardware/SMT e comprova que o gargalo é **arquitetural** (baixa intensidade aritmética de `~7,5 ns/registro` frente ao custo da distribuição centralizada dos `120 MB` do vetor `Entrega[10^7]`).

---

## 4. Desafio 2 — Diagnóstico por Fase (*Breakdown*) em `grande.csv`

Fonte: `brutos/diagnostico_fases.csv` (`18/18 OK`) e `tabelas/diagnostico_fases.csv`. Cópia diagnóstica isolada (`ocorrencias_mpi_diag.c`) medindo as 4 fases dentro da mesma janela cronometrada, com agregação `MPI_MAX` (e `MPI_MIN` para `T_processa`) fora do cronômetro.

| Processos ($p$) | `T_prep_alloc` (max) | `T_scatterv` (max) | `T_processa` (min) | `T_processa` (max) | `T_reduce` (max) | `T_total` (max) | Desbalanço `max/min` (diff) |
| :---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **2** | 0,000021 s (0,03%) | 0,026578 s (**39,93%**) | 0,039909 s (59,96%) | 0,040221 s (60,43%) | 0,000269 s (0,40%) | **0,066557 s** | `1,008×` (0,000312 s) |
| **4** | 0,000029 s (0,04%) | 0,044215 s (**62,16%**) | 0,019938 s (28,03%) | 0,024625 s (34,62%) | 0,033619 s (**47,27%**) | **0,071126 s** | `1,235×` (0,004687 s) |
| **8** | 0,000035 s (0,05%) | 0,057592 s (**79,53%**) | 0,010714 s (14,80%) | 0,014643 s (20,22%) | 0,054158 s (**74,79%**) | **0,072413 s** | `1,367×` (0,003929 s) |

*(Nota: a soma das porcentagens excede `100%` em `p = 4` e `p = 8` porque cada `MPI_MAX` ocorre em ranks distintos.)*

### Diagnóstico quantitativo dos gargalos
1. **A computação paralela escala muito bem:** o tempo de `processa` caiu quase linearmente de `~74,8 ms` (`seq`) → `39,9 ms` (`p=2`) → `19,9 ms` (`p=4`) → **`10,7 ms` (`p=8`)** — speedup computacional puro de **~`7,0×`** em 8 núcleos físicos.
2. **O gargalo dominante é o `MPI_Scatterv` único (`39,9% → 62,2% → 79,5%` de `T_total`):** o `rank 0` envia de uma só vez `60 MB` (`p=2`), `90 MB` (`p=4`) ou `105 MB` (`p=8`) para buffers `v_local` recém-alocados (gerando milhares de *first-touch page faults* nos ranks receptores e estourando a cache L3 de `32 MiB` com o *working set* somado de `~225 MB`).
3. **Efeito cascata no `MPI_Reduce` (`0,4% → 47,3% → 74,8%`):** embora a redução transfira apenas **`720 bytes`** (`90 × int64_t`), os ranks que recebem sua fatia primeiro no `Scatterv` terminam `processa` cedo e ficam bloqueados no `MPI_Reduce` esperando os últimos ranks (sobretudo o `rank 0`, que só inicia `processa` após concluir o envio completo dos `90–105 MB`).
4. **Preparação/alocação (`T_prep_alloc`) é desprezível (`≤ 0,05%`):** `malloc` apenas reserva páginas virtuais; o custo real de paginação física é pago durante o `MPI_Scatterv`.

---

## 5. Desafio 3 e Desafio 4 — Otimização em Blocos (`ocorrencias_mpi_rev.c`) e Comparação Controlada

### 5.1 Alteração isolada proposta (Desafio 3)
Preservando intacto `nivel_ouro/src/ocorrencias_mpi.c`, implementou-se `nivel_diamante/implementacao/ocorrencias_mpi_rev.c` (`bin/openmpi_rev`) com **uma única mudança arquitetural**:
- Substituição do `MPI_Scatterv` único de `15–60 MB/rank` por **distribuição em blocos (*chunked* `MPI_Scatterv`)** com `BLOCO_POR_RANK = 65536` registros (`768 KiB/rank`; `1,5 MiB` em `p=2`, `3 MiB` em `p=4` e `6 MiB` em `p=8`, cabendo integralmente na cache L3 de `32 MiB`).
- Buffer `v_local` pequeno (`768 KiB`) alocado **uma única vez** por rank e reutilizado aquecido em cache em todas as rodadas (eliminando a enxurrada de *page faults* de `15–60 MB`), mantendo `MPI_IN_PLACE` no `rank 0` (zero cópia extra).
- Acumulação incremental na mesma `M_local[6][5]` (`720 B` em L1) e **um único `MPI_Reduce`** ao final.
- **Inalterados:** `MPI_Datatype mpi_entrega`, `processa()`, código comum, flags de compilação e janela de cronometragem.

### 5.2 Comparação controlada intercalada em `grande.csv` (Desafio 4)

Fonte: `brutos/comparacao_mpi.csv` (`30/30 OK`) e `tabelas/comparacao_mpi.csv`. Execuções **intercaladas** (`INTERCALAR=1`) de `mpi` e `mpi_rev` na mesma sessão, acompanhadas da referência sequencial na mesma sessão (`Ts = 0,074339 s`).

| Entrada (registros) | Processos ($p$) | Versão | Mediana (s) | Mín (s) | Máx (s) | Desvio (s) | CV | Speedup $S(p)$ | Eficiência $E(p)$ | Variação vs. inicial |
| :--- | :---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `grande` (10.000.000) | 1 | Sequencial | 0,074339 | 0,074163 | 0,083342 | 0,004003 | 5,4% | 1,00 | 100,0% | — |
| `grande` (10.000.000) | 2 | OpenMPI inicial | 0,067027 | 0,065952 | 0,068830 | 0,001145 | 1,7% | 1,11 | 55,5% | — |
| `grande` (10.000.000) | 2 | **OpenMPI revisada** | **0,045193** | 0,044957 | 0,054744 | 0,004293 | 9,5% | **1,64** | **82,2%** | **-32,6%** (-32,57%) |
| `grande` (10.000.000) | 4 | OpenMPI inicial | 0,065146 | 0,059151 | 0,066816 | 0,003123 | 4,8% | 1,14 | 28,5% | — |
| `grande` (10.000.000) | 4 | **OpenMPI revisada** | **0,032398** | 0,028914 | 0,033524 | 0,002076 | 6,4% | **2,29** | **57,4%** | **-50,3%** (-50,27%) |

### 5.3 Interpretação dos ganhos (Desafio 4)
- **Redução de `-32,6%` em `p = 2` e `-50,3%` em `p = 4` (mais de 2× mais rápida que a inicial!):** a eficiência em 4 processos praticamente **dobrou** (`28,5% → 57,4%`), e em 2 processos alcançou `82,2%`.
- **Por que o ganho foi tão expressivo?** Além de substituir `15–60 MB` de *first-touch page faults* por um único buffer reutilizável de `768 KiB` residente em cache L2/L3, a distribuição em blocos quebra a sincronização monolítica: cada rodada envia apenas `768 KiB/rank`, permitindo que os ranks processem imediatamente dados já quentes na cache L3 (em vez de trafegar pela RAM principal) e reduzindo drasticamente o tempo de espera em cascata antes do `MPI_Reduce` final.
- **Ganho ainda maior em `p = 8` (observado no Desafio 5 na mesma sessão):** em `grande, p = 8`, o tempo mediano caiu de **`0,080710 s`** (`S = 0,93`, inicial) para **`0,026847 s`** (`S = 2,79`, revisada) — uma redução de **~`-66,7%` (`3,0×` mais rápida)**, revertendo completamente o *slowdown* original.

---

## 6. Desafio 5 — Comparação Integrada (`Sequencial` × `OpenMP revisada` × `OpenMPI revisada`)

Fonte: `brutos/comparacao_integrada.csv` (`162/162 OK`) e `tabelas/comparacao_integrada.csv`. Comparação justa na **mesma máquina, mesma sessão e flags equivalentes**, contrastando a versão vencedora do Nível Prata (`bin/openmp_rev`, `schedule(dynamic, 65536)`) com a versão vencedora do Nível Diamante (`bin/openmpi_rev`, `BLOCO_POR_RANK = 65536`).

### 6.1 Tabela Integrada Completa (Todas as Entradas e Recursos)

| Entrada (registros) | Recursos ($p$) | Versão | Mediana (s) | Mín (s) | Máx (s) | CV | Speedup $S(p)$ | Eficiência $E(p)$ | $T_{\text{mpi\_rev}} / T_{\text{omp\_rev}}$ |
| :--- | :---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `pequeno` (10.000) | 1 | Sequencial | 0,000074 | 0,000074 | 0,000101 | 15,9% | 1,00 | 100,0% | — |
| `pequeno` (10.000) | 1 | OpenMP revisada | 0,000079 | 0,000078 | 0,000087 | 4,6% | 0,94 | 93,7% | — |
| `pequeno` (10.000) | 1 | OpenMPI revisada | 0,000076 | 0,000076 | 0,000088 | 6,9% | 0,97 | 97,4% | 0,96× |
| `pequeno` (10.000) | 2 | OpenMP revisada | 0,000186 | 0,000165 | 0,000226 | 12,3% | 0,40 | 19,9% | — |
| `pequeno` (10.000) | 2 | OpenMPI revisada | 0,000084 | 0,000083 | 0,000100 | 8,8% | 0,88 | 44,0% | **0,45×** |
| `pequeno` (10.000) | 4 | OpenMP revisada | 0,000289 | 0,000283 | 0,000355 | 10,7% | 0,26 | 6,4% | — |
| `pequeno` (10.000) | 4 | OpenMPI revisada | 0,000110 | 0,000097 | 0,000151 | 19,6% | 0,67 | 16,8% | **0,38×** |
| `pequeno` (10.000) | 8 | OpenMP revisada | 0,000513 | 0,000492 | 0,000553 | 4,9% | 0,14 | 1,8% | — |
| `pequeno` (10.000) | 8 | OpenMPI revisada | 0,000155 | 0,000135 | 0,000176 | 10,9% | 0,48 | 6,0% | **0,30×** |
| `medio` (1.000.000) | 1 | Sequencial | 0,007454 | 0,007384 | 0,007622 | 1,2% | 1,00 | 100,0% | — |
| `medio` (1.000.000) | 1 | OpenMP revisada | 0,007618 | 0,007613 | 0,007680 | 0,4% | 0,98 | 97,8% | — |
| `medio` (1.000.000) | 1 | OpenMPI revisada | 0,007458 | 0,007373 | 0,007552 | 0,9% | 1,00 | 99,9% | 0,98× |
| `medio` (1.000.000) | 2 | OpenMP revisada | 0,004149 | 0,004094 | 0,004267 | 1,9% | **1,80** | **89,8%** | — |
| `medio` (1.000.000) | 2 | OpenMPI revisada | 0,004842 | 0,004797 | 0,005941 | 10,1% | 1,54 | 77,0% | 1,17× |
| `medio` (1.000.000) | 4 | OpenMP revisada | 0,002435 | 0,002327 | 0,002600 | 4,1% | **3,06** | **76,5%** | — |
| `medio` (1.000.000) | 4 | OpenMPI revisada | 0,004422 | 0,003978 | 0,005043 | 9,7% | 1,69 | 42,1% | 1,82× |
| `medio` (1.000.000) | 8 | OpenMP revisada | 0,001826 | 0,001590 | 0,002243 | 12,9% | **4,08** | **51,0%** | — |
| `medio` (1.000.000) | 8 | OpenMPI revisada | 0,005101 | 0,004824 | 0,005649 | 6,0% | 1,46 | 18,3% | 2,79× |
| `grande` (10.000.000) | 1 | Sequencial | 0,074964 | 0,073992 | 0,079177 | 2,8% | 1,00 | 100,0% | — |
| `grande` (10.000.000) | 1 | OpenMP revisada | 0,076045 | 0,075864 | 0,076837 | 0,5% | 0,99 | 98,6% | — |
| `grande` (10.000.000) | 1 | OpenMPI revisada | 0,074274 | 0,074223 | 0,080400 | 3,7% | 1,01 | 100,9% | 0,98× |
| `grande` (10.000.000) | 2 | OpenMP revisada | 0,039105 | 0,038413 | 0,044316 | 6,4% | **1,92** | **95,8%** | — |
| `grande` (10.000.000) | 2 | OpenMPI revisada | 0,044314 | 0,044139 | 0,045882 | 1,6% | 1,69 | 84,6% | 1,13× |
| `grande` (10.000.000) | 4 | OpenMP revisada | 0,019846 | 0,019687 | 0,022248 | 5,5% | **3,78** | **94,4%** | — |
| `grande` (10.000.000) | 4 | OpenMPI revisada | 0,030509 | 0,029125 | 0,035074 | 8,0% | 2,46 | 61,4% | 1,54× |
| `grande` (10.000.000) | 8 | **OpenMP revisada** | **0,011573** | 0,011325 | 0,011895 | 1,8% | **6,48** | **81,0%** | — |
| `grande` (10.000.000) | 8 | **OpenMPI revisada** | **0,026847** | 0,025773 | 0,028788 | 4,8% | **2,79** | **34,9%** | **2,32×** |

### 6.2 Análise Comparativa: Memória Compartilhada (OpenMP) vs. Memória Distribuída (OpenMPI)

1. **Vantagem estrutural do OpenMP em cargas médias e grandes em nó único:**
   - Em `grande` (`10.000.000` registros, `120 MB`), **OpenMP revisada** atingiu **`S = 6,48`** (`E = 81,0%`, `11,57 ms`) com 8 threads, sendo **`2,32×` mais rápida** que **OpenMPI revisada** (`S = 2,79`, `E = 34,9%`, `26,85 ms`).
   - Em `medio` (`1.000.000` registros), OpenMP atingiu **`S = 4,08`** (`1,83 ms`) em 8 threads contra **`S = 1,46`** (`5,10 ms`, `2,79×` mais lenta) do OpenMPI.
   - **Causa fundamental:** em memória compartilhada, todas as threads acessam diretamente o vetor `v[N]` já carregado na RAM sem copiar nenhum byte; o único custo de sincronização é a soma da matriz de `720 B` em `#pragma omp critical`. Em memória distribuída (MPI), mesmo com `chunked MPI_Scatterv` otimizado para a L3, o `rank 0` ainda precisa transferir explicitamente **`(p-1)/p` dos `120 MB`** (`60 MB` em `p=2`, `90 MB` em `p=4`, `105 MB` em `p=8`) entre espaços de endereçamento isolados. Como o cálculo por entrega leva apenas `~7,5 ns`, o custo de comunicação cresce com `p` e impõe um teto de escalabilidade mais baixo ao MPI.
2. **Inversão pontual em `pequeno` (`10.000` registros, `74 µs`):**
   - Nenhuma versão paralela supera a sequencial em `pequeno`, mas **OpenMPI revisada superou OpenMP revisada** em `p = 2, 4, 8` (`84 µs` vs. `186 µs`, `110 µs` vs. `289 µs` e `155 µs` vs. `513 µs`).
   - **Explicação técnica:** no OpenMP (`ocorrencias_par_rev.c`), há uma única região `#pragma omp parallel`, de modo que o custo de criar/acordar o pool de threads do `libgomp` (em especial sob WSL2) cai **dentro** do cronômetro (`omp_get_wtime()`), e `schedule(dynamic, 65536)` ainda atribui todos os `10.000` registros a uma única thread enquanto as demais apenas inicializam `M_local` e sincronizam. No OpenMPI, os processos já foram iniciados antes do `MPI_Barrier`, pagando dentro da janela apenas a latência de uma rodada pequena de `120 KiB` (~`80 µs` extra em `p = 8`).
3. **Evolução da versão OpenMPI e seleção de versões:**
   - **OpenMPI escolhida:** **OpenMPI revisada (`bin/openmpi_rev`, `BLOCO_POR_RANK = 65536`)** — superou a inicial com folga em todas as cargas grandes (`-32,6%` em `p=2`, `-50,3%` em `p=4` e `-66,7%` em `p=8`), mantendo 100% de exatidão.
   - **Recomendação arquitetural final do projeto:**
     - Para **execução em máquina única** (memória compartilhada) neste cenário de baixa intensidade aritmética, **`OpenMP revisada`** (`S = 6,48`, `E = 81,0%` em 8 núcleos) é objetivamente a melhor solução.
     - Para **execução distribuída em múltiplos nós** (onde o volume de entregas exceda a RAM de um único servidor ou já chegue particionado por nó/partição de armazenamento), **`OpenMPI revisada`** é a solução indicada — e o trabalho do Nível Diamante demonstrou que otimizar a granularidade da comunicação para caber na hierarquia de cache foi decisivo para transformar *slowdown* (`S = 0,93`) em ganho consistente (`S = 2,79`).

---

## 7. Inventário Completo dos Arquivos Auditados (`~/resultados_diamante_ryzen`)

| Arquivo | Origem / Data | Conteúdo |
| :--- | :--- | :--- |
| `ambiente.txt` | Ryzen 7 5700X (WSL2, `2026-12-12`) | Hardware, SO, GCC 15.2.0, OpenMPI 5.0.10, flags e comandos |
| `execucao.log` | Ryzen 7 5700X (`2026-12-12`) | Log completo das 300 execuções (0 falhas, 6 min 16 s) |
| `brutos/principal_mpi.csv` | Ryzen 7 5700X (`2026-12-12`) | Tabela 1 — Desafio 1 (90 execuções) |
| `brutos/diagnostico_fases.csv` | Ryzen 7 5700X (`2026-12-12`) | Breakdown por fase — Desafio 2 (18 execuções) |
| `brutos/comparacao_mpi.csv` | Ryzen 7 5700X (`2026-12-12`) | Comparação intercalada — Desafio 4 (30 execuções) |
| `brutos/comparacao_integrada.csv` | Ryzen 7 5700X (`2026-12-12`) | Comparação integrada — Desafio 5 (162 execuções) |
| `tabelas/sintese_mpi.{csv,md}` | Ryzen 7 5700X (`2026-12-12`) | Tabela 2 — Desafio 1 |
| `tabelas/mpi1_vs_seq.{csv,md}` | Ryzen 7 5700X (`2026-12-12`) | Sobrecusto 1 processo MPI × Sequencial |
| `tabelas/diagnostico_fases.{csv,md}` | Ryzen 7 5700X (`2026-12-12`) | Síntese do breakdown por fase — Desafio 2 |
| `tabelas/comparacao_mpi.{csv,md}` | Ryzen 7 5700X (`2026-12-12`) | Síntese controlada inicial × revisada — Desafio 4 |
| `tabelas/comparacao_integrada.{csv,md}` | Ryzen 7 5700X (`2026-12-12`) | Síntese integrada Seq × OpenMP rev. × OpenMPI rev. — Desafio 5 |
| `validacao/valida_mpi_rev*.txt` | *Herdado do T480 (`2026-12-12` anterior)* | Logs de revalidação pré-existentes no repo clonado (não regerados no Ryzen) |
| `relatorio_desafio1.md` | *Herdado do T480 (`2026-12-11`)* | Relatório anterior do T480 (não regerado no Ryzen) |
