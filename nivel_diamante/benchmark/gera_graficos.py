#!/usr/bin/env python3
"""Gera os graficos de alta resolucao (300 DPI) do Nivel Diamante a partir
dos CSVs de sintese em nivel_diamante/resultados/tabelas/.

Uso (na raiz do repositorio, com o venv local do Diamante):
  nivel_diamante/.venv/bin/python nivel_diamante/benchmark/gera_graficos.py
"""

import csv
import os
from collections import defaultdict
from pathlib import Path

os.environ.setdefault("MPLCONFIGDIR", "/tmp/mplconfig")
import matplotlib  # noqa: E402

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

RAIZ = Path(__file__).resolve().parents[2]
TABELAS = RAIZ / "nivel_diamante" / "resultados" / "tabelas"
GRAFICOS = RAIZ / "nivel_diamante" / "resultados" / "graficos"

COR_OMP = "tab:blue"
COR_MPI_INI = "tab:blue"
COR_MPI_REV = "tab:red"
COR_SEQ = "#666666"

plt.rcParams.update({
    "figure.dpi": 150,
    "savefig.dpi": 300,
    "font.size": 10,
    "axes.titlesize": 11,
    "axes.labelsize": 10,
    "xtick.labelsize": 9.5,
    "ytick.labelsize": 9.5,
    "legend.fontsize": 9,
    "axes.spines.top": False,
    "axes.spines.right": False,
})


BBOX_LBL = dict(boxstyle="round,pad=0.14", facecolor="white", edgecolor="none", alpha=0.85)


def br(val, casas=2):
    return f"{val:.{casas}f}".replace(".", ",")


def salva(fig, nome):
    GRAFICOS.mkdir(parents=True, exist_ok=True)
    caminho = GRAFICOS / nome
    fig.tight_layout()
    fig.savefig(caminho, dpi=300, bbox_inches="tight")
    plt.close(fig)
    print(f"  grafico: {caminho.relative_to(RAIZ)}")


def le_csv(nome):
    with open(TABELAS / nome, newline="") as f:
        return list(csv.DictReader(f))


# --------------------------------------------------------------------------
# 1. Desafio 2: Diagnostico por fases (diagnostico_fases.csv)
# --------------------------------------------------------------------------

def graf_diagnostico_fases():
    linhas = le_csv("diagnostico_fases.csv")
    ps = [int(r["processos"]) for r in linhas]
    scat = [float(r["t_scatterv_s"]) for r in linhas]
    scat_pct = [float(r["t_scatterv_pct"]) for r in linhas]
    proc = [float(r["t_processa_max_s"]) for r in linhas]
    proc_pct = [float(r["t_processa_max_pct"]) for r in linhas]
    red = [float(r["t_reduce_s"]) for r in linhas]
    red_pct = [float(r["t_reduce_pct"]) for r in linhas]
    tot = [float(r["t_total_s"]) for r in linhas]

    fig, ax = plt.subplots(figsize=(9.2, 4.9))
    xs = list(range(len(ps)))
    w = 0.19

    series = [
        ("T_scatterv (max)", scat, scat_pct, "tab:red", -1.5 * w),
        ("T_processa (max)", proc, proc_pct, "tab:blue", -0.5 * w),
        ("T_reduce (max)", red, red_pct, "tab:orange", 0.5 * w),
        ("T_total (max)", tot, None, "#4d4d4d", 1.5 * w),
    ]

    for rotulo, vals, pcts, cor, dx in series:
        pos = [x + dx for x in xs]
        barras = ax.bar(pos, vals, w, color=cor, alpha=0.88, label=rotulo, zorder=3)
        for idx, (b, v) in enumerate(zip(barras, vals)):
            v_fmt = br(v, 4) if v < 0.001 else br(v, 3)
            if pcts is not None:
                txt = f"{v_fmt} s\n({br(pcts[idx], 1)}%)"
            else:
                txt = f"{v_fmt} s"
            ax.annotate(
                txt,
                (b.get_x() + b.get_width() / 2, v),
                xytext=(0, 3),
                textcoords="offset points",
                ha="center",
                va="bottom",
                fontsize=7.6,
                fontweight="bold" if rotulo.startswith("T_scatterv") else "normal",
                color=cor if rotulo.startswith("T_scatterv") else "#222222",
            )

    ax.set_xticks(xs)
    ax.set_xticklabels([f"p = {p} processos" for p in ps])
    ax.set_ylabel("Tempo mediano (s)")
    ax.set_ylim(0, max(tot) * 1.28)
    ax.set_title(
        "Diagnóstico por fase — OpenMPI inicial em grande.csv (10.000.000 registros)"
    )
    ax.grid(alpha=0.3, axis="y", zorder=0)
    ax.legend(ncol=4, loc="upper left", frameon=True)
    fig.text(
        0.5,
        -0.02,
        "Obs.: medianas de 5 repetições; percentuais relativos a T_total (max). "
        "Como os máximos ocorrem em ranks distintos, a soma das porcentagens pode exceder 100%.",
        ha="center",
        fontsize=8.2,
        color="#555555",
    )
    salva(fig, "diagnostico_fases_mpi.png")


