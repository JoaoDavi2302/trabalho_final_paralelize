#!/usr/bin/env bash
# Registra o ambiente de execucao dos experimentos do Nivel Prata.
# Uso (na raiz do repositorio): ./nivel_prata/benchmark/coleta_ambiente.sh [arquivo]

cd "$(dirname "$0")/../.." || exit 1
export MPLCONFIGDIR="${MPLCONFIGDIR:-/tmp/mplconfig}"
SAIDA="${1:-nivel_prata/resultados/ambiente.txt}"
mkdir -p "$(dirname "$SAIDA")"

secao() { printf '\n## %s\n' "$1"; }

{
    echo "# Ambiente de execucao - Nivel Prata"
    echo "Data da coleta: $(date '+%Y-%m-%d %H:%M:%S %Z')"

    secao "Equipamento"
    for f in sys_vendor product_name product_version; do
        [ -r "/sys/class/dmi/id/$f" ] && printf '%s: %s\n' "$f" "$(cat /sys/class/dmi/id/$f)"
    done

    secao "Processador (lscpu)"
    LC_ALL=C lscpu | grep -E '^(Architecture|Model name|CPU\(s\)|Thread\(s\) per core|Core\(s\) per socket|Socket\(s\)|CPU max MHz|CPU min MHz|L1d cache|L1i cache|L2 cache|L3 cache|NUMA node\(s\))'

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
    [ -r /etc/os-release ] && grep -E '^(PRETTY_NAME|BUILD_ID)=' /etc/os-release

    secao "Compilador"
    gcc --version | head -n 1
    echo "libgomp: $(gcc -print-file-name=libgomp.so)"
    echo "_OPENMP: $(echo | gcc -fopenmp -dM -E - | awk '/_OPENMP/ {print $3}')"

    secao "Flags de compilacao (Makefile)"
    echo "CFLAGS   = $(make -s -p -n 2>/dev/null | awk -F' = ' '/^CFLAGS =/ {print $2; exit}')"
    echo "OMPFLAGS = $(make -s -p -n 2>/dev/null | awk -F' = ' '/^OMPFLAGS =/ {print $2; exit}')"

    secao "Variaveis OpenMP no ambiente"
    env | grep -E '^(OMP_|GOMP_)' || echo "(nenhuma definida; padrao do libgomp)"

    secao "Python (analise)"
    if [ -x nivel_prata/.venv/bin/python ]; then
        nivel_prata/.venv/bin/python --version
        nivel_prata/.venv/bin/python -c "import matplotlib; print('matplotlib', matplotlib.__version__)"
    fi

    secao "Carga do sistema no momento da coleta"
    uptime
} > "$SAIDA" 2>&1

echo "Ambiente registrado em $SAIDA"
