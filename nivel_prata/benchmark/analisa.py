#!/usr/bin/env python3
"""Analise dos benchmarks do Nivel Prata.

Le os CSVs brutos gerados por benchmark.sh (Tabela 1), descarta as execucoes
de aquecimento, calcula mediana, speedup S(p) = Ts/Tp e eficiencia
E(p) = S(p)/p, e gera tabelas (CSV e Markdown) e graficos.

Uso (na raiz do repositorio, com o venv do Prata):
  nivel_prata/.venv/bin/python nivel_prata/benchmark/analisa.py principal
  nivel_prata/.venv/bin/python nivel_prata/benchmark/analisa.py piloto
  nivel_prata/.venv/bin/python nivel_prata/benchmark/analisa.py comparacao
"""

import argparse
import csv
import os
import re
import statistics
import sys
from collections import defaultdict
from pathlib import Path

os.environ.setdefault("MPLCONFIGDIR", "/tmp/mplconfig")
import matplotlib  # noqa: E402

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

RAIZ = Path(__file__).resolve().parents[2]
RES = RAIZ / "nivel_prata" / "resultados"
BRUTOS = RES / "brutos"
TABELAS = RES / "tabelas"
GRAFICOS = RES / "graficos"

ORDEM_ENTRADAS = ["pequeno", "medio", "grande"]
NOME_VERSAO = {
    "seq": "Sequencial",
    "omp": "OpenMP inicial",
    "omp_rev": "OpenMP revisada",
}

plt.rcParams.update({"figure.dpi": 120, "savefig.dpi": 150, "font.size": 10})


# --------------------------------------------------------------------------
# Leitura e agregacao
# --------------------------------------------------------------------------

def le_bruto(caminho):
    """Le o CSV bruto. Devolve (medidas, falhas); medidas exclui aquecimento."""
    medidas, falhas = [], []
    with open(caminho, newline="") as f:
        for lin in csv.DictReader(f):
            if lin["validacao"] != "OK":
                falhas.append(lin)
            if lin["repeticao"] == "aquecimento":
                continue
            lin["threads"] = int(lin["threads"])
            lin["registros"] = int(lin["registros"])
            lin["tempo_s"] = float(lin["tempo_s"])
            medidas.append(lin)
    return medidas, falhas


def agrega(medidas):
    """Agrupa os tempos por (versao, entrada, threads)."""
    grupos = defaultdict(list)
    regs = {}
    for m in medidas:
        k = (m["versao"], m["entrada"], m["threads"])
        grupos[k].append(m["tempo_s"])
        regs[m["entrada"]] = m["registros"]
    return grupos, regs


def resumo(tempos):
    return {
        "n": len(tempos),
        "mediana": statistics.median(tempos),
        "minimo": min(tempos),
        "maximo": max(tempos),
        "desvio": statistics.stdev(tempos) if len(tempos) > 1 else 0.0,
    }


def ordena_entradas(entradas):
    return sorted(entradas, key=lambda e: (ORDEM_ENTRADAS.index(e)
                                           if e in ORDEM_ENTRADAS else 99, e))


def nome_versao(v):
    return NOME_VERSAO.get(v, v)


# --------------------------------------------------------------------------
# Saida de tabelas
# --------------------------------------------------------------------------

def br(x, casas=6):
    """Numero com virgula decimal (para as tabelas em Markdown)."""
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


def salva(fig, nome):
    GRAFICOS.mkdir(parents=True, exist_ok=True)
    caminho = GRAFICOS / nome
    fig.tight_layout()
    fig.savefig(caminho)
    plt.close(fig)
    print(f"  grafico: {caminho.relative_to(RAIZ)}")


def checa_falhas(falhas, origem):
    if falhas:
        print(f"ATENCAO: {len(falhas)} execucoes com validacao FALHOU em {origem}",
              file=sys.stderr)
        for f in falhas[:10]:
            print("   ", f, file=sys.stderr)
    else:
        print(f"  validacao: todas as execucoes OK em {origem.name}")


# --------------------------------------------------------------------------
# Experimento principal: sequencial x OpenMP inicial
# --------------------------------------------------------------------------

