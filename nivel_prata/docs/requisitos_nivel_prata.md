# Contexto da Tarefa: Projeto Final Integrador — Nível Prata (OpenMP)

Este documento fornece o contexto geral, o escopo da tarefa e as restrições técnicas do **Nível Prata** do *Projeto Final Integrador (Programação Paralela)*. Ele serve como referência de requisitos e protocolo, não como um guia passo a passo de implementação.

---

## 1. Contexto Geral e Requisitos Essenciais do Projeto

O projeto consiste em conceber, implementar e investigar uma aplicação computacional comparando três versões equivalentes do mesmo problema: **sequencial**, **OpenMP** (memória compartilhada) e **OpenMPI** (memória distribuída). O foco é avaliar vantagens e limitações das estratégias de paralelização por meio de evidências reproduzíveis.

### Premissas Obrigatórias (Comuns a Todos os Níveis)
* **Equivalência Funcional:** Entradas, regras de negócio e resultados devem ser equivalentes entre todas as versões (sequencial e paralelas).
* **Carga de Trabalho Real:** A operação principal deve permitir ampliação da carga sem alterar as regras do problema. Tarefas triviais (apenas ler arquivos, contar linhas ou uma soma simples) não são suficientes. **É proibido o uso de atrasos artificiais** (ex.: `sleep`).
* **Dados e Reprodutibilidade:** Utilizar dados públicos ou sintéticos reproduzíveis, sem dados pessoais/privados, APIs externas, serviços pagos ou hardware especializado. Interfaces gráficas são dispensáveis.
* **Tamanhos de Entrada:** O problema deve operar com três tamanhos experimentais distintos (**pequeno**, **médio** e **grande**), compatíveis com o ambiente disponível.
* **Preservação de Versões:** As versões produzidas em níveis anteriores (sequencial e OpenMP inicial do Nível Bronze) devem ser preservadas intactas para validação e comparação.

---

## 2. Escopo da Tarefa: Nível Prata (Experimentação e Otimização com OpenMP)

* **Prazo de entrega:** 07/12/2026, às 23h59.
* **Objetivo:** Investigar como a carga de trabalho e a quantidade de threads afetam o desempenho da solução OpenMP e avaliar uma alteração/otimização fundamentada.

### 2.1. Desafios Obrigatórios
1. **Planejamento experimental:** Identificar ambiente, entradas, configurações e metodologia de medição em conformidade com o Protocolo Experimental (Seção 3 deste documento).
2. **Avaliação de desempenho:** Medir a referência sequencial e a versão OpenMP inicial; calcular **mediana**, **speedup** e **eficiência**. Comparar também a versão OpenMP executada com **1 thread** em relação à referência sequencial.
3. **Análise:** Apresentar tabelas e gráficos, identificando limitações de escalonamento, equilíbrio de carga, sincronização ou gerenciamento de threads.
4. **Proposta de otimização:** Selecionar uma limitação observada nos experimentos e formular uma hipótese para uma alteração pertinente, **sem modificar o trabalho computacional comparado**.
5. **Implementação e revalidação:** Preservar a versão OpenMP inicial, implementar a alteração proposta em uma versão revisada, revalidar a correção e comparar ambas as versões sob as mesmas condições selecionadas.
6. **Discussão:** Explicar ganhos, perdas ou ausência de mudança e selecionar a versão OpenMP que seguirá para a comparação final do projeto. *(Nota: ganho de desempenho não é obrigatório; o rigor da análise é o foco).*

### 2.2. Evidências e Entregáveis
* **Relatório (PDF):** Deve conter metodologia, hipótese, tabelas, gráficos e interpretação dos resultados.
* **Pacote (ZIP):** Deve conter o código da versão OpenMP revisada, os registros de medições brutas e um `README` com os comandos utilizados. *(A versão inicial deve ser preservada, sem necessidade de reenvio caso já entregue no Bronze, mas claramente identificada).*
* **Nomenclatura obrigatória:** `Projeto Final - Nível Prata - Equipe XX` (substituindo `XX` pelo número da equipe, com extensões `.pdf` e `.zip`).

