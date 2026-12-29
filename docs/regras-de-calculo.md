# Regras de cálculo

Os exemplos abaixo são os valores esperados dos testes: valores inventados, calculados à mão, não pelo código. Nenhum dado real entra aqui.

Todos os valores em centavos inteiros. R$ 1.234,56 = 123456.

| Regra | Exemplo | Resultado |
| --- | --- | --- |
| Receita líquida = receita + extras − impostos | 20.000 + 1.000 − 900 | 20.100 |
| Sobra das cotas = líquida − soma das cotas | 20.100 − (2.000 + 9.085 + 6.000 + 3.000) | 15 |
| Cotas passando da receita | 18.000 − 20.085 | −2.085 → "Faltam R$ 2.085" |
| Percentual inteiro da cota | 9.085 de 18.000 | 50% |
| Saldo previsto = receita − gastos − investimento | 6.000 − 4.100 − 900 | 1.000 |
| Categoria Investimento | item de 1.000 em Investimento | sai dos gastos, entra em investimento |
| Divisão 50/50 | 800,00 | 400,00 + 400,00 |
| Divisão com centavo sobrando | 1,01 em 50/50 | 0,51 (primeiro) + 0,50 |
| Divisão de estorno | −1,01 em 50/50 | −0,51 (primeiro) + −0,50 |
| Divisão 70/30 | 1.000,00 | 700,00 + 300,00 |
| Divisão em três | 100,00 em partes iguais | 33,34 + 33,33 + 33,33 |
| Divisão sem peso positivo | nenhum membro ou só pesos zero | recusada |
| Próxima parcela | Notebook 10/12 | 11/12 |
| Última parcela | 5/5 | não vai para o mês seguinte |
| Mesma série repetida no mês | parcelas 3/5 e 4/5 | só 5/5 vai para o mês seguinte |
| Recorrente | Internet 80,00 pago em julho | agosto, 80,00, não pago |
| Avulso | Gasolina extra | não vai para o mês seguinte |
| Virada de ano | dezembro/2026 | janeiro/2027 |
| Itens no cartão | Ana lança 2.000 e a Casa 1.000 no Nomad | Ana conta 2.000, a Casa 1.000; cada aba mostra só o seu |
| Resto da fatura | total digitado 6.000, itens 2.000 + 1.000 | o resto, 3.000, conta no titular (sem titular, na Casa) |
| Fatura sem total | itens 2.000 + 1.000 | a fatura vale 3.000; não há resto |
| Total menor que os itens | total digitado 2.500, itens 2.000 + 1.000 | a fatura vale 2.500; o resto é zero, nunca negativo, e cada um conta o que lançou |
| Pagar a fatura | marcar a fatura do Nomad como paga | todos os itens dela ficam pagos, de todos os membros |
| Meta por item | Supermercado 900 de 1.200 | 75%, dentro da meta |
| Passou da meta | Gasolina 110 de 100 | passou |
| Aporte do mês, sem data | aporte fixo 400 | 400 |
| Aporte do mês, com data | alvo 12.000, atual 0, fixo 500, jan a dez (12 meses) | 500; recomendado 1.000 |
| Recomendado, com data | alvo 12.000, atual 0, jan a dez (12 meses) | 1.000; negado em jan, fev recomenda 12.000 ÷ 11 = 1.090,91 |
| Aporte do mês, sem fixo ou pausada | alvo 12.000, atual 0, fixo 0 (ou meta pausada) | nada a confirmar nem previsto |
| Aporte com fases | alvo 12.000, atual 0, jan a dez, fase jan a abr de 500 | jan a abr 500; mai a dez 1.250 ((12.000 − 2.000) ÷ 8) |
| Mês sem fase antes da fase | hoje dez/2026, aporte 300, fase jan a mar/2027 de 500, data dez/2027 | dez 300; jan a mar 500; abr a dez 1.133,34 ((12.000 − 1.500 − 300) ÷ 9) |
| Meses para a meta | alvo 4.200, atual 0, aporte 400 | 11 (10,5 arredondado para cima) |
| Mês previsto | 11 meses a partir de jan/2027 | nov/2027 |
| Formatação | 123456 / −3000 | `R$ 1.234,56` / `-R$ 30,00` |
| Leitura | `1.234,56`, `R$ 30`, `12,5`, `12.50` | 123456, 3000, 1250, 1250 |