# --------------------------------------------------------------------------
# 2. Desafio 4: Comparacao controlada OpenMPI inicial x revisada
# --------------------------------------------------------------------------

def graf_comparacao_mpi():
    linhas = le_csv("comparacao_mpi.csv")
    dados = {}
    seq = None
    for r in linhas:
        v = r["versao"]
        p = int(r["processos"])
        item = {
            "med": float(r["mediana_s"]),
            "min": float(r["minimo_s"]),
            "max": float(r["maximo_s"]),
            "s": float(r["speedup"]),
            "ef": float(r["eficiencia_pct"]),
            "var": float(r["variacao_vs_inicial_pct"]) if r["variacao_vs_inicial_pct"] else None,
        }
        if v == "seq":
            seq = item
        else:
            dados[(v, p)] = item

    ps = sorted({p for (_, p) in dados})
    xs = list(range(len(ps)))
    w = 0.34

    fig, axs = plt.subplots(1, 2, figsize=(10.6, 4.7))

    # Painel esquerdo: Tempo mediano (s)
    ax = axs[0]
    for i, (v, rot, cor) in enumerate([
        ("mpi", "OpenMPI inicial", COR_MPI_INI),
        ("mpi_rev", "OpenMPI revisada (blocos 65.536)", COR_MPI_REV),
    ]):
        pos = [x + (i - 0.5) * w for x in xs]
        meds = [dados[(v, p)]["med"] for p in ps]
        err_lo = [dados[(v, p)]["med"] - dados[(v, p)]["min"] for p in ps]
        err_hi = [dados[(v, p)]["max"] - dados[(v, p)]["med"] for p in ps]
        barras = ax.bar(pos, meds, w, color=cor, alpha=0.85, label=rot, zorder=3)
        ax.errorbar(
            pos, meds, yerr=[err_lo, err_hi],
            fmt="none", ecolor="#222222", elinewidth=1.0, capsize=4, zorder=4,
        )
        for p, b, m, hi in zip(ps, barras, meds, err_hi):
            cx = b.get_x() + b.get_width() / 2
            top = m + hi
            if v == "mpi_rev":
                ganho = dados[(v, p)]["var"]
                txt = f"{br(m, 4)} s\n({br(ganho, 1)}%)"
                ax.annotate(
                    txt, (cx, top), xytext=(0, 4), textcoords="offset points",
                    ha="center", va="bottom", fontsize=8.5, fontweight="bold",
                    color="#9e1b1b",
                )
            else:
                ax.annotate(
                    f"{br(m, 4)} s", (cx, top), xytext=(0, 4), textcoords="offset points",
                    ha="center", va="bottom", fontsize=8.5, color="#222222",
                )

    ax.axhline(
        seq["med"], ls="--", lw=1.4, color=COR_SEQ,
        label=f"Sequencial ({br(seq['med'], 4)} s)", zorder=2,
    )
    ax.set_xticks(xs)
    ax.set_xticklabels([f"p = {p} processos" for p in ps])
    ax.set_ylabel("Tempo mediano (s)")
    ax.set_title("Tempo de processamento (barras = mín/máx)")
    ax.set_ylim(0, max(seq["med"], max(d["max"] for d in dados.values())) * 1.25)
    ax.grid(alpha=0.3, axis="y", zorder=0)
    ax.legend(loc="upper right", frameon=True, fontsize=8.4)

    # Painel direito: Speedup S(p)
    ax = axs[1]
    for i, (v, rot, cor) in enumerate([
        ("mpi", "OpenMPI inicial", COR_MPI_INI),
        ("mpi_rev", "OpenMPI revisada (blocos 65.536)", COR_MPI_REV),
    ]):
        pos = [x + (i - 0.5) * w for x in xs]
        sps = [dados[(v, p)]["s"] for p in ps]
        barras = ax.bar(pos, sps, w, color=cor, alpha=0.85, label=rot, zorder=3)
        for p, b, s in zip(ps, barras, sps):
            cx = b.get_x() + b.get_width() / 2
            if v == "mpi_rev":
                ganho = dados[(v, p)]["var"]
                txt = f"{br(s, 2)}×\n({br(ganho, 1)}%)"
                ax.annotate(
                    txt, (cx, s), xytext=(0, 4), textcoords="offset points",
                    ha="center", va="bottom", fontsize=8.5, fontweight="bold",
                    color="#9e1b1b", bbox=BBOX_LBL, zorder=6,
                )
            else:
                ax.annotate(
                    f"{br(s, 2)}×", (cx, s), xytext=(0, 4), textcoords="offset points",
                    ha="center", va="bottom", fontsize=8.5, color="#222222",
                    bbox=BBOX_LBL, zorder=6,
                )

    for idx, p in enumerate(ps):
        lbl = "Speedup ideal (S = p)" if idx == 0 else None
        ax.plot([idx - w, idx + w], [p, p], ls="--", lw=1.4, color=COR_SEQ, label=lbl, zorder=2)
    ax.axhline(1.0, ls=":", lw=1.1, color="#888888", label="Sequencial (S = 1,0)", zorder=2)

    ax.set_xticks(xs)
    ax.set_xticklabels([f"p = {p} processos" for p in ps])
    ax.set_ylabel("Speedup S(p) = Ts / Tp")
    ax.set_title("Speedup em relação à referência sequencial")
    ax.set_ylim(0, max(ps) * 1.15)
    ax.grid(alpha=0.3, axis="y", zorder=0)
    ax.legend(loc="upper left", frameon=True, fontsize=8.4)

    fig.suptitle(
        "Comparação controlada: OpenMPI inicial × OpenMPI revisada — grande.csv (10.000.000 registros)",
        fontsize=11.5,
        y=1.02,
    )
    salva(fig, "comparacao_mpi_inicial_vs_rev.png")


