#!/usr/bin/env bash
# Registra o ambiente de execucao dos experimentos do Nivel Diamante (OpenMPI + OpenMP).
# Uso (na raiz do repositorio): ./nivel_diamante/benchmark/coleta_ambiente_mpi.sh [arquivo]

cd "$(dirname "$0")/../.." || exit 1
SAIDA="${1:-nivel_diamante/resultados/ambiente.txt}"
mkdir -p "$(dirname "$SAIDA")"

secao() { printf '\n## %s\n' "$1"; }

N_CORES=$(LC_ALL=C lscpu -p=SOCKET,CORE 2>/dev/null | grep -v '^#' | sort -u | wc -l)
if [ -z "$N_CORES" ] || [ "$N_CORES" -lt 1 ]; then
    N_CORES=$(nproc 2>/dev/null || echo 1)
fi
N_CPUS=$(nproc 2>/dev/null || echo "$N_CORES")

{
    echo "# Ambiente de execucao - Nivel Diamante (OpenMPI + OpenMP)"
    echo "Data da coleta: $(date '+%Y-%m-%d %H:%M:%S %Z')"

    secao "Equipamento"
    for f in sys_vendor product_name product_version; do
        [ -r "/sys/class/dmi/id/$f" ] && printf '%s: %s\n' "$f" "$(cat /sys/class/dmi/id/$f)"
    done

    secao "Processador (lscpu)"
    LC_ALL=C lscpu | grep -E '^(Architecture|Model name|CPU\(s\)|Thread\(s\) per core|Core\(s\) per socket|Socket\(s\)|CPU max MHz|CPU min MHz|L1d|L1i|L2|L3|NUMA node\(s\))'

    secao "Nota de topologia e suporte a 8 processos"
    echo "Nucleos fisicos detectados: $N_CORES"
    echo "Threads logicas (CPUs) detectadas: $N_CPUS"
    if [ "$N_CORES" -ge 8 ]; then
        echo "Observacao: a CPU possui $N_CORES nucleos fisicos ($N_CPUS threads logicas)."
        echo "Todas as configuracoes p in {1, 2, 4, 8} executam exclusivamente em nucleos fisicos (mpirun -np <p>, sem SMT/oversubscribe)."
    elif [ "$N_CPUS" -ge 8 ]; then
        echo "Observacao: a CPU possui $N_CORES nucleos fisicos e $N_CPUS threads logicas (SMT/Hyper-Threading)."
        echo "Para p <= $N_CORES, usa-se mpirun -np <p> (mapeamento padrao por nucleo fisico)."
        echo "Para p > $N_CORES (ex.: p = 8), usa-se mpirun --use-hwthread-cpus -np <p> (threads logicas via SMT)."
    else
        echo "Observacao: a CPU possui $N_CORES nucleos fisicos e $N_CPUS threads logicas (abaixo de 8)."
    fi

    secao "Governor de frequencia / boost"
    if [ -r /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor ]; then
        echo "scaling_governor (cpu0): $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor)"
        echo "scaling_driver (cpu0): $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_driver 2>/dev/null)"
        [ -r /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference ] &&
            echo "energy_performance_preference (cpu0): $(cat /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference)"
    fi
    [ -r /sys/devices/system/cpu/cpufreq/boost ] && echo "boost: $(cat /sys/devices/system/cpu/cpufreq/boost)"

    secao "Memoria"
    LC_ALL=C free -h
    grep MemTotal /proc/meminfo

    secao "Sistema operacional"
    uname -srmo
    [ -r /etc/os-release ] && grep -E '^(PRETTY_NAME|ID|BUILD_ID)=' /etc/os-release

    secao "Compilador, OpenMP e OpenMPI"
    gcc --version | head -n 1
    echo "libgomp: $(gcc -print-file-name=libgomp.so)"
    echo "_OPENMP: $(echo | gcc -fopenmp -dM -E - | awk '/_OPENMP/ {print $3}')"
    mpicc --version | head -n 1
    echo "mpicc --showme: $(mpicc --showme)"
    mpirun --version | head -n 1
    if command -v ompi_info >/dev/null 2>&1; then
        ompi_info --version | head -n 2
    fi

    secao "Flags de compilacao (Makefile)"
    echo "CC       = $(make -s -p -n 2>/dev/null | awk -F' = ' '/^CC =/ {print $2; exit}')"
    echo "MPICC    = $(make -s -p -n 2>/dev/null | awk -F' = ' '/^MPICC =/ {print $2; exit}')"
    echo "CFLAGS   = $(make -s -p -n 2>/dev/null | awk -F' = ' '/^CFLAGS =/ {print $2; exit}')"
    echo "OMPFLAGS = $(make -s -p -n 2>/dev/null | awk -F' = ' '/^OMPFLAGS =/ {print $2; exit}')"

    secao "Comandos exatos de compilacao e execucao"
    echo "Compilacao sequencial:   gcc -O2 -Wall -Wextra -Iinclude -o bin/sequencial src/sequencial/ocorrencias_seq.c src/comum/entrada.c src/comum/ocorrencias.c"
    echo "Compilacao OpenMP rev.:  gcc -O2 -Wall -Wextra -Iinclude -fopenmp -o bin/openmp_rev nivel_prata/implementacao/ocorrencias_par_rev.c src/comum/entrada.c src/comum/ocorrencias.c"
    echo "Compilacao OpenMPI ini.: mpicc -O2 -Wall -Wextra -Iinclude -o bin/openmpi nivel_ouro/src/ocorrencias_mpi.c src/comum/entrada.c src/comum/ocorrencias.c"
    echo "Compilacao OpenMPI rev.: mpicc -O2 -Wall -Wextra -Iinclude -o bin/openmpi_rev nivel_diamante/implementacao/ocorrencias_mpi_rev.c src/comum/entrada.c src/comum/ocorrencias.c"
    echo "Compilacao diagnostico:  mpicc -O2 -Wall -Wextra -Iinclude -o nivel_diamante/diagnostico/openmpi_diag nivel_diamante/diagnostico/ocorrencias_mpi_diag.c src/comum/entrada.c src/comum/ocorrencias.c"
    echo "Execucao sequencial:     ./bin/sequencial dados/<entrada>.csv <saida.csv>"
    echo "Execucao OpenMP rev.:    ./bin/openmp_rev dados/<entrada>.csv <saida.csv> <threads>"
    if [ "$N_CORES" -ge 8 ]; then
        echo "Execucao OpenMPI:        mpirun -np <p> ./bin/<openmpi|openmpi_rev> dados/<entrada>.csv <saida.csv>"
    else
        echo "Execucao OpenMPI p<=$N_CORES:  mpirun -np <p> ./bin/<openmpi|openmpi_rev> dados/<entrada>.csv <saida.csv>"
        echo "Execucao OpenMPI p>$N_CORES:   mpirun --use-hwthread-cpus -np <p> ./bin/<openmpi|openmpi_rev> dados/<entrada>.csv <saida.csv>"
    fi

    secao "Variaveis OpenMP / OpenMPI / PMIx / PRTE no ambiente"
    env | grep -E '^(OMP_|GOMP_|OMPI_|PMIX_|PRTE_|MPI_)' || echo "(nenhuma definida; padrao dos runtimes)"

    secao "Python (analise)"
    python3 --version 2>&1

    secao "Carga do sistema no momento da coleta"
    uptime
} > "$SAIDA" 2>&1

echo "Ambiente registrado em $SAIDA"
