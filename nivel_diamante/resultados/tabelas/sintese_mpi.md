# Tabela 2 - Sintese experimental: sequencial x OpenMPI inicial

| Versao | Entrada (registros) | Processos | Mediana (s) | Min (s) | Max (s) | CV | Speedup | Eficiencia |
|---|---|---|---|---|---|---|---|---|
| Sequencial | pequeno (10.000) | 1 | 0,000074 | 0,000074 | 0,000087 | 7,9% | 1,00 | 100,0% |
| OpenMPI inicial | pequeno (10.000) | 1 | 0,000081 | 0,000080 | 0,000097 | 9,1% | 0,91 | 91,4% |
| OpenMPI inicial | pequeno (10.000) | 2 | 0,000085 | 0,000084 | 0,000088 | 2,0% | 0,87 | 43,5% |
| OpenMPI inicial | pequeno (10.000) | 4 | 0,000096 | 0,000093 | 0,000099 | 2,4% | 0,77 | 19,3% |
| OpenMPI inicial | pequeno (10.000) | 8 | 0,000143 | 0,000140 | 0,000229 | 26,7% | 0,52 | 6,5% |
| Sequencial | medio (1.000.000) | 1 | 0,007412 | 0,007339 | 0,007451 | 0,6% | 1,00 | 100,0% |
| OpenMPI inicial | medio (1.000.000) | 1 | 0,007913 | 0,007827 | 0,008123 | 1,4% | 0,94 | 93,7% |
| OpenMPI inicial | medio (1.000.000) | 2 | 0,006716 | 0,006586 | 0,006837 | 1,3% | 1,10 | 55,2% |
| OpenMPI inicial | medio (1.000.000) | 4 | 0,006197 | 0,005995 | 0,006872 | 5,7% | 1,20 | 29,9% |
| OpenMPI inicial | medio (1.000.000) | 8 | 0,007122 | 0,007021 | 0,007998 | 6,0% | 1,04 | 13,0% |
| Sequencial | grande (10.000.000) | 1 | 0,074774 | 0,074133 | 0,090057 | 9,2% | 1,00 | 100,0% |
| OpenMPI inicial | grande (10.000.000) | 1 | 0,079163 | 0,078741 | 0,081923 | 1,6% | 0,94 | 94,5% |
| OpenMPI inicial | grande (10.000.000) | 2 | 0,071784 | 0,070585 | 0,095534 | 14,8% | 1,04 | 52,1% |
| OpenMPI inicial | grande (10.000.000) | 4 | 0,062936 | 0,062551 | 0,097471 | 23,9% | 1,19 | 29,7% |
| OpenMPI inicial | grande (10.000.000) | 8 | 0,080710 | 0,071542 | 0,112175 | 20,2% | 0,93 | 11,6% |

- Mediana de 5 repeticoes medidas (1 execucao de aquecimento descartada).
- Speedup S(p) = Ts/Tp, com Ts = mediana da versao sequencial na mesma entrada e ambiente.
- Eficiencia E(p) = (S(p)/p) x 100%.
- Para p <= nucleos fisicos, mpirun executa com mapeamento padrao por nucleo fisico; acima disso, usa-se --use-hwthread-cpus (ver ambiente.txt).
