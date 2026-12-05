# Comparacao OpenMP inicial x revisada

| Entrada | Threads | Versao | Mediana (s) | Min (s) | Max (s) | Speedup | Eficiencia | Variacao vs inicial |
|---|---|---|---|---|---|---|---|---|
| grande | 1 | Sequencial | 0,077496 | 0,077421 | 0,077860 | 1,00 | 100,0% | - |
| grande | 4 | OpenMP inicial | 0,020939 | 0,020471 | 0,021072 | 3,70 | 92,5% | - |
| grande | 4 | OpenMP revisada | 0,018766 | 0,018515 | 0,019142 | 4,13 | 103,2% | -10,4% |
| grande | 8 | OpenMP inicial | 0,014033 | 0,013726 | 0,014294 | 5,52 | 69,0% | - |
| grande | 8 | OpenMP revisada | 0,011407 | 0,011123 | 0,011574 | 6,79 | 84,9% | -18,7% |

- Execucoes intercaladas (inicial e revisada alternadas a cada repeticao).
- Ts = mediana da sequencial medida na mesma sessao.
- Variacao = (T_revisada / T_inicial - 1) x 100%; negativo = mais rapida.