# --------------------------------------------------------------------------
# 3, 4, 5. Desafio 5: Comparacao integrada (comparacao_integrada.csv)
# --------------------------------------------------------------------------

def carrega_integrada():
    linhas = le_csv("comparacao_integrada.csv")
    dados = defaultdict(dict)
    regs = {}
    for r in linhas:
        e = r["entrada"]
        v = r["versao"]
        p = int(r["recursos"])
        regs[e] = int(r["registros"])
        dados[(e, v)][p] = {
            "med": float(r["mediana_s"]),
            "min": float(r["minimo_s"]),
            "max": float(r["maximo_s"]),
            "s": float(r["speedup"]),
            "ef": float(r["eficiencia_pct"]),
        }
    return dados, regs


def graf_integrada_tempo(dados, regs):
    entradas = ["medio", "grande"]
    ps = [1, 2, 4, 8]
    fig, axs = plt.subplots(1, 2, figsize=(10.6, 4.5))

    for ax, e in zip(axs, entradas):
        ts = dados[(e, "seq")][1]["med"]
        omp = [dados[(e, "omp_rev")][p] for p in ps]
        mpi = [dados[(e, "mpi_rev")][p] for p in ps]

        ax.axhline(
            ts, ls="--", lw=1.3, color=COR_SEQ,
            label=f"Sequencial ({br(ts, 4)} s)", zorder=2,
        )
        ax.errorbar(
            ps, [d["med"] for d in omp],
            yerr=[[d["med"] - d["min"] for d in omp], [d["max"] - d["med"] for d in omp]],
            marker="o", lw=1.9, capsize=3.5, color=COR_OMP,
            label="OpenMP revisada (Prata)", zorder=4,
        )
        ax.errorbar(
            ps, [d["med"] for d in mpi],
            yerr=[[d["med"] - d["min"] for d in mpi], [d["max"] - d["med"] for d in mpi]],
            marker="s", lw=1.9, capsize=3.5, color=COR_MPI_REV,
            label="OpenMPI revisada (Diamante)", zorder=4,
        )

        for p, do, dm in zip(ps, omp, mpi):
            if p == 1:
                ax.annotate(
                    br(do["med"], 4), (p, do["max"]), xytext=(6, 4),
                    textcoords="offset points", ha="left", va="bottom",
                    fontsize=8.0, color=COR_OMP, bbox=BBOX_LBL, zorder=6,
                )
                ax.annotate(
                    br(dm["med"], 4), (p, dm["med"]), xytext=(-2, -14),
                    textcoords="offset points", ha="left", va="top",
                    fontsize=8.0, color=COR_MPI_REV, bbox=BBOX_LBL, zorder=6,
                )
            else:
                # MPI >= OMP em p = 2, 4, 8
                ax.annotate(
                    br(dm["med"], 4), (p, dm["max"]), xytext=(0, 5),
                    textcoords="offset points", ha="center", va="bottom",
                    fontsize=8.2, color=COR_MPI_REV, fontweight="bold",
                    bbox=BBOX_LBL, zorder=6,
                )
                ax.annotate(
                    br(do["med"], 4), (p, do["min"]), xytext=(0, -11),
                    textcoords="offset points", ha="center", va="top",
                    fontsize=8.2, color=COR_OMP, fontweight="bold",
                    bbox=BBOX_LBL, zorder=6,
                )

        ymax = max(ts, max(d["max"] for d in omp + mpi))
        ax.set_title(f"Entrada {e} ({regs[e]:,} registros)".replace(",", "."))
        ax.set_xlabel("Recursos (threads / processos)")
        ax.set_ylabel("Tempo mediano (s)")
        ax.set_xticks(ps)
        ax.set_xlim(0.6, 8.5)
        ax.set_ylim(0, ymax * 1.22)
        ax.grid(alpha=0.3, zorder=0)
        ax.legend(loc="upper right", frameon=True, fontsize=8.4)

    fig.suptitle(
        "Comparação integrada — Tempo mediano: Sequencial × OpenMP revisada × OpenMPI revisada",
        fontsize=11.5,
        y=1.02,
    )
    salva(fig, "integrada_tempo.png")


