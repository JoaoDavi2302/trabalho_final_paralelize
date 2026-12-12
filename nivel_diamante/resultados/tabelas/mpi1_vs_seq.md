# OpenMPI com 1 processo x referencia sequencial

| Versao | Entrada | Mediana seq (s) | Mediana MPI 1 proc (s) | T_mpi1 / T_seq | Sobrecusto |
|---|---|---|---|---|---|
| OpenMPI inicial | pequeno | 0,000098 | 0,000107 | 1,092 | 9,2% |
| OpenMPI inicial | medio | 0,011041 | 0,011422 | 1,035 | 3,5% |
| OpenMPI inicial | grande | 0,108354 | 0,108767 | 1,004 | 0,4% |

- Sobrecusto = (T_mpi1 / T_seq - 1) x 100%. Valores > 0 indicam custo do runtime/coletivas MPI (MPI_Barrier, MPI_Bcast, alocacao de metadados, MPI_Scatterv com MPI_IN_PLACE e MPI_Reduce).