def principal(args):
    bruto = Path(args.bruto or BRUTOS / "principal.csv")
    medidas, falhas = le_bruto(bruto)
    checa_falhas(falhas, bruto)
    grupos, regs = agrega(medidas)
    entradas = ordena_entradas({k[1] for k in grupos})
    versoes_par = sorted({k[0] for k in grupos if k[0] != "seq"})

    # Tabela 2 - sintese
    cab = ["versao", "entrada", "registros", "threads", "n", "mediana_s",
           "minimo_s", "maximo_s", "desvio_s", "speedup", "eficiencia_pct"]
    linhas, linhas_md = [], []
    metr = {}  # (versao, entrada, threads) -> (mediana, S, E)
    for e in entradas:
        ts = statistics.median(grupos[("seq", e, 1)])
        for v in ["seq"] + versoes_par:
            for p in sorted(t for (vv, ee, t) in grupos if vv == v and ee == e):
                r = resumo(grupos[(v, e, p)])
                s = ts / r["mediana"]
                ef = s / p
                metr[(v, e, p)] = (r["mediana"], s, ef)
                linhas.append([v, e, regs[e], p, r["n"], f"{r['mediana']:.6f}",
                               f"{r['minimo']:.6f}", f"{r['maximo']:.6f}",
                               f"{r['desvio']:.6f}", f"{s:.4f}", f"{ef * 100:.2f}"])
                linhas_md.append([nome_versao(v), f"{e} ({regs[e]:,})".replace(",", "."),
                                  p, br(r["mediana"]), br(r["minimo"]), br(r["maximo"]),
                                  br(s, 2), br(ef * 100, 1) + "%"])
    grava_csv(TABELAS / "sintese_principal.csv", cab, linhas)
    grava_md(TABELAS / "sintese_principal.md",
             "Tabela 2 - Sintese experimental: sequencial x OpenMP inicial",
             ["Versao", "Entrada (registros)", "Threads", "Mediana (s)",
              "Min (s)", "Max (s)", "Speedup", "Eficiencia"],
             linhas_md,
             ["Mediana de 5 repeticoes medidas (1 aquecimento descartado).",
              "Speedup S(p) = Ts/Tp, com Ts = mediana da sequencial na mesma entrada.",
              "Eficiencia E(p) = S(p)/p."])

    # OpenMP com 1 thread x sequencial
    cab1 = ["versao", "entrada", "registros", "mediana_seq_s", "mediana_omp1_s",
            "razao_omp1_seq", "sobrecusto_pct"]
    l1, l1md = [], []
    for v in versoes_par:
        for e in entradas:
            if (v, e, 1) not in metr:
                continue
            ts = metr[("seq", e, 1)][0]
            t1 = metr[(v, e, 1)][0]
            razao = t1 / ts
            l1.append([v, e, regs[e], f"{ts:.6f}", f"{t1:.6f}", f"{razao:.4f}",
                       f"{(razao - 1) * 100:.2f}"])
            l1md.append([nome_versao(v), e, br(ts), br(t1), br(razao, 3),
                         br((razao - 1) * 100, 1) + "%"])
    grava_csv(TABELAS / "omp1_vs_seq.csv", cab1, l1)
    grava_md(TABELAS / "omp1_vs_seq.md",
             "OpenMP com 1 thread x referencia sequencial",
             ["Versao", "Entrada", "Mediana seq (s)", "Mediana OMP 1 thread (s)",
              "T_omp1 / T_seq", "Sobrecusto"],
             l1md,
             ["Sobrecusto = (T_omp1 / T_seq - 1) x 100%. Valores > 0 indicam custo "
              "do runtime OpenMP (regiao paralela, matriz local, critical)."])

    for v in versoes_par:
        graficos_principal(v, entradas, grupos, metr)


