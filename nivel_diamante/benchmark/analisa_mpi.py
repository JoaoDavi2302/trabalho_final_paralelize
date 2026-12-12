#!/usr/bin/env python3
"""Analise dos benchmarks do Nivel Diamante (OpenMPI).

Le o CSV bruto gerado por benchmark_mpi.sh (Tabela 1), descarta as execucoes
de aquecimento, calcula mediana, speedup S(p) = Ts/Tp e eficiencia
E(p) = (S(p)/p) * 100%, e gera as tabelas de sintese (CSV e Markdown) usando
apenas a biblioteca padrao do Python.

Uso (na raiz do repositorio):
  python3 nivel_diamante/benchmark/analisa_mpi.py
  python3 nivel_diamante/benchmark/analisa_mpi.py principal
  python3 nivel_diamante/benchmark/analisa_mpi.py comparacao
  python3 nivel_diamante/benchmark/analisa_mpi.py comparacao --bruto nivel_diamante/resultados/brutos/comparacao_mpi.csv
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
    "mpi": "OpenMPI inicial",
    "mpi_rev": "OpenMPI revisada",
}


def le_bruto(caminho):
    """Le o CSV bruto. Devolve (medidas, falhas, total_linhas); medidas exclui aquecimento."""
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


def principal(args):
    bruto = Path(args.bruto or BRUTOS / "principal_mpi.csv")
    medidas, falhas, total = le_bruto(bruto)

    if falhas:
        print(
            f"ATENCAO: {len(falhas)} execucoes com validacao FALHOU em {bruto}",
            file=sys.stderr,
        )
        for f in falhas[:10]:
            print("   ", f, file=sys.stderr)
    else:
        print(f"  validacao: todas as {total} execucoes OK em {bruto.name}")

    grupos, regs = agrega(medidas)
    entradas = ordena_entradas({k[1] for k in grupos})
    versoes_par = sorted({k[0] for k in grupos if k[0] != "seq"})

    # Tabela 2 - sintese experimental
    cab = [
        "versao",
        "entrada",
        "registros",
        "processos",
        "n",
        "mediana_s",
        "minimo_s",
        "maximo_s",
        "desvio_s",
        "speedup",
        "eficiencia_pct",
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
                linhas.append(
                    [
                        v,
                        e,
                        regs[e],
                        p,
                        r["n"],
                        f"{r['mediana']:.6f}",
                        f"{r['minimo']:.6f}",
                        f"{r['maximo']:.6f}",
                        f"{r['desvio']:.6f}",
                        f"{s:.4f}",
                        f"{ef * 100:.2f}",
                    ]
                )
                linhas_md.append(
                    [
                        nome_versao(v),
                        f"{e} ({regs[e]:,})".replace(",", "."),
                        p,
                        br(r["mediana"]),
                        br(r["minimo"]),
                        br(r["maximo"]),
                        br(s, 2),
                        br(ef * 100, 1) + "%",
                    ]
                )
                if r["cv_pct"] >= 5.0 or r["amp_pct"] >= 15.0:
                    alertas_var.append((v, e, p, r))

    grava_csv(TABELAS / "sintese_mpi.csv", cab, linhas)
    grava_md(
        TABELAS / "sintese_mpi.md",
        "Tabela 2 - Sintese experimental: sequencial x OpenMPI inicial",
        [
            "Versao",
            "Entrada (registros)",
            "Processos",
            "Mediana (s)",
            "Min (s)",
            "Max (s)",
            "Speedup",
            "Eficiencia",
        ],
        linhas_md,
        [
            "Mediana de 5 repeticoes medidas (1 execucao de aquecimento descartada).",
            "Speedup S(p) = Ts/Tp, com Ts = mediana da versao sequencial na mesma entrada e ambiente.",
            "Eficiencia E(p) = (S(p)/p) x 100%.",
            "Para p em {1, 2, 4}, mpirun executou com mapeamento padrao por nucleo fisico (4 nucleos fisicos); para p = 8, usou-se --use-hwthread-cpus (8 threads logicas via SMT sobre 4 nucleos fisicos).",
        ],
    )

    # OpenMPI com 1 processo x sequencial
    cab1 = [
        "versao",
        "entrada",
        "registros",
        "mediana_seq_s",
        "mediana_mpi1_s",
        "razao_mpi1_seq",
        "sobrecusto_pct",
    ]
    l1, l1md = [], []
    for v in versoes_par:
        for e in entradas:
            if (v, e, 1) not in metr:
                continue
            ts = metr[("seq", e, 1)][0]
            t1 = metr[(v, e, 1)][0]
            razao = t1 / ts
            l1.append(
                [
                    v,
                    e,
                    regs[e],
                    f"{ts:.6f}",
                    f"{t1:.6f}",
                    f"{razao:.4f}",
                    f"{(razao - 1) * 100:.2f}",
                ]
            )
            l1md.append(
                [
                    nome_versao(v),
                    e,
                    br(ts),
                    br(t1),
                    br(razao, 3),
                    br((razao - 1) * 100, 1) + "%",
                ]
            )

    grava_csv(TABELAS / "mpi1_vs_seq.csv", cab1, l1)
    grava_md(
        TABELAS / "mpi1_vs_seq.md",
        "OpenMPI com 1 processo x referencia sequencial",
        [
            "Versao",
            "Entrada",
            "Mediana seq (s)",
            "Mediana MPI 1 proc (s)",
            "T_mpi1 / T_seq",
            "Sobrecusto",
        ],
        l1md,
        [
            "Sobrecusto = (T_mpi1 / T_seq - 1) x 100%. Valores > 0 indicam custo do runtime/coletivas MPI (MPI_Barrier, MPI_Bcast, alocacao de metadados, MPI_Scatterv com MPI_IN_PLACE e MPI_Reduce).",
        ],
    )

    if alertas_var:
        print("\n  [ALERTA DE VARIABILIDADE] Configuracoes com CV >= 5% ou amplitude >= 15%:")
        for v, e, p, r in alertas_var:
            print(
                f"    - {v} {e} p={p}: mediana={r['mediana']:.6f}s, "
                f"min={r['minimo']:.6f}s, max={r['maximo']:.6f}s, "
                f"desvio={r['desvio']:.6f}s (CV={r['cv_pct']:.1f}%, amp={r['amp_pct']:.1f}%)"
            )
    else:
        print("\n  variabilidade: todas as configuracoes com CV < 5% e amplitude < 15%")


def comparacao(args):
    bruto = Path(args.bruto or BRUTOS / "comparacao_mpi.csv")
    medidas, falhas, total = le_bruto(bruto)

    if falhas:
        print(
            f"ATENCAO: {len(falhas)} execucoes com validacao FALHOU em {bruto}",
            file=sys.stderr,
        )
        for f in falhas[:10]:
            print("   ", f, file=sys.stderr)
    else:
        print(f"  validacao: todas as {total} execucoes OK em {bruto.name}")

    grupos, regs = agrega(medidas)
    entradas = ordena_entradas({k[1] for k in grupos})

    cab = [
        "entrada",
        "registros",
        "processos",
        "versao",
        "n",
        "mediana_s",
        "minimo_s",
        "maximo_s",
        "desvio_s",
        "cv_pct",
        "speedup",
        "eficiencia_pct",
        "variacao_vs_inicial_pct",
    ]
    linhas, linhas_md = [], []

    for e in entradas:
        rs = resumo(grupos[("seq", e, 1)])
        ts = rs["mediana"]
        linhas.append(
            [
                e,
                regs[e],
                1,
                "seq",
                rs["n"],
                f"{rs['mediana']:.6f}",
                f"{rs['minimo']:.6f}",
                f"{rs['maximo']:.6f}",
                f"{rs['desvio']:.6f}",
                f"{rs['cv_pct']:.2f}",
                "1.0000",
                "100.00",
                "",
            ]
        )
        linhas_md.append(
            [
                f"{e} ({regs[e]:,})".replace(",", "."),
                1,
                nome_versao("seq"),
                br(rs["mediana"]),
                br(rs["minimo"]),
                br(rs["maximo"]),
                br(rs["cv_pct"], 1) + "%",
                "1,00",
                "100,0%",
                "-",
            ]
        )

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
                linhas.append(
                    [
                        e,
                        regs[e],
                        p,
                        v,
                        r["n"],
                        f"{r['mediana']:.6f}",
                        f"{r['minimo']:.6f}",
                        f"{r['maximo']:.6f}",
                        f"{r['desvio']:.6f}",
                        f"{r['cv_pct']:.2f}",
                        f"{s:.4f}",
                        f"{ef:.2f}",
                        "" if v == "mpi" else f"{var:.2f}",
                    ]
                )
                linhas_md.append(
                    [
                        f"{e} ({regs[e]:,})".replace(",", "."),
                        p,
                        nome_versao(v),
                        br(r["mediana"]),
                        br(r["minimo"]),
                        br(r["maximo"]),
                        br(r["cv_pct"], 1) + "%",
                        br(s, 2),
                        br(ef, 1) + "%",
                        "-" if v == "mpi" else f"{'+' if var > 0 else ''}{br(var, 1)}%",
                    ]
                )

    grava_csv(TABELAS / "comparacao_mpi.csv", cab, linhas)
    grava_md(
        TABELAS / "comparacao_mpi.md",
        "Comparacao controlada: OpenMPI inicial x OpenMPI revisada",
        [
            "Entrada (registros)",
            "Processos",
            "Versao",
            "Mediana (s)",
            "Min (s)",
            "Max (s)",
            "CV",
            "Speedup",
            "Eficiencia",
            "Variacao vs inicial",
        ],
        linhas_md,
        [
            "Execucoes intercaladas na mesma sessao (1 aquecimento descartado + 5 repeticoes medidas por configuracao).",
            "Ts = mediana da versao sequencial medida na mesma sessao.",
            "CV = (desvio-padrao / mediana) x 100%.",
            "Variacao = (T_revisada / T_inicial - 1) x 100%; valores negativos indicam reducao de tempo (ganho).",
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
        choices=["principal", "comparacao"],
        help="Modo de analise: principal (padrao) ou comparacao",
    )
    ap.add_argument(
        "--bruto",
        help="CSV bruto (padrao: principal_mpi.csv ou comparacao_mpi.csv)",
    )
    args = ap.parse_args()
    {"principal": principal, "comparacao": comparacao}[args.modo](args)


if __name__ == "__main__":
    main()
