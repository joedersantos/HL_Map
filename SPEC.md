# HL_Map — SPEC

> Criado em 2026-12-01. Fonte da verdade do indicador. Importada de [`Docs/SPEC_HL_Map.md`](Docs/SPEC_HL_Map.md) (v1, 2026-12-01), que continua sendo o briefing original.
> As regras e os números das seções 1 a 9 vêm do briefing, **exceto o modo Fechamento**, alterado em 2026-12-01 (substitui a regra de M1 da seção 3 do briefing; ver "Decisões"). O exemplo numérico da seção 4 e as linhas de "Decisões" foram acrescentados na construção.

## 1. Objetivo

O indicador marca no gráfico as máximas e mínimas de Mês, Semana e Dia que o preço ainda não superou. Cada nível vira uma linha que nasce no candle onde o extremo foi feito e se estende para a direita enquanto o nível estiver intacto. Quando o preço supera o nível, a linha some.

## 2. Ambiente

- Plataforma: MetaTrader 5 (MQL5), indicador na janela principal. Arquivo `Indicators/HL_Map.mq5`; prefixo dos objetos: `HLMAP_`.
- Ativos: qualquer símbolo — B3 (WIN, WDO, ações), forex, cripto. Nada depende de horário de pregão específico.
- Símbolo e timeframe de teste: EURUSD M5/H1 no terminal portable (não há B3 na corretora do portable).
- Volume: não usado.
- Timeframes suportados: todos. Tipos cujo período for menor ou igual ao timeframe do gráfico ficam ocultos (níveis diários no D1; diários e semanais no W1; todos no MN1).

### Definições

| Termo | Definição |
| --- | --- |
| Período | Mês (MN1), Semana (W1) ou Dia (D1), pelo horário do servidor da corretora, exatamente como o MT5 forma essas barras. |
| Período fechado | Período cuja barra MN1/W1/D1 já terminou. Só períodos fechados geram níveis; o período em andamento não gera linha. |
| Extremo | High (máxima) ou Low (mínima) da barra do período. |
| Candle de origem | Candle do timeframe do gráfico, dentro do período, onde o extremo foi feito. Em empate, vale a primeira ocorrência. |
| Nível ativo | Extremo que nenhum candle posterior ao fim do período superou. |
| Nível rompido | Extremo superado. Sai do gráfico e não volta. O candle que rompe **não** gera uma linha nova. |

## 3. Inputs

Agrupados por `input group`. Fora da faixa: `INIT_PARAMETERS_INCORRECT` com o motivo no log.

| Input | Tipo | Padrão | Faixa válida | Descrição |
|-------|------|--------|--------------|-----------|
| `InpModoRompimento` | `ROMP_TICK` / `ROMP_FECHAMENTO` | `ROMP_TICK` | enum | Regra `F-1`; vale para os 6 tipos |
| `InpLookbackMeses` | int | 12 | 1–60 | Períodos fechados |
| `InpLookbackSemanas` | int | 12 | 1–104 | Períodos fechados |
| `InpLookbackDias` | int | 20 | 1–250 | Períodos fechados |
| `InpPrioridadeHierarquica` | bool | true | | `F-3` |
| `InpMostrarRotulo` | bool | true | | Texto com a sigla na ponta direita da linha |
| `InpRotuloComPreco` | bool | true | | Acrescenta o preço ao rótulo (ex.: "WH 128.450") |
| `InpTamanhoFonte` | int | 8 | >= 1 | Tamanho do rótulo |
| `InpLinhasAoFundo` | bool | true | | `OBJPROP_BACK` |

Por tipo (`InpXX_Exibir`, `InpXX_Cor`, `InpXX_Estilo` (`ENUM_LINE_STYLE`), `InpXX_Espessura` 1–5):