def graf_integrada_speedup(dados, regs):
    entradas = ["medio", "grande"]
    ps = [1, 2, 4, 8]
    fig, axs = plt.subplots(1, 2, figsize=(10.6, 4.5))

    for ax, e in zip(axs, entradas):
        omp_s = [dados[(e, "omp_rev")][p]["s"] for p in ps]
        mpi_s = [dados[(e, "mpi_rev")][p]["s"] for p in ps]

        ax.plot(ps, ps, ls="--", lw=1.3, color=COR_SEQ, label="Speedup ideal (S(p) = p)", zorder=2)
        ax.plot(
            ps, omp_s, marker="o", lw=2.0, color=COR_OMP,
            label="OpenMP revisada (Prata)", zorder=4,
        )
        ax.plot(
            ps, mpi_s, marker="s", lw=2.0, color=COR_MPI_REV,
            label="OpenMPI revisada (Diamante)", zorder=4,
        )

        for p, so, sm in zip(ps, omp_s, mpi_s):
            if p == 1:
                ax.annotate(
                    f"{br(sm, 2)}×", (p, sm), xytext=(-2, 10),
                    textcoords="offset points", ha="center", va="bottom",
                    fontsize=8.2, color=COR_MPI_REV, bbox=BBOX_LBL, zorder=6,
                )
                ax.annotate(
                    f"{br(so, 2)}×", (p, so), xytext=(2, -13),
                    textcoords="offset points", ha="center", va="top",
                    fontsize=8.2, color=COR_OMP, bbox=BBOX_LBL, zorder=6,
                )
            else:
                ax.annotate(
                    f"{br(so, 2)}×", (p, so), xytext=(0, 7),
                    textcoords="offset points", ha="center", va="bottom",
                    fontsize=8.4, color=COR_OMP, fontweight="bold",
                    bbox=BBOX_LBL, zorder=6,
                )
                ax.annotate(
                    f"{br(sm, 2)}×", (p, sm), xytext=(0, -13),
                    textcoords="offset points", ha="center", va="top",
                    fontsize=8.4, color=COR_MPI_REV, fontweight="bold",
                    bbox=BBOX_LBL, zorder=6,
                )

        ax.set_title(f"Entrada {e} ({regs[e]:,} registros)".replace(",", "."))
        ax.set_xlabel("Recursos (p)")
        ax.set_ylabel("Speedup S(p) = Ts / Tp")
        ax.set_xticks(ps)
        ax.set_xlim(0.6, 8.5)
        ax.set_ylim(0, 8.8)
        ax.grid(alpha=0.3, zorder=0)
        ax.legend(loc="upper left", frameon=True, fontsize=8.4)

    fig.suptitle(
        "Comparação integrada — Speedup S(p): OpenMP revisada × OpenMPI revisada",
        fontsize=11.5,
        y=1.02,
    )
    salva(fig, "integrada_speedup.png")


