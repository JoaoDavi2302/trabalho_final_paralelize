#!/usr/bin/env bash
# Executor de benchmark do Nivel Diamante (OpenMPI).
#
# Para cada configuracao (versao x entrada x processos) faz AQUEC execucoes de
# aquecimento (registradas como 'aquecimento', descartadas da analise) e REPS
# repeticoes medidas. Cada execucao e validada contra a saida de referencia da
# versao sequencial (igualdade exata byte a byte com cmp) e pela invariante
# soma(contagem) == N.
#
# O tempo registrado e o impresso pelo proprio programa em stderr:
# - Sequencial: clock_gettime(CLOCK_MONOTONIC) apos leitura e antes da gravacao.
# - OpenMPI: MPI_Barrier + MPI_Wtime() apos leitura e antes da gravacao,
#   reportando o maior tempo local entre os processos via MPI_Reduce(..., MPI_MAX).
#
# Uso (na raiz do repositorio):
#   VERSOES="seq mpi" ENTRADAS="pequeno medio grande" PROCS="1 2 4 8" \
#   AQUEC=1 REPS=5 SAIDA=nivel_diamante/resultados/brutos/principal_mpi.csv \
#   ./nivel_diamante/benchmark/benchmark_mpi.sh
#
# Variaveis:
#   VERSOES     lista de versoes. Rotulos conhecidos: seq, mpi.
#               Tambem aceita "rotulo=caminho/do/binario" (versao MPI).
#               A versao "seq" e executada uma vez por entrada (1 processo).
#   ENTRADAS    nomes das entradas em dados/<nome>.csv
#   PROCS       quantidades de processos para as versoes OpenMPI (padrao: "1 2 4 8")
#   REPS        repeticoes medidas por configuracao (padrao 5)
#   AQUEC       execucoes de aquecimento por configuracao (padrao 1)
#   INTERCALAR  1 = alterna as versoes a cada repeticao; 0 = em sequencia (padrao)
#   SAIDA       CSV bruto de saida (Tabela 1)

export LC_ALL=C
cd "$(dirname "$0")/../.." || exit 1

VERSOES="${VERSOES:-seq mpi}"
ENTRADAS="${ENTRADAS:-pequeno medio grande}"
PROCS="${PROCS:-1 2 4 8}"
REPS="${REPS:-5}"
AQUEC="${AQUEC:-1}"
INTERCALAR="${INTERCALAR:-0}"
SAIDA="${SAIDA:-nivel_diamante/resultados/brutos/principal_mpi.csv}"
DIR_TMP="nivel_diamante/saidas_tmp"
FALHAS=0
EXECUCOES=0

# Detecta nucleos fisicos para decidir quando habilitar --use-hwthread-cpus (SMT)
N_CORES=$(lscpu -p=SOCKET,CORE 2>/dev/null | grep -v '^#' | sort -u | wc -l)
[ -z "$N_CORES" ] || [ "$N_CORES" -lt 1 ] && N_CORES=$(nproc 2>/dev/null || echo 4)

mkdir -p "$DIR_TMP" "$(dirname "$SAIDA")"

# Resolve o binario de uma versao
binario() {
    case "$1" in
        seq) echo "bin/sequencial" ;;
        omp) echo "bin/openmp" ;;
        omp_rev) echo "bin/openmp_rev" ;;
        mpi) echo "bin/openmpi" ;;
        mpi_rev) echo "bin/openmpi_rev" ;;
        *=*) echo "${1#*=}" ;;
        *) echo "" ;;
    esac
}

# Rotulo de uma versao (parte antes do '=')
rotulo() { echo "${1%%=*}"; }

# Extrai o tempo de processamento do stderr do programa
extrai_tempo() {
    sed -n 's/.*tempo de processamento:[[:space:]]*\([0-9.]*\).*/\1/p' "$1" | head -n 1
}

# Soma a coluna contagem de um CSV de saida
soma_contagem() {
    awk -F, 'NR > 1 { s += $3 } END { printf "%.0f\n", s + 0 }' "$1"
}

