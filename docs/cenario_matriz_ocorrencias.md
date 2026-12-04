# Cenário: matriz de ocorrências de entregas

**Tema:** Desempenho de entregas (prazos, volumes e ocorrências logísticas; sem otimização de rotas)
**Projeto:** Paralelize! — Projeto Final Integrador, Nível Bronze (OpenMP)

---

## 1. Contexto

Empresas de logística acompanham diariamente milhares de entregas. Cada entrega tem um prazo contratado, um volume e um status ao longo do seu ciclo: em estoque, em translado, entregue, avariada, extraviada, recusada ou com endereço inválido.

## 2. Necessidade

A gestão precisa saber **quais tipos de ocorrência se concentram em quais regiões e quanto custam**, para negociar SLAs com transportadoras e priorizar ações corretivas por região.

## 3. Problema

Consolidar um grande número de registros de entrega numa **matriz tipo de ocorrência × região**, com contagem, dias de atraso acumulados e custo total em cada célula.

O tipo de ocorrência **não vem pronto** no registro: ele é derivado, registro a registro, a partir do status, das tentativas de entrega e do atraso, seguindo regras com ordem de precedência.

## 4. Entrada

Um conjunto de N registros de entrega. Cada registro contém:

| Campo | Tipo | Domínio | Descrição |
|---|---|---|---|
| `id` | inteiro | 0..N-1 | Identificador sintético da entrega |
| `regiao` | inteiro | 0..4 | 0 = N, 1 = NE, 2 = CO, 3 = SE, 4 = S |
| `volume_kg` | inteiro | 1..50 | Volume da encomenda |
| `prazo_dias` | inteiro | 1..15 | Prazo contratado, em dias |
| `dias` | inteiro | ≥ 0 | Dias corridos desde a postagem até a entrega ou, se a entrega ainda está aberta, até a data de referência do relatório |
| `tentativas` | inteiro | 0..5 | Número de tentativas de entrega já realizadas |
| `status` | inteiro | 0..6 | Estado da entrega (tabela abaixo) |

### Status

| Código | Status | Significado |
|---|---|---|
| 0 | EM_ESTOQUE | Aguardando despacho no centro de distribuição |
| 1 | EM_TRANSLADO | Em transporte, com `tentativas` de entrega feitas |
| 2 | ENTREGUE | Concluída |
| 3 | AVARIADA | Entregue ou apurada com dano |
| 4 | EXTRAVIADA | Perdida |
| 5 | RECUSADA | Destinatário recusou |
| 6 | ENDERECO_INVALIDO | Destino não localizado |

Os dados são **sintéticos e reproduzíveis** (gerador com semente fixa), sem dados pessoais.

## 5. Saída

Um arquivo **CSV com cabeçalho e 30 linhas** (6 tipos × 5 regiões), sempre na mesma ordem (tipo, depois região), incluindo as células zeradas:

```
tipo,regiao,contagem,soma_atraso,custo_reais
SEM_OCORRENCIA,N,...
SEM_OCORRENCIA,NE,...
...
ENDERECO_INVALIDO,S,...
```

| Coluna | Significado |
|---|---|
| `tipo` | Nome do tipo de ocorrência |
| `regiao` | N, NE, CO, SE ou S |
| `contagem` | Número de entregas na célula |
| `soma_atraso` | Soma dos dias de atraso das entregas da célula |
| `custo_reais` | Custo total da célula, em reais (inteiro) |

Todos os valores são **inteiros**, então a comparação entre versões é por **igualdade exata** (sem tolerância de ponto flutuante). A média de atraso de uma célula, se necessária, é calculada só no final: `soma_atraso / contagem`.

## 6. Como vamos resolver

### 6.1 Operação principal (para cada registro)

1. **Classificar** o tipo de ocorrência.
2. **Calcular o atraso:** `atraso = max(0, dias - prazo_dias)`.
3. **Calcular o custo** em reais.
4. **Acumular** `contagem`, `soma_atraso` e `custo_reais` na célula `[tipo][regiao]`.

### 6.2 Tipos de ocorrência (6)

| Código | Tipo |
|---|---|
| 0 | SEM_OCORRENCIA |
| 1 | ATRASO |
| 2 | AVARIA |
| 3 | EXTRAVIO |
| 4 | RECUSA_AUSENTE |
| 5 | ENDERECO_INVALIDO |

Uma entrega aberta (em estoque ou em translado) e dentro do prazo **não é ocorrência**, então cai em SEM_OCORRENCIA.

### 6.3 Regras de classificação (em ordem de precedência)

Um registro pode cumprir várias condições. A ordem é fixa e igual em todas as versões do programa; vale a primeira regra satisfeita.

| Ordem | Condição | Tipo |
|---|---|---|
| 1 | `status == EXTRAVIADA` | EXTRAVIO |
| 2 | `status == AVARIADA` | AVARIA |
| 3 | `status == ENDERECO_INVALIDO` | ENDERECO_INVALIDO |
| 4 | `status == RECUSADA` **ou** (`status == EM_TRANSLADO` e `tentativas >= 3`) | RECUSA_AUSENTE |
| 5 | `dias > prazo_dias` (qualquer outro status) | ATRASO |
| 6 | nenhuma das anteriores | SEM_OCORRENCIA |