def graficos_principal(v, entradas, grupos, metr):
    sufixo = "" if v == "omp" else f"_{v}"
    cores = {"pequeno": "tab:blue", "medio": "tab:orange", "grande": "tab:green"}

    # 1. Tempo x threads (um painel por entrada; escalas diferentes)
    fig, axs = plt.subplots(1, len(entradas), figsize=(4.2 * len(entradas), 3.8))
    if len(entradas) == 1:
        axs = [axs]
    for ax, e in zip(axs, entradas):
        ps = sorted(t for (vv, ee, t) in grupos if vv == v and ee == e)
        med = [metr[(v, e, p)][0] * 1e3 for p in ps]
        lo = [med[i] - min(grupos[(v, e, p)]) * 1e3 for i, p in enumerate(ps)]
        hi = [max(grupos[(v, e, p)]) * 1e3 - med[i] for i, p in enumerate(ps)]
        ax.errorbar(ps, med, yerr=[lo, hi], marker="o", capsize=4,
                    color=cores.get(e), label=nome_versao(v))
        ts = metr[("seq", e, 1)][0] * 1e3
        ax.axhline(ts, ls="--", color="gray", label="Sequencial")
        ax.set_title(f"Entrada {e}")
        ax.set_xlabel("Threads")
        ax.set_ylabel("Tempo mediano (ms)")
        ax.set_xticks(ps)
        ax.set_ylim(bottom=0)
        ax.grid(alpha=0.3)
        ax.legend(fontsize=8)
    fig.suptitle(f"Tempo de processamento x threads ({nome_versao(v)}; "
                 "barras = min/max de 5 rep.)")
    salva(fig, f"tempo_vs_threads{sufixo}.png")

    # 2. Speedup x threads
    fig, ax = plt.subplots(figsize=(6, 4.2))
    todos_p = set()
    for e in entradas:
        ps = sorted(t for (vv, ee, t) in grupos if vv == v and ee == e)
        todos_p.update(ps)
        ax.plot(ps, [metr[(v, e, p)][1] for p in ps], marker="o",
                color=cores.get(e), label=f"{e}")
    ps = sorted(todos_p)
    ax.plot(ps, ps, ls="--", color="gray", label="Ideal (S = p)")
    ax.set_xlabel("Threads (p)")
    ax.set_ylabel("Speedup S(p) = Ts / Tp")
    ax.set_title(f"Speedup x threads - {nome_versao(v)}")
    ax.set_xticks(ps)
    ax.set_ylim(bottom=0)
    ax.grid(alpha=0.3)
    ax.legend(title="Entrada")
    salva(fig, f"speedup_vs_threads{sufixo}.png")

    # 3. Eficiencia x threads
    fig, ax = plt.subplots(figsize=(6, 4.2))
    for e in entradas:
        ps = sorted(t for (vv, ee, t) in grupos if vv == v and ee == e)
        ax.plot(ps, [metr[(v, e, p)][2] * 100 for p in ps], marker="o",
                color=cores.get(e), label=f"{e}")
    ax.axhline(100, ls="--", color="gray", label="Ideal (100%)")
    ax.set_xlabel("Threads (p)")
    ax.set_ylabel("Eficiencia E(p) (%)")
    ax.set_title(f"Eficiencia x threads - {nome_versao(v)}")
    ax.set_xticks(ps)
    ax.set_ylim(0, 115)
    ax.grid(alpha=0.3)
    ax.legend(title="Entrada")
    salva(fig, f"eficiencia_vs_threads{sufixo}.png")

    # 4. OpenMP 1 thread x sequencial (tempo relativo)
    fig, ax = plt.subplots(figsize=(6, 4.2))
    es = [e for e in entradas if (v, e, 1) in metr]
    razoes = [metr[(v, e, 1)][0] / metr[("seq", e, 1)][0] for e in es]
    barras = ax.bar(es, razoes, color=[cores.get(e) for e in es])
    ax.axhline(1.0, ls="--", color="gray", label="Sequencial (= 1)")
    for b, r in zip(barras, razoes):
        ax.annotate(f"{r:.3f}", (b.get_x() + b.get_width() / 2, r),
                    ha="center", va="bottom", fontsize=9)
    ax.set_xlabel("Entrada")
    ax.set_ylabel("T(OpenMP, 1 thread) / T(sequencial)")
    ax.set_title(f"{nome_versao(v)} com 1 thread x sequencial")
    ax.set_ylim(0, max(razoes + [1.0]) * 1.2)
    ax.grid(alpha=0.3, axis="y")
    ax.legend()
    salva(fig, f"omp1_vs_seq{sufixo}.png")


# --------------------------------------------------------------------------
# Piloto do tamanho de bloco (chunk) do schedule(dynamic)
# --------------------------------------------------------------------------

