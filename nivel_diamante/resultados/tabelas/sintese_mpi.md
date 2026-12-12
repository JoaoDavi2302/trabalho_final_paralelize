# Tabela 2 - Sintese experimental: sequencial x OpenMPI inicial

| Versao | Entrada (registros) | Processos | Mediana (s) | Min (s) | Max (s) | Speedup | Eficiencia |
|---|---|---|---|---|---|---|---|
| Sequencial | pequeno (10.000) | 1 | 0,000098 | 0,000096 | 0,000107 | 1,00 | 100,0% |
| OpenMPI inicial | pequeno (10.000) | 1 | 0,000107 | 0,000103 | 0,000119 | 0,92 | 91,6% |
| OpenMPI inicial | pequeno (10.000) | 2 | 0,000102 | 0,000100 | 0,000159 | 0,96 | 48,0% |
| OpenMPI inicial | pequeno (10.000) | 4 | 0,000105 | 0,000101 | 0,000119 | 0,93 | 23,3% |
| OpenMPI inicial | pequeno (10.000) | 8 | 0,000209 | 0,000201 | 0,000218 | 0,47 | 5,9% |
| Sequencial | medio (1.000.000) | 1 | 0,011041 | 0,010875 | 0,011200 | 1,00 | 100,0% |
| OpenMPI inicial | medio (1.000.000) | 1 | 0,011422 | 0,011240 | 0,011576 | 0,97 | 96,7% |
| OpenMPI inicial | medio (1.000.000) | 2 | 0,009544 | 0,009513 | 0,009772 | 1,16 | 57,8% |
| OpenMPI inicial | medio (1.000.000) | 4 | 0,009010 | 0,008844 | 0,009150 | 1,23 | 30,6% |
| OpenMPI inicial | medio (1.000.000) | 8 | 0,011932 | 0,011693 | 0,011952 | 0,93 | 11,6% |
| Sequencial | grande (10.000.000) | 1 | 0,108354 | 0,102680 | 0,109170 | 1,00 | 100,0% |
| OpenMPI inicial | grande (10.000.000) | 1 | 0,108767 | 0,106473 | 0,111999 | 1,00 | 99,6% |
| OpenMPI inicial | grande (10.000.000) | 2 | 0,136351 | 0,103762 | 0,180397 | 0,79 | 39,7% |
| OpenMPI inicial | grande (10.000.000) | 4 | 0,113193 | 0,109142 | 0,125930 | 0,96 | 23,9% |
| OpenMPI inicial | grande (10.000.000) | 8 | 0,320863 | 0,253749 | 0,531439 | 0,34 | 4,2% |

- Mediana de 5 repeticoes medidas (1 execucao de aquecimento descartada).
- Speedup S(p) = Ts/Tp, com Ts = mediana da versao sequencial na mesma entrada e ambiente.
- Eficiencia E(p) = (S(p)/p) x 100%.
- Para p em {1, 2, 4}, mpirun executou com mapeamento padrao por nucleo fisico (4 nucleos fisicos); para p = 8, usou-se --use-hwthread-cpus (8 threads logicas via SMT sobre 4 nucleos fisicos).
