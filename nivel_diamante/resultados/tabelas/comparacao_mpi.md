# Comparacao controlada: OpenMPI inicial x OpenMPI revisada

| Entrada (registros) | Processos | Versao | Mediana (s) | Min (s) | Max (s) | CV | Speedup | Eficiencia | Variacao vs inicial |
|---|---|---|---|---|---|---|---|---|---|
| grande (10.000.000) | 1 | Sequencial | 0,074339 | 0,074163 | 0,083342 | 5,4% | 1,00 | 100,0% | - |
| grande (10.000.000) | 2 | OpenMPI inicial | 0,067027 | 0,065952 | 0,068830 | 1,7% | 1,11 | 55,5% | - |
| grande (10.000.000) | 2 | OpenMPI revisada | 0,045193 | 0,044957 | 0,054744 | 9,5% | 1,64 | 82,2% | -32,6% |
| grande (10.000.000) | 4 | OpenMPI inicial | 0,065146 | 0,059151 | 0,066816 | 4,8% | 1,14 | 28,5% | - |
| grande (10.000.000) | 4 | OpenMPI revisada | 0,032398 | 0,028914 | 0,033524 | 6,4% | 2,29 | 57,4% | -50,3% |

- Execucoes intercaladas na mesma sessao (1 aquecimento descartado + 5 repeticoes medidas por configuracao).
- Ts = mediana da versao sequencial medida na mesma sessao.
- CV = (desvio-padrao / mediana) x 100%.
- Variacao = (T_revisada / T_inicial - 1) x 100%; valores negativos indicam reducao de tempo (ganho).
