# OpenMPI com 1 processo x referencia sequencial

| Versao | Entrada | Mediana seq (s) | Mediana MPI 1 proc (s) | T_mpi1 / T_seq | Sobrecusto |
|---|---|---|---|---|---|
| OpenMPI inicial | pequeno | 0,000074 | 0,000081 | 1,095 | 9,5% |
| OpenMPI inicial | medio | 0,007412 | 0,007913 | 1,068 | 6,8% |
| OpenMPI inicial | grande | 0,074774 | 0,079163 | 1,059 | 5,9% |

- Sobrecusto = (T_mpi1 / T_seq - 1) x 100%. Valores > 0 indicam custo do runtime/coletivas MPI.