# Executa uma vez e grava uma linha no CSV.
# Argumentos: versao entrada processos repeticao
executa() {
    local versao="$1" entrada="$2" p="$3" rep="$4"
    local bin rot arq saida err tempo valid
    bin=$(binario "$versao")
    [[ "$bin" != /* ]] && bin="./$bin"
    rot=$(rotulo "$versao")
    # a versao sequencial e sempre registrada com 1 processo/recurso
    [ "$rot" = "seq" ] && p=1
    arq="dados/${entrada}.csv"
    saida="$DIR_TMP/out_${rot}_${entrada}_p${p}.csv"
    err="$DIR_TMP/err.tmp"

    rm -f "$saida"
    if [ "$rot" = "seq" ]; then
        "$bin" "$arq" "$saida" 2>"$err"
    elif [ "$rot" = "omp" ] || [ "$rot" = "omp_rev" ]; then
        "$bin" "$arq" "$saida" "$p" 2>"$err"
    else
        if [ "$p" -gt "$N_CORES" ]; then
            mpirun --use-hwthread-cpus -np "$p" "$bin" "$arq" "$saida" 2>"$err"
        else
            mpirun -np "$p" "$bin" "$arq" "$saida" 2>"$err"
        fi
    fi
    local status=$?
    tempo=$(extrai_tempo "$err")

    valid="OK"
    if [ "$status" -ne 0 ] || [ -z "$tempo" ] || [ ! -f "$saida" ] ||
       ! cmp -s "$saida" "$DIR_TMP/ref_${entrada}.csv" ||
       [ "$(soma_contagem "$saida")" -ne "${N_REG[$entrada]}" ]; then
        valid="FALHOU"
        FALHAS=$((FALHAS + 1))
        echo "  [AVISO] falha em $rot $entrada p=$p rep=$rep (status=$status, tempo=${tempo:-NA})" >&2
        [ -s "$err" ] && sed 's/^/    stderr: /' "$err" >&2
    fi
    EXECUCOES=$((EXECUCOES + 1))

    printf '%s,%s,%s,%s,%s,%s,%s\n' "$rot" "$entrada" "${N_REG[$entrada]}" \
        "$p" "$rep" "${tempo:-NA}" "$valid" >> "$SAIDA"
    printf '  %-10s %-8s p=%-2s rep=%-11s %10s s  %s\n' "$rot" "$entrada" "$p" \
        "$rep" "${tempo:-NA}" "$valid" >&2
}

# Processos aplicaveis a uma versao (seq sempre 1)
procs_de() {
    if [ "$(rotulo "$1")" = "seq" ]; then echo 1; else echo "$PROCS"; fi
}

# --- Preparacao -------------------------------------------------------------

if ! command -v mpirun >/dev/null 2>&1; then
    echo "Erro: mpirun nao encontrado no PATH." >&2
    exit 1
fi

for v in $VERSOES; do
    b=$(binario "$v")
    if [ -z "$b" ] || [ ! -x "$b" ]; then
        echo "Erro: binario da versao '$v' nao encontrado ($b). Rode make sequencial openmpi." >&2
        exit 1
    fi
done

# Confere a referencia sequencial com o caso de resposta conhecida
if ! ./bin/sequencial dados/caso_conhecido.csv "$DIR_TMP/ref_conhecido.csv" 2>/dev/null ||
   ! cmp -s "$DIR_TMP/ref_conhecido.csv" dados/esperado_conhecido.csv; then
    echo "Erro: sequencial diverge de dados/esperado_conhecido.csv" >&2
    exit 1
fi

# Gera a saida de referencia (sequencial) de cada entrada
declare -A N_REG
for e in $ENTRADAS; do
    if [ ! -f "dados/${e}.csv" ]; then
        echo "Erro: dados/${e}.csv nao existe. Rode make dados." >&2
        exit 1
    fi
    N_REG[$e]=$(( $(wc -l < "dados/${e}.csv") - 1 ))
    ./bin/sequencial "dados/${e}.csv" "$DIR_TMP/ref_${e}.csv" 2>/dev/null
    if [ "$(soma_contagem "$DIR_TMP/ref_${e}.csv")" -ne "${N_REG[$e]}" ]; then
        echo "Erro: referencia de $e viola soma(contagem) == N" >&2
        exit 1
    fi
done

echo "versao,entrada,registros,processos,repeticao,tempo_s,validacao" > "$SAIDA"
echo "Benchmark MPI: versoes=[$VERSOES] entradas=[$ENTRADAS] procs=[$PROCS] aquec=$AQUEC reps=$REPS intercalar=$INTERCALAR (cores_fisicos=$N_CORES; p>$N_CORES usa --use-hwthread-cpus)" >&2

# --- Execucao ---------------------------------------------------------------

for e in $ENTRADAS; do
    if [ "$INTERCALAR" -eq 1 ]; then
        for p in $PROCS; do
            for ((a = 1; a <= AQUEC; a++)); do
                for v in $VERSOES; do executa "$v" "$e" "$p" "aquecimento"; done
            done
            for ((r = 1; r <= REPS; r++)); do
                for v in $VERSOES; do executa "$v" "$e" "$p" "$r"; done
            done
        done
    else
        for v in $VERSOES; do
            for p in $(procs_de "$v"); do
                for ((a = 1; a <= AQUEC; a++)); do executa "$v" "$e" "$p" "aquecimento"; done
                for ((r = 1; r <= REPS; r++)); do executa "$v" "$e" "$p" "$r"; done
            done
        done
    fi
done

rm -f "$DIR_TMP/err.tmp"
echo "Concluido: $EXECUCOES execucoes, $FALHAS falhas de validacao. Bruto em $SAIDA" >&2
[ "$FALHAS" -eq 0 ]
