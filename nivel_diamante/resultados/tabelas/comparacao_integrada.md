# Comparacao integrada: Sequencial x OpenMP revisada (Prata) x OpenMPI revisada (Diamante)

| Entrada (registros) | Recursos | Versao | Mediana (s) | Min (s) | Max (s) | CV | Speedup | Eficiencia | T_mpi_rev / T_omp_rev |
|---|---|---|---|---|---|---|---|---|---|
| pequeno (10.000) | 1 | Sequencial | 0,000074 | 0,000074 | 0,000101 | 15,9% | 1,00 | 100,0% | - |
| pequeno (10.000) | 1 | OpenMP revisada | 0,000079 | 0,000078 | 0,000087 | 4,6% | 0,94 | 93,7% | - |
| pequeno (10.000) | 1 | OpenMPI revisada | 0,000076 | 0,000076 | 0,000088 | 6,9% | 0,97 | 97,4% | 0,96x |
| pequeno (10.000) | 2 | OpenMP revisada | 0,000186 | 0,000165 | 0,000226 | 12,3% | 0,40 | 19,9% | - |
| pequeno (10.000) | 2 | OpenMPI revisada | 0,000084 | 0,000083 | 0,000100 | 8,8% | 0,88 | 44,0% | 0,45x |
| pequeno (10.000) | 4 | OpenMP revisada | 0,000289 | 0,000283 | 0,000355 | 10,7% | 0,26 | 6,4% | - |
| pequeno (10.000) | 4 | OpenMPI revisada | 0,000110 | 0,000097 | 0,000151 | 19,6% | 0,67 | 16,8% | 0,38x |
| pequeno (10.000) | 8 | OpenMP revisada | 0,000513 | 0,000492 | 0,000553 | 4,9% | 0,14 | 1,8% | - |
| pequeno (10.000) | 8 | OpenMPI revisada | 0,000155 | 0,000135 | 0,000176 | 10,9% | 0,48 | 6,0% | 0,30x |
| medio (1.000.000) | 1 | Sequencial | 0,007454 | 0,007384 | 0,007622 | 1,2% | 1,00 | 100,0% | - |
| medio (1.000.000) | 1 | OpenMP revisada | 0,007618 | 0,007613 | 0,007680 | 0,4% | 0,98 | 97,8% | - |
| medio (1.000.000) | 1 | OpenMPI revisada | 0,007458 | 0,007373 | 0,007552 | 0,9% | 1,00 | 99,9% | 0,98x |
| medio (1.000.000) | 2 | OpenMP revisada | 0,004149 | 0,004094 | 0,004267 | 1,9% | 1,80 | 89,8% | - |
| medio (1.000.000) | 2 | OpenMPI revisada | 0,004842 | 0,004797 | 0,005941 | 10,1% | 1,54 | 77,0% | 1,17x |
| medio (1.000.000) | 4 | OpenMP revisada | 0,002435 | 0,002327 | 0,002600 | 4,1% | 3,06 | 76,5% | - |
| medio (1.000.000) | 4 | OpenMPI revisada | 0,004422 | 0,003978 | 0,005043 | 9,7% | 1,69 | 42,1% | 1,82x |
| medio (1.000.000) | 8 | OpenMP revisada | 0,001826 | 0,001590 | 0,002243 | 12,9% | 4,08 | 51,0% | - |
| medio (1.000.000) | 8 | OpenMPI revisada | 0,005101 | 0,004824 | 0,005649 | 6,0% | 1,46 | 18,3% | 2,79x |
| grande (10.000.000) | 1 | Sequencial | 0,074964 | 0,073992 | 0,079177 | 2,8% | 1,00 | 100,0% | - |
| grande (10.000.000) | 1 | OpenMP revisada | 0,076045 | 0,075864 | 0,076837 | 0,5% | 0,99 | 98,6% | - |
| grande (10.000.000) | 1 | OpenMPI revisada | 0,074274 | 0,074223 | 0,080400 | 3,7% | 1,01 | 100,9% | 0,98x |
| grande (10.000.000) | 2 | OpenMP revisada | 0,039105 | 0,038413 | 0,044316 | 6,4% | 1,92 | 95,8% | - |
| grande (10.000.000) | 2 | OpenMPI revisada | 0,044314 | 0,044139 | 0,045882 | 1,6% | 1,69 | 84,6% | 1,13x |
| grande (10.000.000) | 4 | OpenMP revisada | 0,019846 | 0,019687 | 0,022248 | 5,5% | 3,78 | 94,4% | - |
| grande (10.000.000) | 4 | OpenMPI revisada | 0,030509 | 0,029125 | 0,035074 | 8,0% | 2,46 | 61,4% | 1,54x |
| grande (10.000.000) | 8 | OpenMP revisada | 0,011573 | 0,011325 | 0,011895 | 1,8% | 6,48 | 81,0% | - |
| grande (10.000.000) | 8 | OpenMPI revisada | 0,026847 | 0,025773 | 0,028788 | 4,8% | 2,79 | 34,9% | 2,32x |

- Mesma maquina, mesma sessao e flags equivalentes (-O2 -Wall -Wextra -Iinclude; + -fopenmp no OpenMP).
- Mediana de 5 repeticoes medidas (1 aquecimento descartado); Ts = mediana sequencial da mesma sessao.
- Recursos = threads (OpenMP revisada) ou processos (OpenMPI revisada).
- T_mpi_rev / T_omp_rev > 1 indica OpenMP revisada mais rapida; < 1 indica OpenMPI revisada mais rapida.
