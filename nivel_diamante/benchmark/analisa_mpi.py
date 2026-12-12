#!/usr/bin/env python3
"""Analise dos benchmarks do Nivel Diamante (OpenMPI + comparacao integrada).

Usa apenas a biblioteca padrao do Python (sem matplotlib ou dependencias externas).

Modos disponiveis:
  principal   -> le brutos/principal_mpi.csv        -> tabelas/sintese_mpi.{csv,md} e mpi1_vs_seq.{csv,md}
  diagnostico -> le brutos/diagnostico_fases.csv    -> tabelas/diagnostico_fases.{csv,md}
  comparacao  -> le brutos/comparacao_mpi.csv       -> tabelas/comparacao_mpi.{csv,md}
  integrada   -> le brutos/comparacao_integrada.csv -> tabelas/comparacao_integrada.{csv,md}

Uso (na raiz do repositorio):
  python3 nivel_diamante/benchmark/analisa_mpi.py principal
  python3 nivel_diamante/benchmark/analisa_mpi.py diagnostico
  python3 nivel_diamante/benchmark/analisa_mpi.py comparacao
  python3 nivel_diamante/benchmark/analisa_mpi.py integrada
"""

import argparse
import csv
import statistics
import sys
from collections import defaultdict
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
RES = RAIZ / "nivel_diamante" / "resultados"
BRUTOS = RES / "brutos"
TABELAS = RES / "tabelas"

ORDEM_ENTRADAS = ["pequeno", "medio", "grande"]
NOME_VERSAO = {
    "seq": "Sequencial",
    "omp": "OpenMP inicial",
    "omp_rev": "OpenMP revisada",
    "mpi": "OpenMPI inicial",
    "mpi_rev": "OpenMPI revisada",
}


def le_bruto(caminho):
    """Le o CSV bruto padrao. Devolve (medidas, falhas, total_linhas); medidas exclui aquecimento."""
    medidas, falhas = [], []
    total = 0
    with open(caminho, newline="") as f:
        for lin in csv.DictReader(f):
            total += 1
            if lin["validacao"] != "OK":
                falhas.append(lin)
            if lin["repeticao"] == "aquecimento":
                continue
            lin["processos"] = int(lin["processos"])
            lin["registros"] = int(lin["registros"])
            lin["tempo_s"] = float(lin["tempo_s"])
            medidas.append(lin)
    return medidas, falhas, total


def agrega(medidas):
    """Agrupa os tempos por (versao, entrada, processos)."""
    grupos = defaultdict(list)
    regs = {}
    for m in medidas:
        k = (m["versao"], m["entrada"], m["processos"])
        grupos[k].append(m["tempo_s"])
        regs[m["entrada"]] = m["registros"]
    return grupos, regs


def resumo(tempos):
    med = statistics.median(tempos)
    desv = statistics.stdev(tempos) if len(tempos) > 1 else 0.0
    amp = max(tempos) - min(tempos)
    return {
        "n": len(tempos),
        "mediana": med,
        "minimo": min(tempos),
        "maximo": max(tempos),
        "desvio": desv,
        "cv_pct": (desv / med * 100.0) if med > 0 else 0.0,
        "amp_pct": (amp / med * 100.0) if med > 0 else 0.0,
    }


def ordena_entradas(entradas):
    return sorted(
        entradas,
        key=lambda e: (ORDEM_ENTRADAS.index(e) if e in ORDEM_ENTRADAS else 99, e),
    )


def nome_versao(v):
    return NOME_VERSAO.get(v, v)


def br(x, casas=6):
    """Numero com virgula decimal (para tabelas em Markdown)."""
    return f"{x:.{casas}f}".replace(".", ",")


