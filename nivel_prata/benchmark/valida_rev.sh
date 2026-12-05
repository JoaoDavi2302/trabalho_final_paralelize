#!/usr/bin/env bash
# Revalidacao da versao OpenMP revisada (Nivel Prata) contra a sequencial
# e contra dados/esperado_conhecido.csv.
# Uso (na raiz do repositorio): ./nivel_prata/benchmark/valida_rev.sh [--grande]

export LC_ALL=C
cd "$(dirname "$0")/../.." || exit 1

THREADS="${THREADS:-1 2 4 8}"
REPETICOES="${REPETICOES:-3}"
INCLUIR_GRANDE=0
[ "${1:-}" = "--grande" ] && INCLUIR_GRANDE=1

make -s all || { echo "Erro: falha na compilacao." >&2; exit 1; }

TMP="nivel_prata/saidas_tmp/valida_rev"
mkdir -p "$TMP"

soma_contagem() {
    awk -F, 'NR > 1 { s += $3 } END { printf "%.0f\n", s + 0 }' "$1"
}

TOTAL=0
FALHAS=0

valida_entrada() {
    local arquivo="$1" esperado="$2"
    local entrada="dados/$arquivo"
    local nome="${arquivo%.csv}"
    local reg=$(( $(wc -l < "$entrada") - 1 ))
    local ref="$TMP/seq_${nome}.csv"

    ./bin/sequencial "$entrada" "$ref" 2>/dev/null
    if [ -n "$esperado" ] && ! cmp -s "$ref" "$esperado"; then
        echo "ERRO: sequencial diverge de $esperado" >&2
        FALHAS=$((FALHAS + 1))
    fi

    for t in $THREADS; do
        TOTAL=$((TOTAL + 1))
        local ok=1
        for ((r = 1; r <= REPETICOES; r++)); do
            local out="$TMP/rev_${nome}_t${t}_r${r}.csv"
            if ! ./bin/openmp_rev "$entrada" "$out" "$t" 2>/dev/null ||
               ! cmp -s "$ref" "$out" ||
               [ "$(soma_contagem "$out")" -ne "$reg" ]; then
                ok=0
            fi
        done
        if [ "$ok" -eq 1 ]; then
            printf "%-20s %-8s OK\n" "$arquivo" "$t"
        else
            FALHAS=$((FALHAS + 1))
            printf "%-20s %-8s FALHOU\n" "$arquivo" "$t"
        fi
    done
}

[ -f dados/nao_divisivel.csv ] || ./bin/gera_csv 10007 42 dados/nao_divisivel.csv

printf "%-20s %-8s %s\n" "entrada" "threads" "resultado"
valida_entrada "caso_conhecido.csv" "dados/esperado_conhecido.csv"
valida_entrada "pequeno.csv" ""
valida_entrada "nao_divisivel.csv" ""
valida_entrada "medio.csv" ""
[ "$INCLUIR_GRANDE" -eq 1 ] && valida_entrada "grande.csv" ""

rm -rf "$TMP"
echo ""
echo "Resumo (openmp_rev): $TOTAL configuracoes, $FALHAS falhas"
[ "$FALHAS" -eq 0 ]
