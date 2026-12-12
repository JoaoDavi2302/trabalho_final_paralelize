#!/usr/bin/env bash
# Revalidacao automatizada da versao OpenMPI revisada (Nivel Diamante - Desafio 4)
# contra a versao sequencial e contra dados/esperado_conhecido.csv.
#
# Uso (na raiz do repositorio):
#   ./nivel_diamante/benchmark/valida_mpi_rev.sh [--sem-grande]
#   BLOCO_POR_RANK=3 ./nivel_diamante/benchmark/valida_mpi_rev.sh --sem-grande

export LC_ALL=C
cd "$(dirname "$0")/../.." || exit 1

PROCS="${PROCS:-1 2 4}"
REPETICOES="${REPETICOES:-3}"
BLOCO_CUSTOM="${BLOCO_POR_RANK:-}"
DIR_DADOS="dados"
DIR_TMP="nivel_diamante/saidas_tmp/validacao_rev"
BIN_GERA="bin/gera_csv"
BIN_SEQ="bin/sequencial"
BIN_MPI_REV="bin/openmpi_rev"
BIN_TEMP=""
INCLUIR_GRANDE=1
TOTAL=0
FALHAS=0

N_CORES=$(lscpu -p=CORE 2>/dev/null | grep -v '^#' | sort -u | wc -l)
[ -z "$N_CORES" ] || [ "$N_CORES" -lt 1 ] && N_CORES=4

for arg in "$@"; do
    case "$arg" in
        --sem-grande)
            INCLUIR_GRANDE=0
            ;;
        *)
            echo "Uso: $0 [--sem-grande]" >&2
            exit 1
            ;;
    esac
done

cleanup() {
    [ -n "$BIN_TEMP" ] && rm -f "$BIN_TEMP"
    rm -rf "$DIR_TMP"
}
trap cleanup EXIT

if ! command -v mpicc >/dev/null 2>&1 || ! command -v mpirun >/dev/null 2>&1; then
    echo "Erro: mpicc e/ou mpirun nao encontrados no PATH." >&2
    exit 1
fi

if ! make -s gera_csv sequencial openmpi_rev; then
    echo "Erro: falha na compilacao via make." >&2
    exit 1
fi

if [ -n "$BLOCO_CUSTOM" ]; then
    BIN_TEMP="/tmp/openmpi_rev_b${BLOCO_CUSTOM}"
    if ! mpicc -O2 -Wall -Wextra -Iinclude -DBLOCO_POR_RANK="$BLOCO_CUSTOM" \
        -o "$BIN_TEMP" nivel_diamante/implementacao/ocorrencias_mpi_rev.c \
        src/comum/entrada.c src/comum/ocorrencias.c; then
        echo "Erro: falha ao compilar com BLOCO_POR_RANK=$BLOCO_CUSTOM." >&2
        exit 1
    fi
    BIN_MPI_REV="$BIN_TEMP"
    echo "Revalidacao complementar: BLOCO_POR_RANK=$BLOCO_CUSTOM | procs=[$PROCS] | reps=$REPETICOES"
else
    echo "Revalidacao padrao: BLOCO_POR_RANK=65536 | procs=[$PROCS] | reps=$REPETICOES"
fi

mkdir -p "$DIR_DADOS" "$DIR_TMP"

gera_se_faltar() {
    local arquivo="$1" n="$2"
    if [ ! -f "$arquivo" ]; then
        "./$BIN_GERA" "$n" 42 "$arquivo" || exit 1
    fi
}

gera_se_faltar "$DIR_DADOS/pequeno.csv" 10000
gera_se_faltar "$DIR_DADOS/nao_divisivel.csv" 10007
gera_se_faltar "$DIR_DADOS/medio.csv" 1000000
[ "$INCLUIR_GRANDE" -eq 1 ] && gera_se_faltar "$DIR_DADOS/grande.csv" 10000000

soma_contagem() {
    awk -F, 'NR > 1 { s += $3 } END { printf "%.0f\n", s + 0 }' "$1"
}

extrai_tempo() {
    sed -n 's/.*tempo de processamento:[[:space:]]*\([0-9.]*\).*/\1/p' "$1" | head -n 1
}