def grava_csv(caminho, cab, linhas):
    caminho.parent.mkdir(parents=True, exist_ok=True)
    with open(caminho, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(cab)
        w.writerows(linhas)
    print(f"  tabela: {caminho.relative_to(RAIZ)}")


def grava_md(caminho, titulo, cab, linhas, notas=()):
    caminho.parent.mkdir(parents=True, exist_ok=True)
    with open(caminho, "w") as f:
        f.write(f"# {titulo}\n\n")
        f.write("| " + " | ".join(cab) + " |\n")
        f.write("|" + "|".join(["---"] * len(cab)) + "|\n")
        for lin in linhas:
            f.write("| " + " | ".join(str(c) for c in lin) + " |\n")
        if notas:
            f.write("\n")
            for n in notas:
                f.write(f"- {n}\n")
    print(f"  tabela: {caminho.relative_to(RAIZ)}")


def checa_falhas(falhas, total, origem):
    if falhas:
        print(
            f"ATENCAO: {len(falhas)} execucoes com validacao FALHOU em {origem}",
            file=sys.stderr,
        )
        for f in falhas[:10]:
            print("   ", f, file=sys.stderr)
        sys.exit(1)
    else:
        print(f"  validacao: todas as {total} execucoes OK em {origem.name}")


# --------------------------------------------------------------------------
# Desafio 1: Sequencial x OpenMPI inicial
# --------------------------------------------------------------------------

def principal(args):
    bruto = Path(args.bruto or BRUTOS / "principal_mpi.csv")
    medidas, falhas, total = le_bruto(bruto)
    checa_falhas(falhas, total, bruto)

    grupos, regs = agrega(medidas)
    entradas = ordena_entradas({k[1] for k in grupos})
    versoes_par = sorted({k[0] for k in grupos if k[0] != "seq"})

    cab = [
        "versao", "entrada", "registros", "processos", "n",
        "mediana_s", "minimo_s", "maximo_s", "desvio_s", "cv_pct",
        "speedup", "eficiencia_pct",
    ]
    linhas, linhas_md = [], []
    metr = {}
    alertas_var = []

    for e in entradas:
        ts = statistics.median(grupos[("seq", e, 1)])
        for v in ["seq"] + versoes_par:
            for p in sorted(pp for (vv, ee, pp) in grupos if vv == v and ee == e):
                r = resumo(grupos[(v, e, p)])
                s = ts / r["mediana"]
                ef = s / p
                metr[(v, e, p)] = (r["mediana"], s, ef)
                linhas.append([
                    v, e, regs[e], p, r["n"],
                    f"{r['mediana']:.6f}", f"{r['minimo']:.6f}",
                    f"{r['maximo']:.6f}", f"{r['desvio']:.6f}",
                    f"{r['cv_pct']:.2f}", f"{s:.4f}", f"{ef * 100:.2f}",
                ])
                linhas_md.append([
                    nome_versao(v),
                    f"{e} ({regs[e]:,})".replace(",", "."),
                    p, br(r["mediana"]), br(r["minimo"]), br(r["maximo"]),
                    br(r["cv_pct"], 1) + "%", br(s, 2), br(ef * 100, 1) + "%",
                ])
                if r["cv_pct"] >= 5.0 or r["amp_pct"] >= 15.0:
                    alertas_var.append((v, e, p, r))

    grava_csv(TABELAS / "sintese_mpi.csv", cab, linhas)
    grava_md(
        TABELAS / "sintese_mpi.md",
        "Tabela 2 - Sintese experimental: sequencial x OpenMPI inicial",
        ["Versao", "Entrada (registros)", "Processos", "Mediana (s)",
         "Min (s)", "Max (s)", "CV", "Speedup", "Eficiencia"],
        linhas_md,
        [
            "Mediana de 5 repeticoes medidas (1 execucao de aquecimento descartada).",
            "Speedup S(p) = Ts/Tp, com Ts = mediana da versao sequencial na mesma entrada e ambiente.",
            "Eficiencia E(p) = (S(p)/p) x 100%.",
            "Para p <= nucleos fisicos, mpirun executa com mapeamento padrao por nucleo fisico; acima disso, usa-se --use-hwthread-cpus (ver ambiente.txt).",
        ],
    )

    # OpenMPI com 1 processo x sequencial
    cab1 = [
        "versao", "entrada", "registros", "mediana_seq_s",
        "mediana_mpi1_s", "razao_mpi1_seq", "sobrecusto_pct",
    ]
    l1, l1md = [], []
    for v in versoes_par:
        for e in entradas:
            if (v, e, 1) not in metr:
                continue
            ts = metr[("seq", e, 1)][0]
            t1 = metr[(v, e, 1)][0]
            razao = t1 / ts
            l1.append([
                v, e, regs[e], f"{ts:.6f}", f"{t1:.6f}",
                f"{razao:.4f}", f"{(razao - 1) * 100:.2f}",
            ])
            l1md.append([
                nome_versao(v), e, br(ts), br(t1),
                br(razao, 3), br((razao - 1) * 100, 1) + "%",
            ])

    grava_csv(TABELAS / "mpi1_vs_seq.csv", cab1, l1)
    grava_md(
        TABELAS / "mpi1_vs_seq.md",
        "OpenMPI com 1 processo x referencia sequencial",
        ["Versao", "Entrada", "Mediana seq (s)", "Mediana MPI 1 proc (s)",
         "T_mpi1 / T_seq", "Sobrecusto"],
        l1md,
        [
            "Sobrecusto = (T_mpi1 / T_seq - 1) x 100%. Valores > 0 indicam custo do runtime/coletivas MPI.",
        ],
    )

    if alertas_var:
        print("  [ALERTA DE VARIABILIDADE] Configuracoes com CV >= 5% ou amplitude >= 15%:")
        for v, e, p, r in alertas_var:
            print(
                f"    - {v} {e} p={p}: mediana={r['mediana']:.6f}s, "
                f"min={r['minimo']:.6f}s, max={r['maximo']:.6f}s "
                f"(CV={r['cv_pct']:.1f}%, amp={r['amp_pct']:.1f}%)"
            )


# --------------------------------------------------------------------------
# Desafio 2: Diagnostico por fase (breakdown)
# --------------------------------------------------------------------------

def diagnostico(args):
    bruto = Path(args.bruto or BRUTOS / "diagnostico_fases.csv")
    cols_t = [
        "t_prep_alloc_s", "t_scatterv_s", "t_processa_min_s",
        "t_processa_max_s", "t_reduce_s", "t_total_s",
    ]
    grupos = defaultdict(lambda: defaultdict(list))
    falhas = []
    total = 0
    with open(bruto, newline="") as f:
        for lin in csv.DictReader(f):
            total += 1
            if lin["validacao"] != "OK":
                falhas.append(lin)
            if lin["repeticao"] == "aquecimento":
                continue
            p = int(lin["processos"])
            for c in cols_t:
                grupos[p][c].append(float(lin[c]))

    checa_falhas(falhas, total, bruto)

    cab = [
        "processos", "n",
        "t_prep_alloc_s", "t_prep_alloc_pct",
        "t_scatterv_s", "t_scatterv_pct",
        "t_processa_min_s", "t_processa_min_pct",
        "t_processa_max_s", "t_processa_max_pct",
        "t_reduce_s", "t_reduce_pct",
        "t_total_s", "desbalanco_ratio", "desbalanco_diff_s",
    ]
    linhas, linhas_md = [], []
    for p in sorted(grupos):
        med = {c: statistics.median(grupos[p][c]) for c in cols_t}
        tot = med["t_total_s"]
        ratio = med["t_processa_max_s"] / med["t_processa_min_s"] if med["t_processa_min_s"] > 0 else 0.0
        diff = med["t_processa_max_s"] - med["t_processa_min_s"]
        n = len(grupos[p]["t_total_s"])
        linhas.append([
            p, n,
            f"{med['t_prep_alloc_s']:.6f}", f"{med['t_prep_alloc_s'] / tot * 100:.2f}",
            f"{med['t_scatterv_s']:.6f}", f"{med['t_scatterv_s'] / tot * 100:.2f}",
            f"{med['t_processa_min_s']:.6f}", f"{med['t_processa_min_s'] / tot * 100:.2f}",
            f"{med['t_processa_max_s']:.6f}", f"{med['t_processa_max_s'] / tot * 100:.2f}",
            f"{med['t_reduce_s']:.6f}", f"{med['t_reduce_s'] / tot * 100:.2f}",
            f"{tot:.6f}", f"{ratio:.3f}", f"{diff:.6f}",
        ])
        linhas_md.append([
            p,
            f"{br(med['t_prep_alloc_s'])} ({br(med['t_prep_alloc_s'] / tot * 100, 2)}%)",
            f"{br(med['t_scatterv_s'])} ({br(med['t_scatterv_s'] / tot * 100, 2)}%)",
            f"{br(med['t_processa_min_s'])} ({br(med['t_processa_min_s'] / tot * 100, 2)}%)",
            f"{br(med['t_processa_max_s'])} ({br(med['t_processa_max_s'] / tot * 100, 2)}%)",
            f"{br(med['t_reduce_s'])} ({br(med['t_reduce_s'] / tot * 100, 2)}%)",
            br(tot),
            f"{br(ratio, 3)}x ({br(diff)} s)",
        ])

    grava_csv(TABELAS / "diagnostico_fases.csv", cab, linhas)
    grava_md(
        TABELAS / "diagnostico_fases.md",
        "Diagnostico por fase (breakdown) - OpenMPI inicial em grande.csv (10.000.000 registros)",
        ["Processos", "T_prep_alloc (max)", "T_scatterv (max)",
         "T_processa (min)", "T_processa (max)", "T_reduce (max)",
         "T_total (max)", "Desbalanco max/min (diff)"],
        linhas_md,
        [
            "Medianas de 5 repeticoes medidas (1 aquecimento descartado); percentuais relativos a mediana de T_total.",
            "Os maximos de cada fase podem ocorrer em ranks distintos, logo a soma das porcentagens pode exceder 100%.",
        ],
    )


# --------------------------------------------------------------------------
# Desafio 4: Comparacao controlada (OpenMPI inicial x OpenMPI revisada)
# --------------------------------------------------------------------------

def comparacao(args):
    bruto = Path(args.bruto or BRUTOS / "comparacao_mpi.csv")
    medidas, falhas, total = le_bruto(bruto)
    checa_falhas(falhas, total, bruto)

    grupos, regs = agrega(medidas)
    entradas = ordena_entradas({k[1] for k in grupos})

    cab = [
        "entrada", "registros", "processos", "versao", "n",
        "mediana_s", "minimo_s", "maximo_s", "desvio_s", "cv_pct",
        "speedup", "eficiencia_pct", "variacao_vs_inicial_pct",
    ]
    linhas, linhas_md = [], []

    for e in entradas:
        rs = resumo(grupos[("seq", e, 1)])
        ts = rs["mediana"]
        linhas.append([
            e, regs[e], 1, "seq", rs["n"],
            f"{rs['mediana']:.6f}", f"{rs['minimo']:.6f}",
            f"{rs['maximo']:.6f}", f"{rs['desvio']:.6f}",
            f"{rs['cv_pct']:.2f}", "1.0000", "100.00", "",
        ])
        linhas_md.append([
            f"{e} ({regs[e]:,})".replace(",", "."), 1, nome_versao("seq"),
            br(rs["mediana"]), br(rs["minimo"]), br(rs["maximo"]),
            br(rs["cv_pct"], 1) + "%", "1,00", "100,0%", "-",
        ])

        procs = sorted({pp for (v, ee, pp) in grupos if ee == e and v != "seq"})
        for p in procs:
            ti = statistics.median(grupos[("mpi", e, p)])
            for v in ["mpi", "mpi_rev"]:
                if (v, e, p) not in grupos:
                    continue
                r = resumo(grupos[(v, e, p)])
                s = ts / r["mediana"]
                ef = s / p * 100.0
                var = (r["mediana"] / ti - 1.0) * 100.0
                linhas.append([
                    e, regs[e], p, v, r["n"],
                    f"{r['mediana']:.6f}", f"{r['minimo']:.6f}",
                    f"{r['maximo']:.6f}", f"{r['desvio']:.6f}",
                    f"{r['cv_pct']:.2f}", f"{s:.4f}", f"{ef:.2f}",
                    "" if v == "mpi" else f"{var:.2f}",
                ])
                linhas_md.append([
                    f"{e} ({regs[e]:,})".replace(",", "."), p, nome_versao(v),
                    br(r["mediana"]), br(r["minimo"]), br(r["maximo"]),
                    br(r["cv_pct"], 1) + "%", br(s, 2), br(ef, 1) + "%",
                    "-" if v == "mpi" else f"{'+' if var > 0 else ''}{br(var, 1)}%",
                ])

    grava_csv(TABELAS / "comparacao_mpi.csv", cab, linhas)
    grava_md(
        TABELAS / "comparacao_mpi.md",
        "Comparacao controlada: OpenMPI inicial x OpenMPI revisada",
        ["Entrada (registros)", "Processos", "Versao", "Mediana (s)",
         "Min (s)", "Max (s)", "CV", "Speedup", "Eficiencia", "Variacao vs inicial"],
        linhas_md,
        [
            "Execucoes intercaladas na mesma sessao (1 aquecimento descartado + 5 repeticoes medidas por configuracao).",
            "Ts = mediana da versao sequencial medida na mesma sessao.",
            "CV = (desvio-padrao / mediana) x 100%.",
            "Variacao = (T_revisada / T_inicial - 1) x 100%; valores negativos indicam reducao de tempo (ganho).",
        ],
    )


# --------------------------------------------------------------------------
# Desafio 5: Comparacao integrada (Sequencial x OpenMP revisada x OpenMPI revisada)
# --------------------------------------------------------------------------

def integrada(args):
    bruto = Path(args.bruto or BRUTOS / "comparacao_integrada.csv")
    medidas, falhas, total = le_bruto(bruto)
    checa_falhas(falhas, total, bruto)

    grupos, regs = agrega(medidas)
    entradas = ordena_entradas({k[1] for k in grupos})

    cab = [
        "entrada", "registros", "recursos", "versao", "n",
        "mediana_s", "minimo_s", "maximo_s", "desvio_s", "cv_pct",
        "speedup", "eficiencia_pct", "razao_mpi_sobre_omp",
    ]
    linhas, linhas_md = [], []

    for e in entradas:
        rs = resumo(grupos[("seq", e, 1)])
        ts = rs["mediana"]
        linhas.append([
            e, regs[e], 1, "seq", rs["n"],
            f"{rs['mediana']:.6f}", f"{rs['minimo']:.6f}",
            f"{rs['maximo']:.6f}", f"{rs['desvio']:.6f}",
            f"{rs['cv_pct']:.2f}", "1.0000", "100.00", "",
        ])
        linhas_md.append([
            f"{e} ({regs[e]:,})".replace(",", "."), 1, nome_versao("seq"),
            br(rs["mediana"]), br(rs["minimo"]), br(rs["maximo"]),
            br(rs["cv_pct"], 1) + "%", "1,00", "100,0%", "-",
        ])

        recursos = sorted({pp for (v, ee, pp) in grupos if ee == e and v != "seq"})
        for p in recursos:
            t_omp = statistics.median(grupos[("omp_rev", e, p)]) if ("omp_rev", e, p) in grupos else None
            for v in ["omp_rev", "mpi_rev"]:
                if (v, e, p) not in grupos:
                    continue
                r = resumo(grupos[(v, e, p)])
                s = ts / r["mediana"]
                ef = s / p * 100.0
                razao = (r["mediana"] / t_omp) if (v == "mpi_rev" and t_omp) else None
                linhas.append([
                    e, regs[e], p, v, r["n"],
                    f"{r['mediana']:.6f}", f"{r['minimo']:.6f}",
                    f"{r['maximo']:.6f}", f"{r['desvio']:.6f}",
                    f"{r['cv_pct']:.2f}", f"{s:.4f}", f"{ef:.2f}",
                    f"{razao:.3f}" if razao is not None else "",
                ])
                linhas_md.append([
                    f"{e} ({regs[e]:,})".replace(",", "."), p, nome_versao(v),
                    br(r["mediana"]), br(r["minimo"]), br(r["maximo"]),
                    br(r["cv_pct"], 1) + "%", br(s, 2), br(ef, 1) + "%",
                    f"{br(razao, 2)}x" if razao is not None else "-",
                ])

    grava_csv(TABELAS / "comparacao_integrada.csv", cab, linhas)
    grava_md(
        TABELAS / "comparacao_integrada.md",
        "Comparacao integrada: Sequencial x OpenMP revisada (Prata) x OpenMPI revisada (Diamante)",
        ["Entrada (registros)", "Recursos", "Versao", "Mediana (s)",
         "Min (s)", "Max (s)", "CV", "Speedup", "Eficiencia", "T_mpi_rev / T_omp_rev"],
        linhas_md,
        [
            "Mesma maquina, mesma sessao e flags equivalentes (-O2 -Wall -Wextra -Iinclude; + -fopenmp no OpenMP).",
            "Mediana de 5 repeticoes medidas (1 aquecimento descartado); Ts = mediana sequencial da mesma sessao.",
            "Recursos = threads (OpenMP revisada) ou processos (OpenMPI revisada).",
            "T_mpi_rev / T_omp_rev > 1 indica OpenMP revisada mais rapida; < 1 indica OpenMPI revisada mais rapida.",
        ],
    )


def main():
    ap = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    ap.add_argument(
        "modo",
        nargs="?",
        default="principal",
        choices=["principal", "diagnostico", "comparacao", "integrada"],
        help="Modo de analise: principal, diagnostico, comparacao ou integrada",
    )
    ap.add_argument(
        "--bruto",
        help="CSV bruto customizado (opcional)",
    )
    args = ap.parse_args()
    {
        "principal": principal,
        "diagnostico": diagnostico,
        "comparacao": comparacao,
        "integrada": integrada,
    }[args.modo](args)


if __name__ == "__main__":
    main()