### 2.3. Critérios de Avaliação do Nível
* Cumprimento rigoroso do protocolo experimental.
* Qualidade dos resultados e cálculo correto das métricas.
* Pertinência da alteração proposta e revalidação da correção.
* Interpretação crítica dos dados e justificativa da versão selecionada.

---

## 3. Protocolo Experimental Comum

### 3.1. Validação e Correção
* Identificar claramente versões e entradas utilizadas.
* Comparar a saída esperada de um caso pequeno (com resposta conhecida) contra as implementações.
* Usar igualdade exata para inteiros/estruturas exatas e tolerância numérica justificada para ponto flutuante. Normalizar a ordem da saída quando ela não for relevante.
* Checksums podem complementar a verificação, mas não substituem a validação completa.

### 3.2. Configurações e Medições
| Parâmetro | Requisito |
| :--- | :--- |
| **Entradas** | Três tamanhos reproduzíveis (pequeno, médio, grande), com identificação de arquivo ou semente. |
| **Threads** | 1, 2, 4 e 8 threads. |
| **Aquecimento e repetições** | 1 execução de aquecimento (descartada) + 5 repetições medidas por configuração. |
| **Tempo representativo** | Mediana dos 5 tempos medidos, em segundos. |
| **Teste da alteração (otimização)** | 1 tamanho representativo e 2 configurações comuns às versões inicial e revisada, com justificativa. |

* **Restrições de Hardware:** Caso a máquina não comporte 8 threads sem sobrecarregar os núcleos, documentar a limitação e utilizar as configurações suportadas. Utilizar sempre a **mesma máquina** e **opções de compilação equivalentes** na comparação principal.
* **Escopo da Cronometragem:** Medir o tempo **após** a preparação/leitura da entrada até a obtenção do resultado final, **antes** de imprimir ou gravar a saída. Deve incluir a região paralela OpenMP e toda a sua sincronização.
* **Registro do Ambiente:** Documentar obrigatoriamente equipamento, processador, quantidade de núcleos, memória RAM, sistema operacional, compilador, versões, flags de compilação e comandos de execução.

### 3.3. Métricas e Interpretação
Sendo $T_s$ a mediana do tempo sequencial, $T_p$ a mediana do tempo paralelo (para a mesma entrada e ambiente) e $p$ a quantidade de threads:
* **Speedup:** $S(p) = \frac{T_s}{T_p}$
* **Eficiência:** $E(p) = \frac{S(p)}{p}$ (ou em porcentagem: $E(p) \times 100$)

* Tabelas e gráficos devem conter eixos, unidades e legendas claras.
* Os resultados devem ser relacionados à carga, comunicação, sincronização e limitações do ambiente. Uma medição isolada não comprova ganho de desempenho.

### 3.4. Modelos de Registro Esperados

**Tabela 1 — Medições brutas (uma linha por repetição):**
| Versão | Entrada | Recursos (Threads) | Repetição | Tempo (s) | Validação |
| :--- | :--- | :--- | :--- | :--- | :--- |
| ... | ... | ... | 1..5 | ... | ... |

**Tabela 2 — Síntese experimental (uma linha por configuração):**
| Versão | Entrada | Recursos (Threads) | Mediana (s) | Speedup | Eficiência |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Sequencial | ... | 1 | ... | 1,00 | 100% |
| OpenMP | ... | 1, 2, 4, 8 | ... | ... | ... |

---

## 4. Diretrizes de Submissão e Avaliação Geral

* **Formatação do Relatório:** Modelo **SBC simplificado** (sem Resumo, Abstract ou Palavras-chave). Deve identificar a equipe e o projeto, inserir o enunciado de cada desafio antes da respectiva resposta, apresentar evidências, contribuições dos integrantes e fontes utilizadas.
* **Higiene do Pacote ZIP:** Incluir apenas arquivos necessários e o `README`. **Não incluir** binários/executáveis nem arquivos de dados volumosos que possam ser regenerados.
* **Princípios de Avaliação:**
  * Não há comparação direta de speedup entre equipes.
  * Ganhos de desempenho não são obrigatórios: resultados neutros ou negativos bem fundamentados são válidos.
  * O descumprimento das regras de formatação SBC ou de nomenclatura dos arquivos acarreta desconto na nota.