# OpenMP com 1 thread x referencia sequencial

| Versao | Entrada | Mediana seq (s) | Mediana OMP 1 thread (s) | T_omp1 / T_seq | Sobrecusto |
|---|---|---|---|---|---|
| OpenMP inicial | pequeno | 0,000077 | 0,000084 | 1,091 | 9,1% |
| OpenMP inicial | medio | 0,007783 | 0,008053 | 1,035 | 3,5% |
| OpenMP inicial | grande | 0,077941 | 0,079913 | 1,025 | 2,5% |

- Sobrecusto = (T_omp1 / T_seq - 1) x 100%. Valores > 0 indicam custo do runtime OpenMP (regiao paralela, matriz local, critical).