## Metas: projeção
- Os aportes contam a partir do mês seguinte ao de hoje até a data da meta, inclusive.
- **Fases:** meses com aporte fixo próprio (início, número de meses, valor), sem cruzar outra fase nem passar da data. No mês de uma fase, o aporte é o da fase. Mês sem fase antes do fim da última fase pede o aporte da meta. Depois da última fase vem o automático: com data, o que falta menos as fases e esses meses sem fase, do primeiro mês sem resposta até a data, ÷ os meses depois da última fase, arredondado para cima (sem meses depois, o aporte da meta); sem data, o aporte da meta. A fase nova começa, por padrão, no mês seguinte à última. Nunca mais do que falta. Com fases, o recomendado é o calculado fora delas.
- Na data: valor atual + o aporte de cada mês (o da fase ou, fora delas, o aporte da meta; com fases e data, o calculado). Aporte ideal: o que falta ÷ meses, arredondado para cima; com data no mês de hoje, é o que falta.
- O aporte da meta (aporte atual) é um valor fixo por mês, e é ele o aporte do mês a confirmar e o previsto no Mês, nunca mais do que falta. Com data, o recomendado é o que falta ÷ meses do mês de hoje até a data (inclusive), arredondado para cima; com a data já passada, é o que falta. Com aporte zero ou a meta pausada, não há aporte a confirmar nem previsto no mês. O cartão da meta mostra os dois; pausada, fica cinza. Meta de um plano não pausa: o aporte segue a linha do plano. Até o alpha 12 era uma parte (%) do aporte mensal do dono; a atualização converte em valor fixo.

## Cartão: em qual fatura cai
- Com dia de fechamento, uma compra lançada no mês de hoje depois do fechamento vai para a fatura seguinte.
- A fatura vence no mês do fechamento; se o dia do vencimento é menor ou igual ao do fechamento, vence no mês seguinte.
- O item entra no mês do vencimento. Lançado em outro mês aberto, fica onde foi lançado.

## Já comprometido
- Para cada um dos próximos 6 meses, soma as parcelas restantes dos itens parcelados e o valor dos itens que repetem todo mês (sem parcelas), na parte de quem olha. Um item que repete ligado a uma linha de plano com fim conta só até o último mês da linha. Ex.: TV R$ 100 na 2/4 e luz R$ 9 todo mês → R$ 109, R$ 109, R$ 9, R$ 9, R$ 9, R$ 9.
- Na Casa, soma os de todos pelo valor inteiro.
- O toque abre a lista: as compras que ainda têm parcelas depois do mês (as que acabam antes primeiro, com o valor por mês e o que falta: valor × parcelas restantes; ex.: R$ 300 na 1/3 → faltam 2, falta R$ 600, até mar) e, em "Todo mês", o que repete, do maior para o menor.

## Limite do cartão
- Uso do limite = fatura do mês ÷ limite, em %, arredondado; livre = limite − fatura, nunca abaixo de 0. Ex.: fatura R$ 1.250 num limite de R$ 5.000 → 25%, livre R$ 3.750.
- Sem limite (ou limite 0), o cartão não mostra barra nem percentual.

## Teto por categoria
- Um valor por mês, opcional, por categoria. Vale para a aba aberta: compara com o gasto dela naquela categoria, itens no cartão incluídos.

