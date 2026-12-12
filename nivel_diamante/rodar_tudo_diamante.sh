#!/usr/bin/env bash
# Executa toda a bateria experimental do Nivel Diamante (Desafios 1, 2, 4 e 5)
# de ponta a ponta com um unico comando, usando apenas ferramentas padrao +
# Python stdlib (sem matplotlib ou dependencias externas).
#
# Uso (a partir de qualquer diretorio):
#   ./nivel_diamante/rodar_tudo_diamante.sh
#   ./nivel_diamante/rodar_tudo_diamante.sh --dry-run

set -euo pipefail
export LC_ALL=C

# Move para a raiz do repositorio
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
cd "$RAIZ"

DRY_RUN=0
PACOTE="resultados_diamante_ryzen.tar.gz"
LOG_FILE="nivel_diamante/resultados/execucao.log"

for arg in "$@"; do
    case "$arg" in
        --dry-run)
            DRY_RUN=1
            ;;
        -h|--help)
            echo "Uso: $0 [--dry-run]"
            echo "  --dry-run   Executa preflight check e exibe o plano exato sem rodar os experimentos."
            exit 0
            ;;
        *)
            echo "Erro: argumento desconhecido '$arg'. Uso: $0 [--dry-run]" >&2
            exit 1
            ;;
    esac
done

# --------------------------------------------------------------------------
# 1. Preflight check
# --------------------------------------------------------------------------
preflight() {
    local faltando=()
    local cmd
    for cmd in gcc mpicc mpirun make python3 tar cmp awk sed; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            faltando+=("$cmd")
        fi
    done

    if [ "${#faltando[@]}" -gt 0 ]; then
        echo "ERRO: ferramentas obrigatorias ausentes no PATH: ${faltando[*]}" >&2
        echo "Instale as dependencias faltantes (gcc, openmpi, make, python3, tar) e tente novamente." >&2
        exit 1
    fi

    # Garante que todos os scripts auxiliares existem e sao executaveis
    local scripts=(
        "nivel_diamante/benchmark/coleta_ambiente_mpi.sh"
        "nivel_diamante/benchmark/benchmark_mpi.sh"
        "nivel_diamante/benchmark/analisa_mpi.py"
        "nivel_diamante/diagnostico/roda_diagnostico.sh"
    )
    local s
    for s in "${scripts[@]}"; do
        if [ ! -f "$s" ]; then
            echo "ERRO: script obrigatorio nao encontrado: $s" >&2
            exit 1
        fi
    done
}

detecta_cores() {
    local cores=""
    if command -v lscpu >/dev/null 2>&1; then
        cores="$(lscpu -p=SOCKET,CORE 2>/dev/null | grep -v '^#' | sort -u | wc -l || true)"
    fi
    if [ -z "$cores" ] || [ "$cores" -lt 1 ]; then
        cores="$(nproc 2>/dev/null || echo 1)"
    fi
    echo "$cores"
}

roda() {
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[dry-run] %s\n' "$*"
    else
        printf '>>> %s\n' "$*"
        eval "$@"
    fi
}

