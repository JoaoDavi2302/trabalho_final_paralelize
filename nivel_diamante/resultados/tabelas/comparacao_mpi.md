# Comparacao controlada: OpenMPI inicial x OpenMPI revisada

| Entrada (registros) | Processos | Versao | Mediana (s) | Min (s) | Max (s) | CV | Speedup | Eficiencia | Variacao vs inicial |
|---|---|---|---|---|---|---|---|---|---|
| grande (10.000.000) | 1 | Sequencial | 0,106715 | 0,104115 | 0,119678 | 5,8% | 1,00 | 100,0% | - |
| grande (10.000.000) | 2 | OpenMPI inicial | 0,100792 | 0,095518 | 0,120345 | 11,8% | 1,06 | 52,9% | - |
| grande (10.000.000) | 2 | OpenMPI revisada | 0,072209 | 0,069606 | 0,077099 | 4,0% | 1,48 | 73,9% | -28,4% |
| grande (10.000.000) | 4 | OpenMPI inicial | 0,094916 | 0,091831 | 0,100768 | 3,9% | 1,12 | 28,1% | - |
| grande (10.000.000) | 4 | OpenMPI revisada | 0,054019 | 0,052356 | 0,056819 | 3,2% | 1,98 | 49,4% | -43,1% |

- Execucoes intercaladas na mesma sessao (1 aquecimento descartado + 5 repeticoes medidas por configuracao).
- Ts = mediana da versao sequencial medida na mesma sessao.
- CV = (desvio-padrao / mediana) x 100%.
- Variacao = (T_revisada / T_inicial - 1) x 100%; valores negativos indicam reducao de tempo (ganho).
