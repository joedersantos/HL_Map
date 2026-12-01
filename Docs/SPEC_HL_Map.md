# Spec v1 — HL Map: Máximas e Mínimas Não Testadas (MT5)

Versão: v1 · 2026-12-01

## 1. Objetivo e contexto

O indicador marca no gráfico as máximas e mínimas de Mês, Semana e Dia que o preço ainda não superou. Cada nível vira uma linha que nasce no candle onde o extremo foi feito e se estende para a direita enquanto o nível estiver intacto. Quando o preço supera o nível, a linha some.

- **Plataforma:** MetaTrader 5 (MQL5), indicador na janela principal.
- **Framework:** Bifrost MQL 2.0, em repositório próprio (como o Vap_Atlas).
- **Ativos:** qualquer símbolo — B3 (WIN, WDO, ações), forex, cripto. Nada pode depender de horário de pregão específico.
- **Nome:** HL Map. Arquivo `HL_Map.mq5`; prefixo dos objetos no gráfico: `HLMAP_`.

## 2. Definições

| Termo | Definição |
| --- | --- |
| Período | Mês (MN1), Semana (W1) ou Dia (D1), pelo horário do servidor da corretora, exatamente como o MT5 forma essas barras. |
| Período fechado | Período cuja barra MN1/W1/D1 já terminou. Só períodos fechados geram níveis; o período em andamento não gera linha. |
| Extremo | High (máxima) ou Low (mínima) da barra do período. |
| Candle de origem | Candle do timeframe do gráfico, dentro do período, onde o extremo foi feito. Em empate, vale a primeira ocorrência. |
| Nível ativo | Extremo que nenhum candle posterior ao fim do período superou (regra da seção 3). |
| Nível rompido | Extremo superado. Sai do gráfico e não volta. O candle que rompe **não** gera uma linha nova; o novo nível só aparece quando o período em andamento fechar. |

A verificação de rompimento começa no primeiro candle após o fim do período. Dentro do próprio período nada pode superar o extremo, por definição.

## 3. Regra de rompimento

Um único parâmetro, `InpModoRompimento`, escolhe entre dois modos. Ele vale para todos os 6 tipos de nível.

| Modo | Máxima é rompida quando | Mínima é rompida quando | Quando é avaliado |
| --- | --- | --- | --- |
| `ROMP_TICK` (padrão) | `High >= nível + 1 tick` | `Low <= nível − 1 tick` | Em tempo real, inclusive no candle em formação |
| `ROMP_FECHAMENTO` | `Close > nível` | `Close < nível` | Em cada candle M1 fechado, qualquer que seja o timeframe do gráfico |

- 1 tick = `SYMBOL_TRADE_TICK_SIZE` do símbolo. Nunca usar `_Point` fixo, porque em WIN/WDO o tick é maior que o ponto.
- Comparações de preço com `NormalizeDouble` no número de dígitos do símbolo, para evitar erro de ponto flutuante.
- Um toque exato (High igual ao nível) **não** rompe em nenhum dos modos.
- No modo Fechamento, o fechamento de um candle de qualquer timeframe além do nível invalida a linha em todos os gráficos. Como todo fechamento de M5, H1 ou D1 coincide com o fechamento de um candle M1, basta verificar os fechamentos no M1 (`iClose` em `PERIOD_M1`), sem depender do timeframe do gráfico. Se o histórico M1 não cobrir o lookback, usar o menor timeframe disponível e registrar um aviso no log.

## 4. Ciclo de vida da linha e lookback

1. Na inicialização, para cada tipo habilitado, o indicador analisa os últimos N períodos fechados (lookback do tipo).
2. Para cada período, encontra o extremo e o candle de origem no timeframe do gráfico.
3. Varre os candles do fim do período até o atual. Se algum romper o nível (seção 3), o nível é descartado e não é desenhado.
4. Os níveis que sobreviverem são desenhados do candle de origem até o candle atual.
5. A cada nova barra (e a cada tick no modo `ROMP_TICK`), os níveis ativos são testados. Um nível rompido tem o objeto apagado na hora. Os sobreviventes são estendidos até o candle atual.
6. Quando um período fecha (novo dia, semana ou mês), o extremo dele entra como novo nível ativo, e o período mais antigo sai da janela de lookback.