| Tipo | Sigla | Exibir | Cor | Estilo | Espessura |
| --- | --- | --- | --- | --- | --- |
| Máxima do Mês | MH | true | clrRed | STYLE_SOLID | 3 |
| Mínima do Mês | ML | true | clrLime | STYLE_SOLID | 3 |
| Máxima da Semana | WH | true | clrOrange | STYLE_DASH | 2 |
| Mínima da Semana | WL | true | clrDodgerBlue | STYLE_DASH | 2 |
| Máxima do Dia | DH | true | clrSilver | STYLE_DOT | 1 |
| Mínima do Dia | DL | true | clrSilver | STYLE_DOT | 1 |

O MT5 só desenha estilos não sólidos com espessura 1; com espessura maior a linha sai sólida. O parâmetro deve avisar isso.

## 4. Fórmulas

### `F-1` Rompimento (função pura, comparações com `NormalizeDouble` nos dígitos do símbolo)

| Modo | Máxima é rompida quando | Mínima é rompida quando | Quando é avaliado |
| --- | --- | --- | --- |
| `ROMP_TICK` | `High >= nível + 1 tick` | `Low <= nível − 1 tick` | Em tempo real, inclusive no candle em formação |
| `ROMP_FECHAMENTO` | `Close > nível` | `Close < nível` | Em cada candle fechado do timeframe do gráfico, no histórico e em tempo real |

- 1 tick = `SYMBOL_TRADE_TICK_SIZE`. Nunca `_Point`.
- Toque exato não rompe em nenhum modo.
- A verificação começa no primeiro candle após o fim do período.
- Modo Fechamento: o histórico e o tempo real usam os mesmos candles (os do gráfico), então recálculo, virada de período e reinício não trazem de volta uma linha rompida no mesmo timeframe. Fechado = todo candle anterior ao último do gráfico. O candle que atravessa a virada (barra W1 na virada do mês) conta quando fecha.
- Consequência: no modo Fechamento, cada timeframe decide pelos próprios candles. Uma linha pode existir no H4 e não no H1, e os buffers acompanham o timeframe em que o indicador roda.

### `F-2` Ciclo de vida

1. Na inicialização, para cada tipo habilitado, analisar os últimos N períodos fechados (lookback do tipo; o mesmo para máxima e mínima).
2. Para cada período: extremo e candle de origem no timeframe do gráfico (primeiro candle, entre abertura e fim do período, com High/Low igual ao extremo; sem histórico suficiente, o primeiro candle disponível do período).
3. Varrer do fim do período até o atual; se romper (`F-1`), descartar.
4. Sobreviventes: linha do candle de origem até o candle atual.
5. Testar os ativos a cada tick (`ROMP_TICK`) ou quando um candle do gráfico fecha (`ROMP_FECHAMENTO`); rompido é apagado na hora; sobreviventes estendidos até o candle atual.
6. Quando um período fecha, o extremo dele entra como nível ativo e o mais antigo sai da janela.

Histórico do gráfico insuficiente para o lookback: usar o que houver e avisar no log uma vez só.

### `F-3` Sobreposição

Mesmo preço **e** mesmo candle de origem: com `InpPrioridadeHierarquica = true`, só o de maior hierarquia é desenhado (Mês > Semana > Dia). O suprimido continua rastreado; desligado o superior, o inferior aparece. Preço igual com origem diferente: os dois são desenhados.

### Exemplo numérico (oráculo dos testes)

**E-1 Rompimento** (nível 100,00, tick 0,01, 2 dígitos):

| Lado | Modo | High / Low / Close | Resultado |
|---|---|---|---|
| Máxima | Tick | High 100,00 | mantém |
| Máxima | Tick | High 100,01 | rompe |
| Mínima | Tick | Low 100,00 | mantém |
| Mínima | Tick | Low 99,99 | rompe |
| Máxima | Fechamento | High 100,50, Close 99,90 | mantém |
| Máxima | Fechamento | Close 100,00 | mantém |
| Máxima | Fechamento | Close 100,01 | rompe |
| Mínima | Fechamento | Low 99,50, Close 100,10 | mantém |
| Mínima | Fechamento | Close 99,99 | rompe |

