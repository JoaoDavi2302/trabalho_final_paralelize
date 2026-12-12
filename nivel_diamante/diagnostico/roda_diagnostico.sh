#!/usr/bin/env bash
# Executa medicao diagnostica por fase (breakdown) em dados/grande.csv
# para p = 2 e p = 4 (1 aquecimento + 5 repeticoes medidas).
set -u
export LC_ALL=C
cd "$(dirname "$0")/../.." || exit 1

BIN="nivel_diamante/diagnostico/openmpi_diag"
ENTRADA="dados/grande.csv"
SAIDA_CSV="nivel_diamante/resultados/brutos/diagnostico_fases.csv"
DIR_TMP="nivel_diamante/saidas_tmp"
REF="$DIR_TMP/ref_grande.csv"
ERR="$DIR_TMP/diag_err.tmp"
OUT="$DIR_TMP/diag_out.csv"

mkdir -p "$(dirname "$SAIDA_CSV")" "$DIR_TMP"

if [ ! -f "$REF" ]; then
    ./bin/sequencial "$ENTRADA" "$REF" 2>/dev/null || exit 1
fi

N_REG=$(( $(wc -l < "$ENTRADA") - 1 ))

echo "entrada,registros,processos,repeticao,t_prep_alloc_s,t_scatterv_s,t_processa_min_s,t_processa_max_s,t_reduce_s,t_total_s,validacao" > "$SAIDA_CSV"

falhas=0
for p in 2 4; do
    for rep in aquecimento 1 2 3 4 5; do
        rm -f "$OUT"
        mpirun -np "$p" "./$BIN" "$ENTRADA" "$OUT" 2>"$ERR"
        status=$?

        linha=$(grep '^DIAG|' "$ERR" | head -n 1)
        t_prep=$(echo "$linha" | sed -n 's/.*t_prep_alloc=\([0-9.]*\).*/\1/p')
        t_scat=$(echo "$linha" | sed -n 's/.*t_scatterv=\([0-9.]*\).*/\1/p')
        t_pmin=$(echo "$linha" | sed -n 's/.*t_processa_min=\([0-9.]*\).*/\1/p')
        t_pmax=$(echo "$linha" | sed -n 's/.*t_processa_max=\([0-9.]*\).*/\1/p')
        t_red=$(echo "$linha"  | sed -n 's/.*t_reduce=\([0-9.]*\).*/\1/p')
        t_tot=$(echo "$linha"  | sed -n 's/.*t_total=\([0-9.]*\).*/\1/p')

        valid="OK"
        if [ "$status" -ne 0 ] || [ -z "$t_tot" ] || [ ! -f "$OUT" ] || ! cmp -s "$OUT" "$REF"; then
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