def piloto(args):
    bruto = Path(args.bruto or BRUTOS / "piloto_chunk.csv")
    medidas, falhas = le_bruto(bruto)
    checa_falhas(falhas, bruto)
    grupos, regs = agrega(medidas)

    linhas, linhas_md, pontos = [], [], []
    ref = {}
    for (v, e, p), ts in sorted(grupos.items()):
        r = resumo(ts)
        m = re.search(r"_c(\d+)$", v)
        chunk = int(m.group(1)) if m else None
        if chunk is None:
            ref[(v, p)] = r
        else:
            pontos.append((p, chunk, r))
        linhas.append([v, e, p, chunk if chunk else "static", r["n"],
                       f"{r['mediana']:.6f}", f"{r['minimo']:.6f}", f"{r['maximo']:.6f}"])
        linhas_md.append([v, e, p, chunk if chunk else "static (inicial)",
                          br(r["mediana"]), br(r["minimo"]), br(r["maximo"])])
    grava_csv(TABELAS / "piloto_chunk.csv",
              ["versao", "entrada", "threads", "chunk", "n", "mediana_s",
               "minimo_s", "maximo_s"], linhas)
    grava_md(TABELAS / "piloto_chunk.md",
             "Piloto do tamanho de bloco de schedule(dynamic, C)",
             ["Versao", "Entrada", "Threads", "C", "Mediana (s)", "Min (s)", "Max (s)"],
             linhas_md,
             ["Experimento exploratorio para fixar C antes da comparacao oficial.",
              "1 aquecimento descartado + 5 repeticoes por configuracao."])

    fig, ax = plt.subplots(figsize=(6.5, 4.2))
    for p in sorted({pp for pp, _, _ in pontos}):
        pts = sorted((c, r) for pp, c, r in pontos if pp == p)
        cs = [c for c, _ in pts]
        med = [r["mediana"] * 1e3 for _, r in pts]
        lo = [med[i] - r["minimo"] * 1e3 for i, (_, r) in enumerate(pts)]
        hi = [r["maximo"] * 1e3 - med[i] for i, (_, r) in enumerate(pts)]
        ax.errorbar(cs, med, yerr=[lo, hi], marker="o", capsize=4,
                    label=f"dynamic, {p} threads")
        for (v, pr), r in ref.items():
            if pr == p:
                ax.axhline(r["mediana"] * 1e3, ls="--", color="gray",
                           label=f"{nome_versao(v)} (static), {p} threads")
    ax.set_xscale("log", base=2)
    ax.set_xlabel("Tamanho do bloco C (iteracoes, escala log2)")
    ax.set_ylabel("Tempo mediano (ms)")
    ax.set_title("Piloto: tempo x tamanho do bloco (entrada grande)")
    ax.set_ylim(bottom=0)
    ax.grid(alpha=0.3, which="both")
    ax.legend(fontsize=8)
    salva(fig, "piloto_chunk.png")


# --------------------------------------------------------------------------
# Comparacao OpenMP inicial x revisada
# --------------------------------------------------------------------------