WIN (tick 5, 0 dígitos): máxima 128450 rompe com High 128455; mínima 127000 rompe com Low 126995.

**E-2 Mapa completo** (gráfico H1, tick 0,01; "agora" = 2026.11.11; cada dia tem os candles 10:00 e 15:00):

| Dia | D1 High / Low / Close | Candle 10:00 H / L | Candle 15:00 H / L |
|---|---|---|---|
| 10.28 | 110,00 / 100,00 / 105,00 | 110,00 / 104,00 | 106,00 / 100,00 |
| 10.29 | 108,00 / 101,00 / 102,00 | 108,00 / 103,00 | 104,00 / 101,00 |
| 10.30 | 107,00 / 99,00 / 103,00 | 107,00 / 101,00 | 105,00 / 99,00 |
| 11.02 | 106,00 / 100,50 / 104,00 | 103,00 / 100,50 | 106,00 / 102,00 |
| 11.03 | 109,00 / 101,00 / 108,00 | 105,00 / 101,00 | 109,00 / 104,00 |
| 11.04 | 108,50 / 102,00 / 103,00 | 108,50 / 104,00 | 108,50 / 102,00 |
| 11.09 | 107,00 / 101,50 / 106,00 | 104,00 / 101,50 | 107,00 / 103,00 |
| 11.10 | 106,50 / 102,50 / 105,00 | 106,50 / 104,00 | 105,50 / 102,50 |
| 11.11 (em andamento) | 106,00 / 103,00 / 104,50 | 106,00 / 103,00 | 105,00 / 104,00 (close 104,50) |

Mês fechado: outubro (10.28–10.30 no exemplo). Semanas fechadas: 10.25 e 11.01. Em andamento: mês 11.01, semana 11.08.

Esperado, modo Tick, lookbacks padrão, prioridade ligada — 10 linhas:

| Sigla (abertura do período) | Preço | Origem |
|---|---|---|
| MH (10.01) | 110,00 | 10.28 10:00 |
| ML (10.01) | 99,00 | 10.30 15:00 |
| WH (11.01) | 109,00 | 11.03 15:00 |
| WL (11.01) | 100,50 | 11.02 10:00 |
| DH (11.04) | 108,50 | 11.04 10:00 (empate: o primeiro) |
| DH (11.09) | 107,00 | 11.09 15:00 |
| DH (11.10) | 106,50 | 11.10 10:00 |
| DL (11.03) | 101,00 | 11.03 10:00 |
| DL (11.09) | 101,50 | 11.09 10:00 |
| DL (11.10) | 102,50 | 11.10 15:00 |

- Prioridade desligada: 16 linhas (2 de mês, 4 de semana, 5 DH: 10.28, 11.03, 11.04, 11.09, 11.10; 5 DL: 10.30, 11.02, 11.03, 11.09, 11.10).
- Mês desligado, prioridade ligada: 10 linhas, com WH 110,00 e WL 99,00 (semana 10.25) no lugar de MH e ML.
- `InpLookbackDias = 3`, prioridade desligada: DH 3 linhas; DL 2 linhas (a de 11.04 foi rompida).
- Buffers com preço 104,50: acima 106,50; abaixo 102,50.
- Tick seguinte com High 106,51: DH (11.10) some e o buffer de cima passa a 107,00. Nenhuma linha nova.
- Virada para 11.12 com o dia 11.11 fechando em 106,60 / 103,00: surgem DH (11.11) 106,60 e DL (11.11) 103,00.

**E-3 Gráfico W1** (barra semanal atravessa a virada do mês): outubro abre numa quinta (10.01), dentro da barra W1 de 09.27. Extremo de outubro feito em 10.01 → origem = barra W1 09.27, mesmo que 09.28 (setembro) tenha High maior.

