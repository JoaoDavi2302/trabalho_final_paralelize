# Diagnostico por fase (breakdown) - OpenMPI inicial em grande.csv (10.000.000 registros)

| Processos | T_prep_alloc (max) | T_scatterv (max) | T_processa (min) | T_processa (max) | T_reduce (max) | T_total (max) | Desbalanco max/min (diff) |
|---|---|---|---|---|---|---|---|
| 2 | 0,000021 (0,03%) | 0,026578 (39,93%) | 0,039909 (59,96%) | 0,040221 (60,43%) | 0,000269 (0,40%) | 0,066557 | 1,008x (0,000312 s) |
| 4 | 0,000029 (0,04%) | 0,044215 (62,16%) | 0,019938 (28,03%) | 0,024625 (34,62%) | 0,033619 (47,27%) | 0,071126 | 1,235x (0,004687 s) |
| 8 | 0,000035 (0,05%) | 0,057592 (79,53%) | 0,010714 (14,80%) | 0,014643 (20,22%) | 0,054158 (74,79%) | 0,072413 | 1,367x (0,003929 s) |

- Medianas de 5 repeticoes medidas (1 aquecimento descartado); percentuais relativos a mediana de T_total.
- Os maximos de cada fase podem ocorrer em ranks distintos, logo a soma das porcentagens pode exceder 100%.