### 6.4 Como cada status é tratado

| Status | Pode virar | Observação |
|---|---|---|
| EM_ESTOQUE | ATRASO, SEM_OCORRENCIA | Atraso em aberto se `dias > prazo_dias` |
| EM_TRANSLADO | RECUSA_AUSENTE, ATRASO, SEM_OCORRENCIA | 3 ou mais tentativas sem sucesso viram recusa/ausente |
| ENTREGUE | ATRASO, SEM_OCORRENCIA | Atraso se entregue após o prazo |
| AVARIADA | AVARIA | Atraso, se houver, soma na célula de AVARIA |
| EXTRAVIADA | EXTRAVIO | |
| RECUSADA | RECUSA_AUSENTE | |
| ENDERECO_INVALIDO | ENDERECO_INVALIDO | |

### 6.5 Fórmula do custo (inteiro, em reais)

```
custo = FIXO[tipo] + POR_KG[tipo] * volume_kg + POR_DIA[tipo] * atraso
```

| Tipo | FIXO | POR_KG | POR_DIA |
|---|---|---|---|
| SEM_OCORRENCIA | 0 | 0 | 0 |
| ATRASO | 5 | 0 | 3 |
| AVARIA | 30 | 4 | 0 |
| EXTRAVIO | 50 | 8 | 0 |
| RECUSA_AUSENTE | 25 | 1 | 0 |
| ENDERECO_INVALIDO | 15 | 0 | 0 |

O atraso é contado em `soma_atraso` em **todos** os tipos, mas só o tipo ATRASO o usa no custo (`POR_DIA`).

### 6.6 Pseudocódigo (versão sequencial)

```
M[6][5] = {contagem: 0, soma_atraso: 0, custo_reais: 0}     // int64

para cada registro r em entradas:
    t      = classifica(r.status, r.tentativas, r.prazo_dias, r.dias)
    atraso = max(0, r.dias - r.prazo_dias)
    custo  = FIXO[t] + POR_KG[t] * r.volume_kg + POR_DIA[t] * atraso
    M[t][r.regiao].contagem    += 1
    M[t][r.regiao].soma_atraso += atraso
    M[t][r.regiao].custo_reais += custo

escreve_csv(M)
```

### 6.7 Exemplos (verificados em Python)

| Caso | Vol. | Prazo | Dias | Tent. | Status | Tipo | Atraso | Custo |
|---|---|---|---|---|---|---|---|---|
| Entregue com atraso | 12 | 5 | 8 | 1 | ENTREGUE | ATRASO | 3 | 14 |
| Em translado, já atrasada | 6 | 5 | 7 | 1 | EM_TRANSLADO | ATRASO | 2 | 11 |
| Em estoque, dentro do prazo | 9 | 6 | 2 | 0 | EM_ESTOQUE | SEM_OCORRENCIA | 0 | 0 |
| Em estoque, já atrasada | 9 | 4 | 6 | 0 | EM_ESTOQUE | ATRASO | 2 | 11 |
| Translado, 3 tentativas | 8 | 5 | 4 | 3 | EM_TRANSLADO | RECUSA_AUSENTE | 0 | 33 |
| Avariada com atraso | 10 | 4 | 6 | 1 | AVARIA | AVARIA | 2 | 70 |
| Extraviada | 20 | 6 | 9 | 2 | EXTRAVIADA | EXTRAVIO | 3 | 210 |
| Endereço inválido | 5 | 3 | 3 | 1 | ENDERECO_INVALIDO | ENDERECO_INVALIDO | 0 | 15 |
| Entregue no prazo | 7 | 5 | 5 | 1 | ENTREGUE | SEM_OCORRENCIA | 0 | 0 |

### 6.8 Cuidados de implementação

- **Tipos de 64 bits** (`int64_t`) para `contagem`, `soma_atraso` e `custo_reais`. No pior caso um registro custa R$ 450 (extravio de 50 kg: 50 + 8×50), e com 10⁷ registros o total máximo é R$ 4,5 bilhões, que excede o limite de 32 bits (cerca de 2,1 bilhões) e cabe em `int64_t`.
- **Nada de média parcial:** guardar soma e contagem, e dividir só no final.
- **Invariante de conferência:** a soma de `contagem` das 30 células deve ser igual a N.

## 7. Relação com a paralelização (prévia para o PCAM)

- **Unidade de trabalho:** cada registro (ou bloco de registros) é independente dos demais.
- **Dados compartilhados:** o vetor de registros, somente leitura.
- **Dados privados:** a matriz local de cada thread.
- **Dados combinados:** a matriz final, soma das matrizes locais.
- **Condição de corrida:** todas as threads disputam as mesmas 30 células; evitada com acumuladores privados e combinação final (`reduction` sobre array ou região `critical`).

## 8. Dados (a definir)

- Estrutura do registro e tamanho em memória
- Gerador com semente e gerador pseudoaleatório próprio
- Distribuição de status, tentativas e dias, com coerência entre os campos
- Os três tamanhos de entrada (pequeno, médio, grande) e a justificativa
- Caso pequeno com resposta conhecida, calculado à mão, para validação