**E-4 Modo Fechamento** (máxima 100,00 e mínima 90,00 do dia 11.09; candles de 11.10):

| Gráfico | Candle: High / Close | DH (11.09) |
|---|---|---|
| H1 | 10:00: 100,50 / 100,01 em formação | existe |
| H1 | 10:00 fecha em 99,90 (High 100,50) | existe |
| H1 | 11:00 em formação em 100,01 | existe |
| H1 | 11:00 fecha em 100,01 | some, e não volta no recálculo |
| H1 | 10:00 fecha 100,01; 11:00 fecha 99,50 | não existe |
| H4 | 08:00 (cobre os dois) High 100,50, fecha 99,50 | existe |

Gráfico W1: setembro (máxima 110,00) acaba dentro da barra de 09.27; ela apaga a linha se fechar em 110,01 e mantém se fechar em 110,00.

- Tolerância na comparação de preços: igualdade após `NormalizeDouble` nos dígitos do símbolo.

## 5. Buffers e plots

| Índice | Nome | Tipo | Desenho | Valor vazio |
|--------|------|------|---------|-------------|
| 0 | Maxima acima | DATA | `DRAW_NONE` | `EMPTY_VALUE` |
| 1 | Minima abaixo | DATA | `DRAW_NONE` | `EMPTY_VALUE` |

Buffer 0: a máxima não testada mais próxima acima do preço. Buffer 1: a mínima não testada mais próxima abaixo. De qualquer tipo. Leitura por `iCustom` (cada `input group` ocupa um parâmetro, passado como `""`).

## 6. Aquecimento e recálculo

- Não há aquecimento por barras: o valor vale assim que os dados dos períodos estão carregados.
- Recalcular tudo só na inicialização, na troca de timeframe/símbolo e na abertura de um novo período. Por tick, só testar os níveis ativos contra o candle atual.
- `iHigh`/`iLow`/`iTime` (ou equivalente em `PERIOD_MN1`, `W1`, `D1`); histórico não carregado (retorno 0 / `ERR_HISTORY_NOT_FOUND`) → tentar de novo no próximo `OnCalculate`, sem travar.
- Semana e mês seguem as barras W1/MN1 do servidor.

## 7. Visual e alertas

- Linhas: `OBJ_TREND`, `OBJPROP_RAY_RIGHT = false`, ponto 1 no candle de origem, ponto 2 no candle atual. Não usar buffers para as linhas.
- Rótulo: `OBJ_TEXT` ancorado na ponta direita.
- Nomes: prefixo + sigla + data de abertura do período (ex.: `HLMAP_WH_2026.11.23`).
- `ChartRedraw` no máximo uma vez por chamada do `OnCalculate`.
- `OnDeinit`: `ObjectsDeleteAll(0, "HLMAP_")`.
- Estrutura: `CNivel` (tipo, preço, tempo de origem, estado) e `CGerenciadorNiveis` (cria, testa, estende, apaga); rompimento em função pura.
- Alertas: nenhum.

## 8. Critérios de aceite

- [ ] Compila sem erros nem warnings no MetaEditor.
- [ ] Modo Tick: máxima em 100,00 com tick 0,01. Candle com High 100,00 mantém o nível; High 100,01 apaga a linha no mesmo tick.
- [ ] Modo Fechamento: candle do gráfico com High 100,50 e Close 99,90 mantém o nível; o candle seguinte que fechar em 100,01 apaga a linha quando fecha.
- [ ] Modo Fechamento: a linha rompida não volta no recálculo (virada de dia, reinício) no mesmo timeframe; cada timeframe decide pelos próprios candles.
- [ ] Rompimento não cria linha nova.
- [ ] A linha começa exatamente no candle de origem (M5 e H1).
- [ ] Com prioridade `true`, a máxima do mês que também é de semana e dia aparece como uma linha só. Com `false`, três.
- [ ] Desligar o tipo Mês faz a linha semanal suprimida aparecer.
- [ ] Lookback de 5 dias mostra no máximo 5 DH e 5 DL.
- [ ] Virada de dia, semana e mês em tempo real cria os novos níveis sem recarregar o indicador.
- [ ] Trocar de timeframe e de símbolo não deixa objetos órfãos; remover o indicador apaga todos.
- [ ] Funciona em WIN, WDO, uma ação da B3, EURUSD e XAUUSD.
- [ ] No gráfico D1, os níveis diários ficam ocultos.
- [ ] Buffers lidos por um script via `iCustom` batem com as linhas mais próximas do preço.
- [ ] Sem lentidão perceptível com lookback máximo no M1.

