#!/usr/bin/env bash

export LC_NUMERIC=C

# Executa a partir da raiz do repositorio, onde fica o codigo comum aos niveis
cd "$(dirname "$0")/.." || exit 1

# Configuracoes padrao
THREADS="${THREADS:-1 2 4 8}"
REPETICOES="${REPETICOES:-3}"
DIR_DADOS="dados"
DIR_SAIDAS="nivel_bronze/saidas_validacao"
BIN_GERA="bin/gera_csv"
BIN_SEQ="bin/sequencial"
BIN_OMP="bin/openmp"
INCLUIR_GRANDE=0
TOTAL=0
FALHAS=0

# Analisa opcoes de linha de comando
for arg in "$@"; do
    case "$arg" in
        --grande)
            INCLUIR_GRANDE=1
            ;;
        --limpa)
            rm -rf "$DIR_SAIDAS"
            echo "Pasta $DIR_SAIDAS removida."
            exit 0
            ;;
        *)
            echo "Uso: $0 [--grande] [--limpa]" >&2
            exit 1
            ;;
    esac
done

# Compila os executaveis do projeto
compila() {
    if ! make >/dev/null; then
        echo "Erro: falha na compilacao com make." >&2
        exit 1
    fi
    if [ -x "bin/paralelo" ]; then
        BIN_OMP="bin/paralelo"
        return
    fi
    local precisa=0
    if [ ! -x "$BIN_OMP" ]; then
        precisa=1
    else
        local arq
        for arq in nivel_bronze/src/ocorrencias_par.c src/comum/entrada.c src/comum/ocorrencias.c include/entrada.h include/ocorrencias.h include/generate_data.h; do
            if [ "$arq" -nt "$BIN_OMP" ]; then
                precisa=1
                break
            fi
        done
    fi
    if [ "$precisa" -eq 1 ]; then
        mkdir -p bin
        if ! gcc -O2 -Wall -Wextra -fopenmp -Iinclude -o "$BIN_OMP" nivel_bronze/src/ocorrencias_par.c src/comum/entrada.c src/comum/ocorrencias.c; then
            echo "Erro: falha ao compilar versao OpenMP." >&2
            exit 1
        fi
    fi
}

# Soma a coluna contagem de um CSV de saida
soma_contagem() {
    awk -F, 'NR > 1 { s += $3 } END { printf "%.0f\n", s + 0 }' "$1"
}

# Extrai o tempo de processamento do stderr do programa
extrai_tempo() {
    awk '{
        if (match($0, /tempo de processamento:[[:space:]]*[0-9.]+/)) {
            t = substr($0, RSTART, RLENGTH)
            sub(/tempo de processamento:[[:space:]]*/, "", t)
            print t
            exit
        }
    }' "$1"
}

# Procura o arquivo esperado na pasta de dados ou na raiz
busca_esperado() {
    local nome="$1"
    if [ -f "$DIR_DADOS/esperado_${nome}.csv" ]; then
        echo "$DIR_DADOS/esperado_${nome}.csv"
    elif [ -f "esperado_${nome}.csv" ]; then
        echo "esperado_${nome}.csv"
    fi
}

