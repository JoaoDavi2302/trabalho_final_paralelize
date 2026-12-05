#!/usr/bin/env bash
# Executor de benchmark do Nivel Prata.
#
# Para cada configuracao (versao x entrada x threads) faz AQUEC execucoes de
# aquecimento (registradas, mas descartadas da analise) e REPS repeticoes
# medidas. Cada execucao e validada contra a saida de referencia da versao
# sequencial (igualdade exata com cmp) e pela invariante soma(contagem) == N.
#
# O tempo registrado e o impresso pelo proprio programa em stderr: medido apos
# a leitura da entrada e antes da gravacao da saida, incluindo a regiao
# paralela e toda a sincronizacao (protocolo experimental, secao 3.2).
#
# Uso (na raiz do repositorio):
#   VERSOES="seq omp" ENTRADAS="pequeno medio grande" THREADS="1 2 4 8" \
#   SAIDA=nivel_prata/resultados/brutos/principal.csv \
#   ./nivel_prata/benchmark/benchmark.sh
#
# Variaveis:
#   VERSOES     lista de versoes. Rotulos conhecidos: seq, omp, omp_rev.
#               Tambem aceita "rotulo=caminho/do/binario" (versao OpenMP).
#               A versao "seq" e executada uma vez por entrada (1 thread).
#   ENTRADAS    nomes das entradas em dados/<nome>.csv
#   THREADS     quantidades de threads para as versoes OpenMP
#   REPS        repeticoes medidas por configuracao (padrao 5)
#   AQUEC       execucoes de aquecimento por configuracao (padrao 1)
#   INTERCALAR  1 = alterna as versoes a cada repeticao (comparacao justa
#               entre versoes); 0 = configuracoes em sequencia (padrao)
#   SAIDA       CSV bruto de saida (Tabela 1)

export LC_ALL=C
cd "$(dirname "$0")/../.." || exit 1

VERSOES="${VERSOES:-seq omp}"
ENTRADAS="${ENTRADAS:-pequeno medio grande}"
THREADS="${THREADS:-1 2 4 8}"
REPS="${REPS:-5}"
AQUEC="${AQUEC:-1}"
INTERCALAR="${INTERCALAR:-0}"
SAIDA="${SAIDA:-nivel_prata/resultados/brutos/benchmark.csv}"
DIR_TMP="nivel_prata/saidas_tmp"
FALHAS=0
EXECUCOES=0

mkdir -p "$DIR_TMP" "$(dirname "$SAIDA")"

# Resolve o binario de uma versao
binario() {
    case "$1" in
        seq) echo "bin/sequencial" ;;
        omp) echo "bin/openmp" ;;
        omp_rev) echo "bin/openmp_rev" ;;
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
# Argumentos: versao entrada threads repeticao
executa() {
    local versao="$1" entrada="$2" t="$3" rep="$4"
    local bin rot arq saida err tempo valid
    bin=$(binario "$versao")
    [[ "$bin" != /* ]] && bin="./$bin"
    rot=$(rotulo "$versao")
    # a versao sequencial e sempre registrada com 1 thread
    [ "$rot" = "seq" ] && t=1
    arq="dados/${entrada}.csv"
    saida="$DIR_TMP/out_${rot}_${entrada}_t${t}.csv"
    err="$DIR_TMP/err.tmp"

    rm -f "$saida"
    if [ "$rot" = "seq" ]; then
        "$bin" "$arq" "$saida" 2>"$err"
    else
        "$bin" "$arq" "$saida" "$t" 2>"$err"
    fi
    local status=$?
    tempo=$(extrai_tempo "$err")

    valid="OK"
    if [ "$status" -ne 0 ] || [ -z "$tempo" ] ||
       ! cmp -s "$saida" "$DIR_TMP/ref_${entrada}.csv" ||
       [ "$(soma_contagem "$saida")" -ne "${N_REG[$entrada]}" ]; then
        valid="FALHOU"
        FALHAS=$((FALHAS + 1))
    fi
    EXECUCOES=$((EXECUCOES + 1))

    printf '%s,%s,%s,%s,%s,%s,%s\n' "$rot" "$entrada" "${N_REG[$entrada]}" \
        "$t" "$rep" "${tempo:-NA}" "$valid" >> "$SAIDA"
    printf '  %-14s %-8s t=%-2s rep=%-11s %10s s  %s\n' "$rot" "$entrada" "$t" \
        "$rep" "${tempo:-NA}" "$valid" >&2
}

# Threads aplicaveis a uma versao (seq sempre 1)
threads_de() {
    if [ "$(rotulo "$1")" = "seq" ]; then echo 1; else echo "$THREADS"; fi
}

# --- Preparacao -------------------------------------------------------------

for v in $VERSOES; do
    b=$(binario "$v")
    if [ -z "$b" ] || [ ! -x "$b" ]; then
        echo "Erro: binario da versao '$v' nao encontrado ($b). Rode make." >&2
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

echo "versao,entrada,registros,threads,repeticao,tempo_s,validacao" > "$SAIDA"
echo "Benchmark: versoes=[$VERSOES] entradas=[$ENTRADAS] threads=[$THREADS] aquec=$AQUEC reps=$REPS intercalar=$INTERCALAR" >&2

# --- Execucao ---------------------------------------------------------------

for e in $ENTRADAS; do
    if [ "$INTERCALAR" -eq 1 ]; then
        # Mesmo numero de threads para todas as versoes, alternando a cada rep
        for t in $THREADS; do
            for ((a = 1; a <= AQUEC; a++)); do
                for v in $VERSOES; do executa "$v" "$e" "$t" "aquecimento"; done
            done
            for ((r = 1; r <= REPS; r++)); do
                for v in $VERSOES; do executa "$v" "$e" "$t" "$r"; done
            done
        done
    else
        for v in $VERSOES; do
            for t in $(threads_de "$v"); do
                for ((a = 1; a <= AQUEC; a++)); do executa "$v" "$e" "$t" "aquecimento"; done
                for ((r = 1; r <= REPS; r++)); do executa "$v" "$e" "$t" "$r"; done
            done
        done
    fi
done

rm -f "$DIR_TMP/err.tmp"
echo "Concluido: $EXECUCOES execucoes, $FALHAS falhas de validacao. Bruto em $SAIDA" >&2
[ "$FALHAS" -eq 0 ]