**Lookback:** um parâmetro por período, contando períodos fechados. O mesmo valor vale para máximas e mínimas daquele período.

| Parâmetro | Padrão | Faixa válida |
| --- | --- | --- |
| `InpLookbackMeses` | 12 | 1–60 |
| `InpLookbackSemanas` | 12 | 1–104 |
| `InpLookbackDias` | 20 | 1–250 |

Se o histórico do gráfico não cobrir o lookback inteiro, o indicador usa o que houver e registra um aviso no log (uma vez só).

## 5. Sobreposição de níveis

Quando dois tipos geram o mesmo nível (mesmo preço e mesmo candle de origem), só o de maior hierarquia é desenhado: Mês > Semana > Dia. Exemplo: a máxima do mês costuma ser também a máxima de uma semana e de um dia; aparece uma linha só, a do mês.

- Parâmetro `InpPrioridadeHierarquica` (padrão `true`). Com `false`, todos os tipos são desenhados mesmo sobrepostos.
- O nível suprimido continua sendo rastreado internamente. Se o tipo superior for desligado pelo usuário, o inferior aparece.
- Níveis de preço igual mas com candles de origem diferentes **não** são sobreposição: os dois são desenhados.

## 6. Parâmetros de entrada e visual

São 6 tipos de nível, cada um com o mesmo conjunto de parâmetros visuais, agrupados por `input group` no MT5.

| Tipo | Sigla | Exibir | Cor | Estilo | Espessura |
| --- | --- | --- | --- | --- | --- |
| Máxima do Mês | MH | true | clrRed | STYLE_SOLID | 3 |
| Mínima do Mês | ML | true | clrLime | STYLE_SOLID | 3 |
| Máxima da Semana | WH | true | clrOrange | STYLE_DASH | 2 |
| Mínima da Semana | WL | true | clrDodgerBlue | STYLE_DASH | 2 |
| Máxima do Dia | DH | true | clrSilver | STYLE_DOT | 1 |
| Mínima do Dia | DL | true | clrSilver | STYLE_DOT | 1 |

Parâmetros por tipo (prefixo pela sigla, ex.: `InpMH_Exibir`, `InpMH_Cor`, `InpMH_Estilo`, `InpMH_Espessura`):

- **Exibir:** liga/desliga o tipo.
- **Cor:** `color`.
- **Estilo:** `ENUM_LINE_STYLE` (sólida, tracejada, pontilhada, traço-ponto, traço-ponto-ponto). O MT5 só desenha estilos não sólidos com espessura 1; com espessura maior a linha sai sólida. O parâmetro deve avisar isso.
- **Espessura:** 1–5.

Parâmetros gerais:

| Parâmetro | Padrão | Descrição |
| --- | --- | --- |
| `InpModoRompimento` | ROMP_TICK | Seção 3 |
| `InpLookbackMeses` / `Semanas` / `Dias` | 12 / 12 / 20 | Seção 4 |
| `InpPrioridadeHierarquica` | true | Seção 5 |
| `InpMostrarRotulo` | true | Texto com a sigla na ponta direita da linha |
| `InpRotuloComPreco` | true | Acrescenta o preço ao rótulo (ex.: "WH 128.450") |
| `InpTamanhoFonte` | 8 | Tamanho do rótulo |
| `InpLinhasAoFundo` | true | Desenha as linhas atrás dos candles (`OBJPROP_BACK`) |

Tipos cujo período for menor ou igual ao timeframe do gráfico ficam ocultos automaticamente (ex.: níveis diários no gráfico D1; diários e semanais no W1).

## 7. Regras técnicas de implementação (MQL5)