valida_entrada() {
    local entrada="$1" esperado="$2"
    local arquivo="${entrada##*/}"
    local nome="${arquivo%.csv}"
    local saida_seq="$DIR_TMP/seq_${nome}.csv"
    local log_err="$DIR_TMP/stderr.tmp"
    local registros=$(( $(wc -l < "$entrada") - 1 ))

    TOTAL=$((TOTAL + 1))
    local ok_seq=1
    if ! "./$BIN_SEQ" "$entrada" "$saida_seq" 2>"$log_err"; then
        ok_seq=0
    fi
    local tempo_seq
    tempo_seq=$(extrai_tempo "$log_err")

    if [ "$ok_seq" -eq 1 ]; then
        if [ "$(soma_contagem "$saida_seq")" -ne "$registros" ]; then
            ok_seq=0
        fi
        if [ -n "$esperado" ] && [ -f "$esperado" ] && ! cmp -s "$saida_seq" "$esperado"; then
            ok_seq=0
        fi
    fi

    if [ "$ok_seq" -eq 1 ]; then
        printf "%-20s %-8s %-10s %s s\n" "$arquivo" "seq" "OK" "${tempo_seq:-NA}"
    else
        FALHAS=$((FALHAS + 1))
        printf "%-20s %-8s %-10s %s s\n" "$arquivo" "seq" "FALHOU" "${tempo_seq:-NA}"
    fi

    local p r bin_exec
    bin_exec="$BIN_MPI_REV"
    [[ "$bin_exec" != /* ]] && bin_exec="./$bin_exec"

    for p in $PROCS; do
        TOTAL=$((TOTAL + 1))
        local ok_mpi=1 soma_t="0" n_t=0
        for ((r = 1; r <= REPETICOES; r++)); do
            local saida_mpi="$DIR_TMP/mpi_rev_${nome}_p${p}_r${r}.csv"
            rm -f "$saida_mpi"
            if [ "$p" -gt "$N_CORES" ]; then
                mpirun --use-hwthread-cpus -np "$p" "$bin_exec" "$entrada" "$saida_mpi" 2>"$log_err"
            else
                mpirun -np "$p" "$bin_exec" "$entrada" "$saida_mpi" 2>"$log_err"
            fi
            if [ $? -ne 0 ] || [ ! -f "$saida_mpi" ]; then
                ok_mpi=0
                cat "$log_err" >&2
                continue
            fi

            local tr
            tr=$(extrai_tempo "$log_err")
            if [ -n "$tr" ]; then
                soma_t=$(awk -v a="$soma_t" -v b="$tr" 'BEGIN { printf "%.9f", a + b }')
                n_t=$((n_t + 1))
            fi

            if ! cmp -s "$saida_seq" "$saida_mpi"; then
                ok_mpi=0
                echo "Erro: openmpi_rev difere da sequencial ($arquivo, p=$p, rep=$r)." >&2
            fi
            if [ -n "$esperado" ] && [ -f "$esperado" ] && ! cmp -s "$esperado" "$saida_mpi"; then
                ok_mpi=0
                echo "Erro: openmpi_rev difere de $esperado ($arquivo, p=$p, rep=$r)." >&2
            fi
            if [ "$(soma_contagem "$saida_mpi")" -ne "$registros" ]; then
                ok_mpi=0
                echo "Erro: soma(contagem) != $registros ($arquivo, p=$p, rep=$r)." >&2
            fi
        done

        local tfmt="-"
        [ "$n_t" -gt 0 ] && tfmt=$(awk -v s="$soma_t" -v n="$n_t" 'BEGIN { printf "%.6f s", s / n }')

        if [ "$ok_mpi" -eq 1 ]; then
            printf "%-20s %-8s %-10s %s\n" "$arquivo" "$p" "OK" "$tfmt"
        else
            FALHAS=$((FALHAS + 1))
            printf "%-20s %-8s %-10s %s\n" "$arquivo" "$p" "FALHOU" "$tfmt"
        fi
    done
}

printf "%-20s %-8s %-10s %s\n" "entrada" "procs" "resultado" "tempo (media ${REPETICOES}x)"
valida_entrada "$DIR_DADOS/caso_conhecido.csv" "$DIR_DADOS/esperado_conhecido.csv"
valida_entrada "$DIR_DADOS/pequeno.csv" ""
valida_entrada "$DIR_DADOS/nao_divisivel.csv" ""
valida_entrada "$DIR_DADOS/medio.csv" ""
[ "$INCLUIR_GRANDE" -eq 1 ] && valida_entrada "$DIR_DADOS/grande.csv" ""

echo ""
echo "Resumo: $TOTAL configuracoes testadas, $FALHAS falhas"
[ "$FALHAS" -eq 0 ]