## Planos
- Um plano só junta linhas; os itens que ele lança são itens normais do mês e entram nas contas como qualquer outro.
- **Todo mês:** pede o valor do primeiro mês até o último (primeiro + meses − 1); sem número de meses, não tem fim. Ex.: R$ 1.800 desde jan/2027, 48 meses → até dez/2030.
- **Em datas:** pede cada valor só no mês marcado. Ex.: cartório R$ 1.200 em fev e mai.
- **Juntar:** liga a uma meta. Com "guardar por mês", pede esse valor desde o mês escolhido até o prazo da meta, inclusive; sem prazo, sem fim.
- Um item recorrente ou parcelado ligado a uma linha vira cópia no mês seguinte (mantém a parcela, a série e o nome) só se a linha pede algo nesse mês, e a cópia leva o valor, o membro, a categoria e o cartão da linha. Ex.: parcela 2/3 ligada a uma linha de 3 meses → fev 3/3, mar nada.
- **Linha a partir de um item do mês:** o item e todos os meses da série dele passam a ser da linha, fora os que já são de outra linha. Aporte numa meta vira Juntar; parcelado vira Todo mês com o total, primeiro mês = mês da parcela 1 e "já pagas antes" = parcelas anteriores ao primeiro mês no app (ex.: 5/10 em dez/2026, série no app desde out com 3/10 → ago/2026, 10 meses, 2 antes); recorrente vira Todo mês sem fim desde o primeiro mês da série; avulso vira Em datas com o mês e o valor dele.
- **Mudar uma linha:** vale para os itens dela do mês aberto em diante (nunca antes do mês de hoje), não pagos, sem aporte respondido. Só muda o que mudou na linha (valor do mês, membro, categoria, cartão); o que não mudou fica como foi mexido no item. Mudar o membro desfaz a divisão do item. Se a linha deixou de pedir algo no mês do item (a data ou o prazo mudou), o item sai do mês e o plano lança no mês novo. Item de juntar que saiu porque a meta não pedia nada (aporte zero, pausa) volta pendente, com o valor de agora, quando a meta volta a pedir; o app também confere isso ao abrir, do mês de hoje em diante. Salvar um plano ou mudar uma meta lança o que falta em todas as folhas que já existem do mês de hoje em diante, não só na aberta. Confirmar, pular, desfazer ou somar um valor avulso numa meta de plano, e a virada do mês, refazem a conta das fases nos itens ainda não pagos. Desfazer um aporte de plano volta o item com o valor que a meta pede agora (ou o tira do mês, se ela não pede nada). Nome "Plano · Linha" acompanha o plano e a linha; outro nome só muda quando a linha é renomeada. Meses passados e itens pagos ficam como estão.
- Ao criar um mês, e ao salvar um plano com o mês aberto já criado, cada linha que pede algo naquele mês ganha um item "Plano · Linha", uma vez só (se a linha já tem item no mês, mesmo excluído, não lança de novo).
- Pagas de uma linha mensal = "já pagas antes" + meses com item da linha marcado como pago. Falta = (meses − pagas) × valor. Ex.: 21 antes + 2 no app de 48 × R$ 1.800 → 23 de 48, falta R$ 45.000.
- Resumo do plano: este mês = soma do que as linhas pedem no mês de hoje; pago = o pago das linhas mensais e em datas; guardado = o atual das metas; falta = o que falta das linhas + (alvo − atual) de cada meta. Com uma linha mensal sem fim, o plano não mostra quanto falta.

## Aportes em metas
- Um item com "Vai para a meta" (ou de uma linha de juntar) não soma na meta sozinho: fica em "Aportes a confirmar" quando é do mês de hoje ou de antes.
- Confirmar soma o valor no atual da meta no dia da confirmação; "Não somar estes" tira da fila sem mexer na meta. A cópia do mês seguinte de um item recorrente volta a esperar a confirmação.
- Meta fora de plano tem o aporte do mês para confirmar, uma vez por mês. Confirmar soma na meta; negar não soma e o que falta passa para os meses seguintes, que pedem mais se houver data.
- O aporte da meta é um só, esteja ela num plano ou não: a linha de juntar com meta segue o aporte da meta em cada mês (fases incluídas) e não tem valor próprio; mudar a meta muda os itens da linha ainda não pagos, do mês de hoje em diante. Juntar sem meta (avulso) pede o valor da própria linha todo mês, conta no investimento e não soma em meta nenhuma. O resumo de Metas soma o aporte de todas as metas.
- **Aportes previstos (Mês):** no fim da lista, os itens das linhas de juntar e o aporte do mês das metas fora de plano (do mês de hoje em diante). Contam no investimento do mês. Marcar confirma (soma na meta) e tocar de novo desfaz (tira da meta); **Pular** é o mesmo que negar: não soma e sai do investimento do mês; **Desfazer** volta a contar e a esperar resposta. O aporte da meta se responde do mês de hoje até o primeiro mês da folha (antes do começo do app, no primeiro mês); o item do plano, até o primeiro mês da folha.
- **Valor avulso:** soma no guardado da meta na hora; não conta como aporte do mês nem mexe nos aportes a confirmar ou no investimento do mês.
- Excluir a meta tira da fila os aportes que iam para ela.
- Responder duas vezes não soma de novo: só conta o que ainda estava pendente. Mudar depois o valor de um aporte já somado não mexe na meta; ajuste a meta à mão.