def graf_integrada_eficiencia(dados, regs):
    entradas = ["medio", "grande"]
    ps = [1, 2, 4, 8]
    fig, axs = plt.subplots(1, 2, figsize=(10.6, 4.5))

    for ax, e in zip(axs, entradas):
        omp_e = [dados[(e, "omp_rev")][p]["ef"] for p in ps]
        mpi_e = [dados[(e, "mpi_rev")][p]["ef"] for p in ps]

        ax.axhline(100.0, ls="--", lw=1.3, color=COR_SEQ, label="Eficiência ideal (100%)", zorder=2)
        ax.plot(
            ps, omp_e, marker="o", lw=2.0, color=COR_OMP,
            label="OpenMP revisada (Prata)", zorder=4,
        )
        ax.plot(
            ps, mpi_e, marker="s", lw=2.0, color=COR_MPI_REV,
            label="OpenMPI revisada (Diamante)", zorder=4,
        )

        for p, eo, em in zip(ps, omp_e, mpi_e):
            if p == 1:
                ax.annotate(
                    f"{br(em, 1)}%", (p, em), xytext=(0, 8),
                    textcoords="offset points", ha="left", va="bottom",
                    fontsize=8.2, color=COR_MPI_REV, bbox=BBOX_LBL, zorder=6,
                )
                ax.annotate(
                    f"{br(eo, 1)}%", (p, eo), xytext=(-4, -14),
                    textcoords="offset points", ha="left", va="top",
                    fontsize=8.2, color=COR_OMP, bbox=BBOX_LBL, zorder=6,
                )
            else:
                ax.annotate(
                    f"{br(eo, 1)}%", (p, eo), xytext=(0, 7),
                    textcoords="offset points", ha="center", va="bottom",
                    fontsize=8.4, color=COR_OMP, fontweight="bold",
                    bbox=BBOX_LBL, zorder=6,
                )
                ax.annotate(
                    f"{br(em, 1)}%", (p, em), xytext=(0, -13),
                    textcoords="offset points", ha="center", va="top",
                    fontsize=8.4, color=COR_MPI_REV, fontweight="bold",
                    bbox=BBOX_LBL, zorder=6,
                )

        ax.set_title(f"Entrada {e} ({regs[e]:,} registros)".replace(",", "."))
        ax.set_xlabel("Recursos (p)")
        ax.set_ylabel("Eficiência E(p) (%)")
        ax.set_xticks(ps)
        ax.set_xlim(0.6, 8.5)
        ax.set_ylim(0, 118)
        ax.grid(alpha=0.3, zorder=0)
        ax.legend(loc="lower left", frameon=True, fontsize=8.4)

    fig.suptitle(
        "Comparação integrada — Eficiência E(p): OpenMP revisada × OpenMPI revisada",
        fontsize=11.5,
        y=1.02,
    )
    salva(fig, "integrada_eficiencia.png")


def main():
    print("Gerando graficos do Nivel Diamante (300 DPI)...")
    graf_diagnostico_fases()
    graf_comparacao_mpi()
    dados_int, regs_int = carrega_integrada()
    graf_integrada_tempo(dados_int, regs_int)
    graf_integrada_speedup(dados_int, regs_int)
    graf_integrada_eficiencia(dados_int, regs_int)
    print("Concluido.")


if __name__ == "__main__":
    main()