def comparacao(args):
    bruto = Path(args.bruto or BRUTOS / "comparacao.csv")
    medidas, falhas = le_bruto(bruto)
    checa_falhas(falhas, bruto)
    grupos, regs = agrega(medidas)
    entradas = ordena_entradas({k[1] for k in grupos})

    cab = ["entrada", "registros", "threads", "versao", "n", "mediana_s",
           "minimo_s", "maximo_s", "desvio_s", "speedup", "eficiencia_pct",
           "variacao_vs_inicial_pct"]
    linhas, linhas_md = [], []
    dados_graf = defaultdict(dict)
    for e in entradas:
        ts = statistics.median(grupos[("seq", e, 1)])
        rs = resumo(grupos[("seq", e, 1)])
        linhas.append([e, regs[e], 1, "seq", rs["n"], f"{rs['mediana']:.6f}",
                       f"{rs['minimo']:.6f}", f"{rs['maximo']:.6f}",
                       f"{rs['desvio']:.6f}", "1.0000", "100.00", ""])
        linhas_md.append([e, 1, nome_versao("seq"), br(ts), br(rs["minimo"]),
                          br(rs["maximo"]), "1,00", "100,0%", "-"])
        for p in sorted({t for (v, ee, t) in grupos if ee == e and v != "seq"}):
            ti = statistics.median(grupos[("omp", e, p)])
            for v in ["omp", "omp_rev"]:
                r = resumo(grupos[(v, e, p)])
                s = ts / r["mediana"]
                var = (r["mediana"] / ti - 1) * 100
                dados_graf[p][v] = (r, s, grupos[(v, e, p)])
                linhas.append([e, regs[e], p, v, r["n"], f"{r['mediana']:.6f}",
                               f"{r['minimo']:.6f}", f"{r['maximo']:.6f}",
                               f"{r['desvio']:.6f}", f"{s:.4f}",
                               f"{s / p * 100:.2f}",
                               "" if v == "omp" else f"{var:.2f}"])
                linhas_md.append([e, p, nome_versao(v), br(r["mediana"]),
                                  br(r["minimo"]), br(r["maximo"]), br(s, 2),
                                  br(s / p * 100, 1) + "%",
                                  "-" if v == "omp" else br(var, 1) + "%"])
    grava_csv(TABELAS / "comparacao.csv", cab, linhas)
    grava_md(TABELAS / "comparacao.md",
             "Comparacao OpenMP inicial x revisada",
             ["Entrada", "Threads", "Versao", "Mediana (s)", "Min (s)", "Max (s)",
              "Speedup", "Eficiencia", "Variacao vs inicial"],
             linhas_md,
             ["Execucoes intercaladas (inicial e revisada alternadas a cada repeticao).",
              "Ts = mediana da sequencial medida na mesma sessao.",
              "Variacao = (T_revisada / T_inicial - 1) x 100%; negativo = mais rapida."])

    # Grafico: barras (mediana) + pontos (repeticoes) por numero de threads
    ps = sorted(dados_graf)
    fig, axs = plt.subplots(1, 2, figsize=(11, 4.2))
    larg = 0.36
    cores = {"omp": "tab:blue", "omp_rev": "tab:red"}
    for i, v in enumerate(["omp", "omp_rev"]):
        xs = [j + (i - 0.5) * larg for j in range(len(ps))]
        med = [dados_graf[p][v][0]["mediana"] * 1e3 for p in ps]
        axs[0].bar(xs, med, larg, color=cores[v], alpha=0.75, label=nome_versao(v))
        for x, p in zip(xs, ps):
            reps = [t * 1e3 for t in dados_graf[p][v][2]]
            axs[0].scatter([x] * len(reps), reps, color="black", s=10, zorder=3)
        for x, m in zip(xs, med):
            axs[0].annotate(f"{m:.2f}", (x, m), ha="center", va="bottom", fontsize=8)
        axs[1].bar(xs, [dados_graf[p][v][1] for p in ps], larg, color=cores[v],
                   alpha=0.75, label=nome_versao(v))
        for x, p in zip(xs, ps):
            s = dados_graf[p][v][1]
            axs[1].annotate(f"{s:.2f}", (x, s), ha="center", va="bottom", fontsize=8)
    for ax in axs:
        ax.set_xticks(range(len(ps)))
        ax.set_xticklabels([f"{p} threads" for p in ps])
        ax.grid(alpha=0.3, axis="y")
        ax.legend()
    axs[0].set_ylabel("Tempo (ms)")
    axs[0].set_title("Tempo: mediana (barra) e repeticoes (pontos)")
    axs[1].set_ylabel("Speedup S(p) = Ts / Tp")
    axs[1].set_title("Speedup em relacao a sequencial")
    for p_i, p in enumerate(ps):
        axs[1].plot([p_i - larg, p_i + larg], [p, p], ls="--", color="gray")
    fig.suptitle(f"OpenMP inicial x revisada - entrada {', '.join(entradas)} "
                 "(tracejado = speedup ideal)")
    salva(fig, "comparacao_inicial_vs_revisada.png")


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("modo", choices=["principal", "piloto", "comparacao"])
    ap.add_argument("--bruto", help="CSV bruto (padrao: resultados/brutos/<modo>.csv)")
    args = ap.parse_args()
    {"principal": principal, "piloto": piloto, "comparacao": comparacao}[args.modo](args)


if __name__ == "__main__":
    main()
