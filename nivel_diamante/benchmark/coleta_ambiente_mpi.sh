#!/usr/bin/env bash
# Registra o ambiente de execucao dos experimentos do Nivel Diamante (OpenMPI).
# Uso (na raiz do repositorio): ./nivel_diamante/benchmark/coleta_ambiente_mpi.sh [arquivo]

cd "$(dirname "$0")/../.." || exit 1
SAIDA="${1:-nivel_diamante/resultados/ambiente.txt}"
mkdir -p "$(dirname "$SAIDA")"

secao() { printf '\n## %s\n' "$1"; }

{
    echo "# Ambiente de execucao - Nivel Diamante (OpenMPI)"
    echo "Data da coleta: $(date '+%Y-%m-%d %H:%M:%S %Z')"

    secao "Equipamento"
    for f in sys_vendor product_name product_version; do
        [ -r "/sys/class/dmi/id/$f" ] && printf '%s: %s\n' "$f" "$(cat /sys/class/dmi/id/$f)"
    done

    secao "Processador (lscpu)"
    LC_ALL=C lscpu | grep -E '^(Architecture|Model name|CPU\(s\)|Thread\(s\) per core|Core\(s\) per socket|Socket\(s\)|CPU max MHz|CPU min MHz|L1d|L1i|L2|L3|NUMA node\(s\))'

    secao "Nota de topologia e suporte a 8 processos (SMT)"
    N_CORES=$(LC_ALL=C lscpu -p=CORE | grep -v '^#' | sort -u | wc -l)
    N_CPUS=$(nproc)
    echo "Nucleos fisicos detectados: $N_CORES"
    echo "Threads logicas (CPUs) detectadas: $N_CPUS"
    if [ "$N_CORES" -lt 8 ] && [ "$N_CPUS" -ge 8 ]; then
        echo "Observacao: a CPU possui $N_CORES nucleos fisicos e $N_CPUS threads logicas (SMT/Hyper-Threading)."
        echo "Por padrao, o OpenMPI 5 (PRRTE) limita slots aos $N_CORES nucleos fisicos."
        echo "Para p in {1, 2, 4}, usa-se mpirun -np <p> (mapeamento padrao por nucleo fisico)."
        echo "Para p = 8, usa-se mpirun --use-hwthread-cpus -np 8, utilizando as 8 threads logicas (SMT) sobre $N_CORES nucleos fisicos."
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

    secao "Compilador e OpenMPI"
    gcc --version | head -n 1
    mpicc --version | head -n 1
    echo "mpicc --showme: $(mpicc --showme)"
    mpirun --version | head -n 1
    if command -v ompi_info >/dev/null 2>&1; then
        ompi_info --version | head -n 2
    fi

    secao "Flags de compilacao (Makefile)"
    echo "CC     = $(make -s -p -n 2>/dev/null | awk -F' = ' '/^CC =/ {print $2; exit}')"
    echo "MPICC  = $(make -s -p -n 2>/dev/null | awk -F' = ' '/^MPICC =/ {print $2; exit}')"
    echo "CFLAGS = $(make -s -p -n 2>/dev/null | awk -F' = ' '/^CFLAGS =/ {print $2; exit}')"

    secao "Comandos exatos de compilacao e execucao (Desafio 1)"
    echo "Compilacao sequencial: gcc -O2 -Wall -Wextra -Iinclude -o bin/sequencial src/sequencial/ocorrencias_seq.c src/comum/entrada.c src/comum/ocorrencias.c"
    echo "Compilacao OpenMPI:    mpicc -O2 -Wall -Wextra -Iinclude -o bin/openmpi nivel_ouro/src/ocorrencias_mpi.c src/comum/entrada.c src/comum/ocorrencias.c"
    echo "Execucao sequencial:   ./bin/sequencial dados/<entrada>.csv <saida.csv>"
    echo "Execucao OpenMPI p<=4: mpirun -np <p> ./bin/openmpi dados/<entrada>.csv <saida.csv>"
    echo "Execucao OpenMPI p=8:  mpirun --use-hwthread-cpus -np 8 ./bin/openmpi dados/<entrada>.csv <saida.csv>"

    secao "Variaveis OpenMPI / PMIx / PRTE no ambiente"
    env | grep -E '^(OMPI_|PMIX_|PRTE_|MPI_)' || echo "(nenhuma definida; padrao do OpenMPI)"

    secao "Python (analise)"
    python3 --version 2>&1

    secao "Carga do sistema no momento da coleta"
    uptime
} > "$SAIDA" 2>&1

echo "Ambiente registrado em $SAIDA"
