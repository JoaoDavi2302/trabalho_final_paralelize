#!/usr/bin/env bash
# Validacao automatizada do Nivel Ouro (OpenMPI) contra a versao sequencial
# e contra dados/esperado_conhecido.csv.

export LC_NUMERIC=C

# Executa a partir da raiz do repositorio
cd "$(dirname "$0")/.." || exit 1

PROCS="${PROCS:-1 2 4 8}"
REPETICOES="${REPETICOES:-3}"
MPI_FLAGS="${MPI_FLAGS:---use-hwthread-cpus}"
DIR_DADOS="dados"
DIR_SAIDAS="nivel_ouro/saidas_validacao"
BIN_GERA="bin/gera_csv"
BIN_SEQ="bin/sequencial"
BIN_MPI="bin/openmpi"
INCLUIR_GRANDE=1
TOTAL=0
FALHAS=0

for arg in "$@"; do
    case "$arg" in
        --sem-grande)
            INCLUIR_GRANDE=0
            ;;
        --limpa)
            rm -rf "$DIR_SAIDAS"
            echo "Pasta $DIR_SAIDAS removida."
            exit 0
            ;;
        *)
            echo "Uso: $0 [--sem-grande] [--limpa]" >&2
            exit 1
            ;;
    esac
done

# Verifica disponibilidade do toolchain OpenMPI
if ! command -v mpicc >/dev/null 2>&1 || ! command -v mpirun >/dev/null 2>&1; then
    echo "Erro: mpicc e/ou mpirun nao encontrados no PATH. Instale o OpenMPI." >&2
    exit 1
fi

# Compila os executaveis necessarios sem alterar Bronze ou Prata
if ! make -s gera_csv sequencial openmpi; then
    echo "Erro: falha na compilacao via make." >&2
    exit 1
fi

mkdir -p "$DIR_DADOS" "$DIR_SAIDAS"

# Garante a presenca das entradas sinteticas (semente 42)
gera_se_faltar() {
    local arquivo="$1"
    local n="$2"
    if [ ! -f "$arquivo" ]; then
        if ! "./$BIN_GERA" "$n" 42 "$arquivo"; then
            echo "Erro: falha ao gerar $arquivo." >&2
            exit 1
        fi
    fi
}

gera_se_faltar "$DIR_DADOS/pequeno.csv" 10000
gera_se_faltar "$DIR_DADOS/nao_divisivel.csv" 10007
gera_se_faltar "$DIR_DADOS/medio.csv" 1000000
if [ "$INCLUIR_GRANDE" -eq 1 ]; then
    gera_se_faltar "$DIR_DADOS/grande.csv" 10000000
fi

# Soma a coluna contagem de um CSV de saida
soma_contagem() {
    awk -F, 'NR > 1 { s += $3 } END { printf "%.0f\n", s + 0 }' "$1"
}

# Extrai o tempo de processamento reportado em stderr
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

# Converte MPI_FLAGS em array para passagem segura ao mpirun
mpi_flags_arr=()
if [ -n "$MPI_FLAGS" ]; then
    read -r -a mpi_flags_arr <<< "$MPI_FLAGS"
fi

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

    # Executa referencia sequencial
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

    # Executa versao OpenMPI para cada numero de processos
    local p
    for p in $PROCS; do
        TOTAL=$((TOTAL + 1))
        local ok_mpi=1
        local soma_tempo="0"
        local n_tempo=0
        local r

        for ((r = 1; r <= REPETICOES; r++)); do
            local saida_mpi="$DIR_SAIDAS/mpi_${nome}_p${p}_r${r}.csv"
            if ! mpirun "${mpi_flags_arr[@]}" -np "$p" "./$BIN_MPI" "$entrada" "$saida_mpi" 2>"$log_err"; then
                ok_mpi=0
                echo "Erro: falha ao executar OpenMPI ($p procs, rep $r) em $arquivo." >&2
                cat "$log_err" >&2
                continue
            fi

            local tempo_r
            tempo_r=$(extrai_tempo "$log_err")
            if [ -n "$tempo_r" ]; then
                soma_tempo=$(awk -v a="$soma_tempo" -v b="$tempo_r" 'BEGIN { printf "%.9f", a + b }')
                n_tempo=$((n_tempo + 1))
            fi

            if [ ! -f "$saida_seq" ] || ! cmp -s "$saida_seq" "$saida_mpi"; then
                ok_mpi=0
                echo "Erro: saida OpenMPI diferente da sequencial ($arquivo, $p procs, rep $r)." >&2
            fi

            if [ -n "$esperado" ] && [ -f "$esperado" ] && ! cmp -s "$esperado" "$saida_mpi"; then
                ok_mpi=0
                echo "Erro: saida OpenMPI diferente de $esperado ($arquivo, $p procs, rep $r)." >&2
            fi

            local soma_mpi
            soma_mpi=$(soma_contagem "$saida_mpi")
            if [ "$soma_mpi" -ne "$registros" ]; then
                ok_mpi=0
                echo "Erro: contagem ($soma_mpi) diferente de registros ($registros) em $saida_mpi." >&2
            fi
        done

        tempo_fmt="-"
        if [ "$n_tempo" -gt 0 ]; then
            tempo_fmt=$(awk -v s="$soma_tempo" -v n="$n_tempo" 'BEGIN { printf "%.6f s", s / n }')
        fi

        if [ "$ok_mpi" -eq 1 ]; then
            printf "%-20s %-8s %-10s %s\n" "$arquivo" "$p" "OK" "$tempo_fmt"
        else
            FALHAS=$((FALHAS + 1))
            printf "%-20s %-8s %-10s %s\n" "$arquivo" "$p" "FALHOU" "$tempo_fmt"
        fi
    done

    rm -f "$log_err"
}

printf "%-20s %-8s %-10s %s\n" "entrada" "procs" "resultado" "tempo"

valida_entrada "$DIR_DADOS/caso_conhecido.csv" "$DIR_DADOS/esperado_conhecido.csv"
valida_entrada "$DIR_DADOS/pequeno.csv" ""
valida_entrada "$DIR_DADOS/nao_divisivel.csv" ""
valida_entrada "$DIR_DADOS/medio.csv" ""
if [ "$INCLUIR_GRANDE" -eq 1 ]; then
    valida_entrada "$DIR_DADOS/grande.csv" ""
fi

echo ""
echo "Resumo: $TOTAL testes, $FALHAS falhas"

if [ "$FALHAS" -gt 0 ]; then
    exit 1
fi
exit 0
