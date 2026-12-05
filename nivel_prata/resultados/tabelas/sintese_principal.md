# Tabela 2 - Sintese experimental: sequencial x OpenMP inicial

| Versao | Entrada (registros) | Threads | Mediana (s) | Min (s) | Max (s) | Speedup | Eficiencia |
|---|---|---|---|---|---|---|---|
| Sequencial | pequeno (10.000) | 1 | 0,000077 | 0,000077 | 0,000078 | 1,00 | 100,0% |
| OpenMP inicial | pequeno (10.000) | 1 | 0,000084 | 0,000083 | 0,000088 | 0,92 | 91,7% |
| OpenMP inicial | pequeno (10.000) | 2 | 0,000090 | 0,000086 | 0,000098 | 0,86 | 42,8% |
| OpenMP inicial | pequeno (10.000) | 4 | 0,000101 | 0,000093 | 0,000104 | 0,76 | 19,1% |
| OpenMP inicial | pequeno (10.000) | 8 | 0,000167 | 0,000154 | 0,000204 | 0,46 | 5,8% |
| Sequencial | medio (1.000.000) | 1 | 0,007783 | 0,007552 | 0,008158 | 1,00 | 100,0% |
| OpenMP inicial | medio (1.000.000) | 1 | 0,008053 | 0,007980 | 0,008095 | 0,97 | 96,6% |
| OpenMP inicial | medio (1.000.000) | 2 | 0,004384 | 0,004260 | 0,004488 | 1,78 | 88,8% |
| OpenMP inicial | medio (1.000.000) | 4 | 0,002439 | 0,002396 | 0,002720 | 3,19 | 79,8% |
| OpenMP inicial | medio (1.000.000) | 8 | 0,001793 | 0,001734 | 0,002269 | 4,34 | 54,3% |
| Sequencial | grande (10.000.000) | 1 | 0,077941 | 0,077313 | 0,080099 | 1,00 | 100,0% |
| OpenMP inicial | grande (10.000.000) | 1 | 0,079913 | 0,079671 | 0,080114 | 0,98 | 97,5% |
| OpenMP inicial | grande (10.000.000) | 2 | 0,040619 | 0,040496 | 0,041634 | 1,92 | 95,9% |
| OpenMP inicial | grande (10.000.000) | 4 | 0,020901 | 0,020536 | 0,020937 | 3,73 | 93,2% |
| OpenMP inicial | grande (10.000.000) | 8 | 0,014014 | 0,013970 | 0,014212 | 5,56 | 69,5% |

- Mediana de 5 repeticoes medidas (1 aquecimento descartado).
- Speedup S(p) = Ts/Tp, com Ts = mediana da sequencial na mesma entrada.
- Eficiencia E(p) = S(p)/p.