# Executa a validacao completa para uma entrada
valida_entrada() {
    local entrada="$1"
    local esperado="$2"
    local arquivo="${entrada##*/}"
    local nome="${arquivo%.csv}"
    local saida_seq="$DIR_SAIDAS/seq_${nome}.csv"
    local log_err="$DIR_SAIDAS/stderr.tmp"

    if [ ! -f "$entrada" ]; then
        TOTAL=$((TOTAL + 1))
        FALHAS=$((FALHAS + 1))
        printf "%-20s %-8s %-10s %s\n" "$arquivo" "seq" "FALHOU" "-"
        echo "Erro: entrada nao encontrada ($entrada)." >&2
        return
    fi

    local linhas
    linhas=$(wc -l < "$entrada")
    local registros=$((linhas - 1))

    # Executa a versao sequencial uma vez
    TOTAL=$((TOTAL + 1))
    local ok_seq=1
    if ! "./$BIN_SEQ" "$entrada" "$saida_seq" 2>"$log_err"; then
        ok_seq=0
        echo "Erro: falha ao executar sequencial em $arquivo." >&2
    fi

    local tempo_seq
    tempo_seq=$(extrai_tempo "$log_err")
    local tempo_fmt="-"
    if [ -n "$tempo_seq" ]; then
        tempo_fmt="${tempo_seq} s"
    fi

    if [ "$ok_seq" -eq 1 ]; then
        local soma
        soma=$(soma_contagem "$saida_seq")
        if [ "$soma" -ne "$registros" ]; then
            ok_seq=0
            echo "Erro: contagem ($soma) diferente de registros ($registros) em $saida_seq." >&2
        fi
    fi

    if [ "$ok_seq" -eq 1 ] && [ -n "$esperado" ] && [ -f "$esperado" ]; then
        if ! cmp -s "$saida_seq" "$esperado"; then
            ok_seq=0
            echo "Erro: saida sequencial diferente de $esperado." >&2
        fi
    fi

    if [ "$ok_seq" -eq 1 ]; then
        printf "%-20s %-8s %-10s %s\n" "$arquivo" "seq" "OK" "$tempo_fmt"
    else
        FALHAS=$((FALHAS + 1))
        printf "%-20s %-8s %-10s %s\n" "$arquivo" "seq" "FALHOU" "$tempo_fmt"
    fi

    # Executa a versao OpenMP para cada numero de threads
    local t
    for t in $THREADS; do
        TOTAL=$((TOTAL + 1))
        local ok_omp=1
        local soma_tempo="0"
        local n_tempo=0
        local r

        for ((r = 1; r <= REPETICOES; r++)); do
            local saida_omp="$DIR_SAIDAS/omp_${nome}_t${t}_r${r}.csv"
            if ! "./$BIN_OMP" "$entrada" "$saida_omp" "$t" 2>"$log_err"; then
                ok_omp=0
                echo "Erro: falha ao executar OpenMP ($t threads, rep $r) em $arquivo." >&2
                continue
            fi

            local tempo_r
            tempo_r=$(extrai_tempo "$log_err")
            if [ -n "$tempo_r" ]; then
                soma_tempo=$(awk -v a="$soma_tempo" -v b="$tempo_r" 'BEGIN { printf "%.9f", a + b }')
                n_tempo=$((n_tempo + 1))
            fi

            if [ ! -f "$saida_seq" ] || ! cmp -s "$saida_seq" "$saida_omp"; then
                ok_omp=0
                echo "Erro: saida OpenMP diferente da sequencial ($arquivo, $t threads, rep $r)." >&2
            fi

            local soma_omp
            soma_omp=$(soma_contagem "$saida_omp")
            if [ "$soma_omp" -ne "$registros" ]; then
                ok_omp=0
                echo "Erro: contagem ($soma_omp) diferente de registros ($registros) em $saida_omp." >&2
            fi
        done

        tempo_fmt="-"
        if [ "$n_tempo" -gt 0 ]; then
            tempo_fmt=$(awk -v s="$soma_tempo" -v n="$n_tempo" 'BEGIN { printf "%.6f s", s / n }')
        fi

        if [ "$ok_omp" -eq 1 ]; then
            printf "%-20s %-8s %-10s %s\n" "$arquivo" "$t" "OK" "$tempo_fmt"
        else
            FALHAS=$((FALHAS + 1))
            printf "%-20s %-8s %-10s %s\n" "$arquivo" "$t" "FALHOU" "$tempo_fmt"
        fi
    done

    rm -f "$log_err"
}

compila
mkdir -p "$DIR_SAIDAS"

# Gera entrada com tamanho nao divisivel se ainda nao existir
if [ ! -f "$DIR_DADOS/nao_divisivel.csv" ]; then
    mkdir -p "$DIR_DADOS"
    if ! "./$BIN_GERA" 10007 42 "$DIR_DADOS/nao_divisivel.csv"; then
        echo "Erro: falha ao gerar $DIR_DADOS/nao_divisivel.csv." >&2
        exit 1
    fi
fi

# Imprime cabecalho da tabela
printf "%-20s %-8s %-10s %s\n" "entrada" "threads" "resultado" "tempo"

# Valida as entradas padrao
valida_entrada "$DIR_DADOS/pequeno.csv" "$(busca_esperado pequeno)"
valida_entrada "$DIR_DADOS/nao_divisivel.csv" "$(busca_esperado nao_divisivel)"
valida_entrada "$DIR_DADOS/medio.csv" "$(busca_esperado medio)"

if [ "$INCLUIR_GRANDE" -eq 1 ]; then
    valida_entrada "$DIR_DADOS/grande.csv" "$(busca_esperado grande)"
fi

# Inclui o caso conhecido automaticamente se existir
if [ -f "$DIR_DADOS/caso_conhecido.csv" ] && [ -f "$DIR_DADOS/esperado_conhecido.csv" ]; then
    valida_entrada "$DIR_DADOS/caso_conhecido.csv" "$DIR_DADOS/esperado_conhecido.csv"
elif [ -f "caso_conhecido.csv" ] && [ -f "esperado_conhecido.csv" ]; then
    valida_entrada "caso_conhecido.csv" "esperado_conhecido.csv"
fi

echo ""
echo "Resumo: $TOTAL testes, $FALHAS falhas"

if [ "$FALHAS" -gt 0 ]; then
    exit 1
fi
exit 0