- **Desenho por objetos:** `OBJ_TREND` com `OBJPROP_RAY_RIGHT = false`, ponto 1 no candle de origem e ponto 2 no candle atual. Não usar buffers para as linhas, porque eles não permitem estilos diferentes por segmento. Rótulo em `OBJ_TEXT` ancorado na ponta direita.
- **Nomes únicos:** prefixo do indicador + sigla + data de abertura do período (ex.: `HLMAP_WH_2026.11.23`). Assim duas instâncias não colidem e o mesmo nível nunca é criado duas vezes.
- **Desempenho:** recalcular tudo só no `OnInit`, na troca de timeframe/símbolo e na abertura de um novo período. Por tick, apenas testar os níveis ativos contra o candle atual (custo proporcional ao número de níveis, não ao histórico). `ChartRedraw` no máximo uma vez por chamada do `OnCalculate`.
- **Dados dos períodos:** `iHigh`/`iLow`/`iTime` em `PERIOD_MN1`, `PERIOD_W1` e `PERIOD_D1`. Tratar o retorno 0 / histórico ainda não carregado (`ERR_HISTORY_NOT_FOUND`) tentando de novo no próximo `OnCalculate`, sem travar.
- **Candle de origem:** procurar no timeframe do gráfico, entre `iTime` de abertura e fechamento do período, o primeiro candle com High (ou Low) igual ao extremo. Se o gráfico não tiver histórico suficiente, usar o primeiro candle disponível do período.
- **Estrutura:** uma classe por nível (`CNivel`: tipo, preço, tempo de origem, estado) e um gerenciador (`CGerenciadorNiveis`) que cria, testa, estende e apaga. Regra de rompimento isolada numa função pura, testável sem gráfico.
- **Limpeza:** no `OnDeinit`, apagar todos os objetos com o prefixo (`ObjectsDeleteAll(0, prefixo)`).
- **Buffers para EAs:** 2 buffers ocultos (`DRAW_NONE`) com a máxima não testada mais próxima acima do preço e a mínima não testada mais próxima abaixo, de qualquer tipo, para leitura via `iCustom`. `EMPTY_VALUE` quando não houver.
- **Qualquer ativo:** nada de valores fixos de ponto, dígitos ou horário. Tudo vem de `SymbolInfo*`. Semana e mês seguem as barras W1/MN1 do servidor (no MT5 a semana começa no domingo).

## 8. Critérios de aceite e casos de teste

- [ ] Compila sem erros nem warnings no MetaEditor.
- [ ] Modo Tick: máxima em 100,00 com tick 0,01. Candle com High 100,00 mantém o nível; High 100,01 apaga a linha no mesmo tick.
- [ ] Modo Fechamento: candle com High 100,50 e Close 99,90 mantém o nível; o candle seguinte que fechar em 100,01 apaga a linha quando fecha. Um único candle M1 fechando além do nível apaga a linha também no H1 e no H4.
- [ ] Rompimento não cria linha nova: depois que uma máxima mensal é rompida, nenhuma linha mensal aparece acima do preço até o mês em andamento fechar.
- [ ] A linha começa exatamente no candle de origem (conferir no M5 e no H1).
- [ ] Com `InpPrioridadeHierarquica = true`, a máxima do mês que também é máxima de semana e de dia aparece como uma linha só. Com `false`, aparecem três.
- [ ] Desligar o tipo Mês faz a linha semanal suprimida aparecer.
- [ ] Lookback de 5 dias mostra no máximo 5 DH e 5 DL.
- [ ] Virada de dia, semana e mês em tempo real cria os novos níveis sem recarregar o indicador.
- [ ] Trocar de timeframe e de símbolo não deixa objetos órfãos; remover o indicador apaga todos.
- [ ] Funciona em WIN, WDO, uma ação da B3, EURUSD e XAUUSD.
- [ ] No gráfico D1, os níveis diários ficam ocultos.
- [ ] Buffers lidos por um script via `iCustom` batem com as linhas mais próximas do preço.
- [ ] Sem lentidão perceptível com lookback máximo no M1.

## 9. Fora do escopo da v1 e decisões registradas

Fora do escopo da v1:

- Alertas (som, push, e-mail) quando um nível é tocado ou rompido.
- Painel ou lista de níveis.
- Períodos personalizados (H4, sessão, trimestre).
- Manter no gráfico o histórico de níveis rompidos (decidido: a linha some).

Decisões registradas:

- Nome do indicador: HL Map.
- Período em andamento: só dias, semanas e meses fechados geram níveis; o período atual não gera linha.
- Rompimento: a linha rompida some e o candle do rompimento não gera linha nova.
