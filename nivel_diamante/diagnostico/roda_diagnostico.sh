#!/usr/bin/env bash
# Executa medicao diagnostica por fase (breakdown) em dados/grande.csv
# para PROCS (padrao: "2 4 8"), 1 aquecimento + 5 repeticoes medidas,
# validando igualdade exata (cmp -s) e invariante soma(contagem) == N.
set -u
export LC_ALL=C
cd "$(dirname "$0")/../.." || exit 1

PROCS="${PROCS:-2 4 8}"
BIN="nivel_diamante/diagnostico/openmpi_diag"
ENTRADA="dados/grande.csv"
SAIDA_CSV="${SAIDA:-nivel_diamante/resultados/brutos/diagnostico_fases.csv}"
DIR_TMP="nivel_diamante/saidas_tmp"
REF="$DIR_TMP/ref_grande.csv"
ERR="$DIR_TMP/diag_err.tmp"
OUT="$DIR_TMP/diag_out.csv"

N_CORES=$(lscpu -p=SOCKET,CORE 2>/dev/null | grep -v '^#' | sort -u | wc -l)
[ -z "$N_CORES" ] || [ "$N_CORES" -lt 1 ] && N_CORES=$(nproc 2>/dev/null || echo 4)

mkdir -p "$(dirname "$SAIDA_CSV")" "$DIR_TMP"

soma_contagem() {
    awk -F, 'NR > 1 { s += $3 } END { printf "%.0f\n", s + 0 }' "$1"
}

if [ ! -x "$BIN" ]; then
    echo "Erro: binario diagnostico nao encontrado ($BIN)." >&2
    exit 1
fi

if [ ! -f "$ENTRADA" ]; then
    echo "Erro: $ENTRADA nao encontrado." >&2
    exit 1
fi

N_REG=$(( $(wc -l < "$ENTRADA") - 1 ))

if [ ! -f "$REF" ]; then
    ./bin/sequencial "$ENTRADA" "$REF" 2>/dev/null || exit 1
fi

echo "entrada,registros,processos,repeticao,t_prep_alloc_s,t_scatterv_s,t_processa_min_s,t_processa_max_s,t_reduce_s,t_total_s,validacao" > "$SAIDA_CSV"
echo "Diagnostico por fases: entrada=$ENTRADA procs=[$PROCS] (cores_fisicos=$N_CORES; p>$N_CORES usa --use-hwthread-cpus)" >&2

falhas=0
for p in $PROCS; do
    for rep in aquecimento 1 2 3 4 5; do
        rm -f "$OUT"
        if [ "$p" -gt "$N_CORES" ]; then
            mpirun --use-hwthread-cpus -np "$p" "./$BIN" "$ENTRADA" "$OUT" 2>"$ERR"
        else
            mpirun -np "$p" "./$BIN" "$ENTRADA" "$OUT" 2>"$ERR"
        fi
        status=$?

        linha=$(grep '^DIAG|' "$ERR" | head -n 1)
        t_prep=$(echo "$linha" | sed -n 's/.*t_prep_alloc=\([0-9.]*\).*/\1/p')
        t_scat=$(echo "$linha" | sed -n 's/.*t_scatterv=\([0-9.]*\).*/\1/p')
        t_pmin=$(echo "$linha" | sed -n 's/.*t_processa_min=\([0-9.]*\).*/\1/p')
        t_pmax=$(echo "$linha" | sed -n 's/.*t_processa_max=\([0-9.]*\).*/\1/p')
        t_red=$(echo "$linha"  | sed -n 's/.*t_reduce=\([0-9.]*\).*/\1/p')
        t_tot=$(echo "$linha"  | sed -n 's/.*t_total=\([0-9.]*\).*/\1/p')

        valid="OK"
        if [ "$status" -ne 0 ] || [ -z "$t_tot" ] || [ ! -f "$OUT" ] ||
           ! cmp -s "$OUT" "$REF" || [ "$(soma_contagem "$OUT")" -ne "$N_REG" ]; then
            valid="FALHOU"
            falhas=$((falhas + 1))
        fi

        printf 'grande,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' \
            "$N_REG" "$p" "$rep" "${t_prep:-NA}" "${t_scat:-NA}" "${t_pmin:-NA}" \
            "${t_pmax:-NA}" "${t_red:-NA}" "${t_tot:-NA}" "$valid" >> "$SAIDA_CSV"

        printf '  p=%-2s rep=%-11s prep=%s scat=%s proc=[%s..%s] red=%s tot=%s %s\n' \
            "$p" "$rep" "${t_prep:-NA}" "${t_scat:-NA}" "${t_pmin:-NA}" \
            "${t_pmax:-NA}" "${t_red:-NA}" "${t_tot:-NA}" "$valid" >&2
    done
done

rm -f "$ERR" "$OUT"
echo "Concluido: falhas=$falhas | salvo em $SAIDA_CSV" >&2
[ "$falhas" -eq 0 ]