## 9. Fora do escopo

Alertas; painel ou lista de níveis; períodos personalizados (H4, sessão, trimestre); histórico de níveis rompidos no gráfico.

## 10. Dúvidas em aberto

Nenhuma bloqueante. A construção adotou a leitura indicada em "Decisões"; o usuário pode mudar:

1. Período sem **nenhum** candle no histórico do gráfico (ex.: mês antigo num M1 limitado a 100.000 barras): não é desenhado. Alternativa: ancorar no primeiro candle do gráfico.
2. O briefing diz que estilo não sólido só aparece com espessura 1, mas nas capturas do terminal portable (build 6231) WH/WL (`STYLE_DASH`, espessura 2) saíram **tracejadas**. Padrões e aviso mantidos como no briefing.
3. Duas instâncias no **mesmo** gráfico geram os mesmos nomes de objeto (formato pedido no briefing), então compartilham as linhas; remover uma apaga todas até a outra recriá-las na próxima barra. Vale também para EA ou script que crie o indicador por `iCustom`: essa instância desenha no gráfico de quem chamou.

## 11. Decisões

- 2026-12-01 — Nome HL Map; só períodos fechados geram níveis; a linha rompida some e o candle do rompimento não gera linha nova — briefing.
- 2026-12-01 — Período em andamento = barra 0 de MN1/W1/D1, e candle fechado do gráfico = todo candle anterior ao último — é como o MT5 forma as barras.
- 2026-12-01 — Sobreposição só entre níveis do mesmo lado (máxima com máxima, mínima com mínima) — regras de rompimento opostas.
- 2026-12-01 — Buffers consideram só tipos habilitados e visíveis; "acima"/"abaixo" são estritos em relação ao Close atual; valor escrito apenas na barra atual (barras antigas guardam o último valor que tiveram; após recarga ficam `EMPTY_VALUE`).
- 2026-12-01 — Período sem nenhum candle no histórico do gráfico não gera nível — "usa o que houver".
- 2026-12-01 — Rótulo ancorado em `ANCHOR_RIGHT_LOWER` (acima da ponta direita, visível sem deslocamento do gráfico); símbolo com 0 dígitos usa separador de milhar (128.450), os demais o formato do MT5.
- 2026-12-01 — Dados ainda não carregados: nova tentativa no `OnCalculate` e por timer de 1 s (fim de semana não tem tick); após 15 s usa o histórico que houver e avisa.
- 2026-12-01 — Modo Tick: varredura histórica pelo D1 (mesmos High/Low dos candles menores).
- 2026-12-01 — Modo Tick: nível sem histórico D1 desde o próprio período não é desenhado — não dá para afirmar que está intacto.
- 2026-12-01 — No gráfico W1, o candle de origem de um nível de mês é localizado pelo D1 e convertido na barra semanal que o contém.
- 2026-12-01 — Modo Fechamento passa a usar o candle fechado do timeframe do gráfico, no histórico e em tempo real (antes: todo candle M1) — pedido do usuário; na medição com EURUSD, GBPUSD e GOLD o M1 quase não se diferenciava do modo Tick, e usar timeframes diferentes no passado e no presente faria linhas rompidas voltarem.
