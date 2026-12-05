# Piloto do tamanho de bloco de schedule(dynamic, C)

| Versao | Entrada | Threads | C | Mediana (s) | Min (s) | Max (s) |
|---|---|---|---|---|---|---|
| omp | grande | 8 | static (inicial) | 0,013928 | 0,013849 | 0,014068 |
| omp_rev_c1024 | grande | 8 | 1024 | 0,011250 | 0,011162 | 0,011389 |
| omp_rev_c16384 | grande | 8 | 16384 | 0,011382 | 0,011007 | 0,012277 |
| omp_rev_c262144 | grande | 8 | 262144 | 0,012067 | 0,011998 | 0,012363 |
| omp_rev_c4096 | grande | 8 | 4096 | 0,011210 | 0,011073 | 0,011314 |
| omp_rev_c65536 | grande | 8 | 65536 | 0,011151 | 0,011103 | 0,011508 |

- Experimento exploratorio para fixar C antes da comparacao oficial.
- 1 aquecimento descartado + 5 repeticoes por configuracao.