executa_fluxo() {
    local n_cores n_cpus
    n_cores="$(detecta_cores)"
    n_cpus="$(nproc 2>/dev/null || echo "$n_cores")"

    echo "========================================================================"
    echo " Nivel Diamante - Bateria Unificada (Desafios 1, 2, 4 e 5)"
    echo " Inicio: $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo " Repositorio: $RAIZ"
    echo " CPU: $n_cores nucleos fisicos / $n_cpus threads logicas"
    if [ "$n_cores" -ge 8 ]; then
        echo " Politica MPI: mpirun -np P para p in {1, 2, 4, 8} (todos em nucleos fisicos)"
    else
        echo " Politica MPI: mpirun -np P para p <= $n_cores; --use-hwthread-cpus para p > $n_cores"
    fi
    [ "$DRY_RUN" -eq 1 ] && echo " MODO: --dry-run (nenhum arquivo sera alterado ou experimento executado)"
    echo "========================================================================"

    echo ""
    echo "[Etapa 1/7] Preflight check: OK (gcc, mpicc, mpirun, make, python3, tar)"

    echo ""
    echo "[Etapa 2/7] Coleta de ambiente -> nivel_diamante/resultados/ambiente.txt"
    roda "./nivel_diamante/benchmark/coleta_ambiente_mpi.sh nivel_diamante/resultados/ambiente.txt"

    echo ""
    echo "[Etapa 3/7] Compilacao limpa e verificacao dos dados (semente 42)"
    roda "make -B gera_csv sequencial openmp_rev openmpi openmpi_rev"
    roda "mpicc -O2 -Wall -Wextra -Iinclude -o nivel_diamante/diagnostico/openmpi_diag nivel_diamante/diagnostico/ocorrencias_mpi_diag.c src/comum/entrada.c src/comum/ocorrencias.c"
    if [ ! -f "dados/pequeno.csv" ] || [ ! -f "dados/medio.csv" ] || [ ! -f "dados/grande.csv" ]; then
        roda "make dados"
    else
        echo "  dados/pequeno.csv, medio.csv e grande.csv ja existem (pulando make dados)."
    fi

    echo ""
    echo "[Etapa 4/7] Desafio 1: Sequencial x OpenMPI inicial (pequeno, medio, grande; p=1,2,4,8)"
    roda "VERSOES='seq mpi' ENTRADAS='pequeno medio grande' PROCS='1 2 4 8' AQUEC=1 REPS=5 INTERCALAR=0 SAIDA=nivel_diamante/resultados/brutos/principal_mpi.csv ./nivel_diamante/benchmark/benchmark_mpi.sh"

    echo ""
    echo "[Etapa 5/7] Desafio 2: Diagnostico por fases em grande.csv (p=2,4,8)"
    roda "PROCS='2 4 8' SAIDA=nivel_diamante/resultados/brutos/diagnostico_fases.csv ./nivel_diamante/diagnostico/roda_diagnostico.sh"

    echo ""
    echo "[Etapa 6/7] Desafio 4: Comparacao controlada intercalada em grande.csv (seq, mpi, mpi_rev; p=2,4)"
    roda "VERSOES='seq' ENTRADAS='grande' PROCS='1' AQUEC=1 REPS=5 INTERCALAR=0 SAIDA=nivel_diamante/saidas_tmp/comp_seq.csv ./nivel_diamante/benchmark/benchmark_mpi.sh"
    roda "VERSOES='mpi mpi_rev' ENTRADAS='grande' PROCS='2 4' AQUEC=1 REPS=5 INTERCALAR=1 SAIDA=nivel_diamante/saidas_tmp/comp_mpi.csv ./nivel_diamante/benchmark/benchmark_mpi.sh"
    if [ "$DRY_RUN" -eq 1 ]; then
        echo "[dry-run] { cat nivel_diamante/saidas_tmp/comp_seq.csv; tail -n +2 nivel_diamante/saidas_tmp/comp_mpi.csv; } > nivel_diamante/resultados/brutos/comparacao_mpi.csv"
        echo "[dry-run] rm -f nivel_diamante/saidas_tmp/comp_seq.csv nivel_diamante/saidas_tmp/comp_mpi.csv"
    else
        { cat nivel_diamante/saidas_tmp/comp_seq.csv; tail -n +2 nivel_diamante/saidas_tmp/comp_mpi.csv; } \
            > nivel_diamante/resultados/brutos/comparacao_mpi.csv
        rm -f nivel_diamante/saidas_tmp/comp_seq.csv nivel_diamante/saidas_tmp/comp_mpi.csv
    fi

    echo ""
    echo "[Etapa 7/7] Desafio 5: Comparacao integrada (seq, omp_rev, mpi_rev; pequeno, medio, grande; p=1,2,4,8)"
    roda "VERSOES='seq omp_rev mpi_rev' ENTRADAS='pequeno medio grande' PROCS='1 2 4 8' AQUEC=1 REPS=5 INTERCALAR=0 SAIDA=nivel_diamante/resultados/brutos/comparacao_integrada.csv ./nivel_diamante/benchmark/benchmark_mpi.sh"

    echo ""
    echo "[Analise] Gerando tabelas CSV e Markdown (somente Python stdlib)"
    roda "python3 nivel_diamante/benchmark/analisa_mpi.py principal"
    roda "python3 nivel_diamante/benchmark/analisa_mpi.py diagnostico"
    roda "python3 nivel_diamante/benchmark/analisa_mpi.py comparacao"
    roda "python3 nivel_diamante/benchmark/analisa_mpi.py integrada"

    echo ""
    echo "========================================================================"
    echo " Bateria experimental e analise concluidas: $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "========================================================================"
}

# Preflight sempre executa antes de abrir log ou dry-run
preflight

if [ "$DRY_RUN" -eq 1 ]; then
    executa_fluxo
    echo ""
    echo "[Empacotamento]"
    echo "[dry-run] tar -czf $PACOTE nivel_diamante/resultados"
    echo "[dry-run] Log em execucao real: $LOG_FILE"
    exit 0
fi

mkdir -p "$(dirname "$LOG_FILE")"
executa_fluxo 2>&1 | tee "$LOG_FILE"

# Empacota somente apos tee encerrar e fechar execucao.log completamente
echo ""
echo "[Empacotamento] Criando $PACOTE com nivel_diamante/resultados/ ..."
tar -czf "$PACOTE" nivel_diamante/resultados
ls -lh "$PACOTE"
echo "Concluido! Envie o arquivo $PACOTE."
