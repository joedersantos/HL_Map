# MQL5 — núcleo, indicador, testes, nomes e OO

Vale para todo produto. Leia sob demanda; EA também lê `ROBO.md`. A SPEC manda: não mude regra por conveniência, não acrescente comportamento que ela não pede, e na dúvida pergunte (nunca invente em silêncio). Marcadores `[mec]` = checado por ferramenta; `[jul]` = julgamento do revisor.

## 1. Dados e tempo
- **Sem look-ahead:** sinal nasce de barra **fechada**; a barra 0 nunca decide [jul].
- Uma avaliação por **nova barra** do timeframe efetivo (pode diferir do gráfico); use detector de nova barra (`CNovaBarra`) [jul].
- Declare se o array é série (`ArraySetAsSeries`) e acesse só dentro do copiado [jul].
- Preços normalizados por `SYMBOL_TRADE_TICK_SIZE` e `SYMBOL_DIGITS`; `_Point` não é passo de preço [jul].
- "Sem valor" em buffer é `EMPTY_VALUE`, nunca `0`. Função que devolve `false` por falta de dados = "não decidir agora", não sinal nulo.

## 2. Handles, dados, `OnTick`
- Handles (`iMA`, `iATR`...) criados **uma vez** em `OnInit`/`Iniciar()`, validados contra `INVALID_HANDLE`, liberados na finalização; nunca em `OnTick`/`OnCalculate` [mec].
- Todo `CopyBuffer/CopyRates/CopyTime/CopyHigh/Low/Close` tem o retorno conferido (quantidade pedida); parcial → abandona o ciclo com log [mec]. Copie só o necessário, só ao decidir.
- Não use `iCustom` para ler lógica sua dentro do EA: uma função pura num `.mqh` serve aos dois (handle a menos, sem divergência).
- `OnTick`/`OnCalculate` não alocam (`new`), não criam objetos gráficos por tick, sem I/O pesado [mec]. Log: uma linha por decisão relevante, nunca por tick.
- `#include` relativo (`..\Include\...`); `<...>` só para a biblioteca padrão [mec]. Zero warnings [mec].
- Valide todo `input` na inicialização e recuse o degenerado com `INIT_PARAMETERS_INCORRECT` e o porquê (período 1 que nunca dispara, janela menor que o maior período aceito). Nunca "conserte" valor inválido: recuse.
- Nunca declare compilação, teste ou backtest sem o JSON da ferramenta. Distinga erro de compilação, de execução, matemático, divergência de spec, melhoria e sugestão futura: só os quatro primeiros bloqueiam.

## 3. Indicador
- Matemática numa função pura num `.mqh` (Calculator): sem `input`, sem gráfico, recebe arrays e devolve valores. O `.mq5` só cuida de `OnInit`, `OnCalculate`, buffers, plots e desenho. Indicador e EA usam a **mesma** função; teste a equivalência.
- `OnCalculate`: use `prev_calculated`/`rates_total`; primeiro cálculo processa tudo, depois só a barra em formação e as novas [jul]. Retornar `0` força recálculo total. Indexação (série ou cronológica) consistente.
- Aquecimento: buffer = `EMPTY_VALUE` (não 0) até haver dado; a spec diz quando cada buffer fica válido; `PLOT_EMPTY_VALUE` coerente com o gravado [jul].
- Buffers e plots na ordem da SPEC (consumidores leem por índice: renumerar quebra contrato). Plot de vários buffers só é legível por `CopyBuffer` se começa no índice 0 sem `INDICATOR_CALCULATIONS` antes; dados antes, cálculo depois; para ler valor e desenhar outra coisa use buffer `DRAW_NONE` em índice estável.
- Os `DRAW_*` nativos não "ligam pontos" (alguns descartam valores repetidos): verifique por captura de tela. Degraus = objetos `OBJ_TREND`; limite às N barras recentes (input só de renderização), prefixo próprio e `ObjectsDeleteAll(0, prefixo)` em `OnDeinit` [jul].
- Limpe indicadores residuais do gráfico de teste (`ChartIndicatorsTotal/Delete`) antes de verificar desenho. Aceite visual = `ChartScreenShot` real; sem ela, NOT_VERIFIED.
- O indicador opera no timeframe do gráfico; timeframe "da estratégia" é conceito de EA.
- Corrigir defeito visual não altera a matemática (testes existentes confirmam).

## 4. Testes
- Teste = script em `Tests/<Nome>Tests.mq5` (molde `Test_Skeleton.mq5`) com `BfCheck(id, cond, detalhe)` / `BfCheckNear(id, obtido, esperado, tol, detalhe)` e `BfFinalizar()`. Ids como `F-1` (fórmula) ou `K-1` (risco) no nome do check. Resultado = JSON do `BfTest` em `FILE_COMMON`, nunca `Print`. `BfSkip(id, motivo)` registra o não verificável neste ambiente (conta à parte; nunca PASS).
- **Oráculo independente:** valor esperado do exemplo numérico da SPEC, de tabela à mão ou de implementação ingênua; escreva-o **antes** de ver a saída; nunca compare a função com ela mesma. Tolerância explícita; raiz de diferença quase nula perde precisão (derive `1e-9 + k·x·√ε` e force o ramo `max(0,…)`).
- Cada regra tem teste que **falha** se ela for violada. Casos de borda viram teste: janela vazia, histórico curto, parâmetro no limite, zero, sinal nulo.
- **Look-ahead:** mude só a barra 0 e prove que o resultado não muda.
- Máquina de estado (reversão pendente, entrada parcial, trava diária): teste de **sequência**, inclusive com reinício no meio. Cada validação de `OnInit`/`Iniciar()` tem teste de recusa.
- Vazamento ("undeleted dynamic objects", "leaked memory") ou erro de execução no diário reprova, mesmo com todos os checks PASS [mec]. Peça e núcleo testam-se com falsos (`CGatilhoFalso`, `CContaFalsa`, `CExecucaoFalsa`, `CHistoricoFalso`); o robô inteiro, por backtest com baseline.
- Terminal sem conexão: tick value, margem e saldo indisponíveis → `BfSkip` e valide no Strategy Tester. Teste de reinício exige dois processos reais. Teste **nunca** envia ordem real.
- Evidência: compilação = `verdict` do `bf-compile` (log, não exit code); testes = `bf-test`; sem regressão = `bf-baseline`. Item não verificável sai NOT_VERIFIED com motivo. Nunca ajuste a baseline para a regressão passar: só regrava com o "sim" do usuário.

## 5. Ambiente MT5 (fatos medidos)
- O exit code do MetaEditor não vale; vale a linha `Result:` do log (UTF-16 LE). Sem a linha = ERROR.
- Terminal, Tester e MetaEditor não rodam ao mesmo tempo na mesma pasta de dados. Use o **portable dedicado** (`C:\MT5_Bifrost`) e `bf-sync` (junctions; remover apaga só a junction). Tester exige conta configurada manualmente.
- `.ini` de script sem `Symbol=`/`Period=` (com `Symbol=` o terminal trava minutos).
- Preset do tester com **todos** os inputs; o terminal herda os da última execução por EA (`MQL5\Profiles\Tester\<EA>.set`). Modelo todos os ticks (`Model=0`) para lógica intrabar. Baseline de outro ambiente não é reproduzível aqui.
- `.ps1` com acento precisa de BOM UTF-8; `.mq5/.mqh` UTF-8 sem BOM.

## 6. Nomes (pt-BR)
- Identificadores, inputs, comentários e logs em português, sem acento em identificadores e inputs. Ficam em inglês: Stop Loss, Take Profit, ADX, ATR, Magic Number, Timeframe, Netting, Hedging, retcode, tick, spread. API do MQL5 não se traduz. Produto importado mantém os nomes que já tem.
- `C`+Nome (classe), `SBf`+Nome (struct), `ENUM_BF_...`/`BF_...`, membro `m_`, input `Inp`+Nome (unidade no nome se não óbvia: `InpDesvioMaximoPontos`), constante `BF_...`; arquivo = classe principal; teste `<Unidade>Tests.mq5`.
- **Distância de preço é percentual do preço de referência** (0–100; `distancia = ref × pct / 100`), nunca pontos; a SPEC nomeia a referência. Pontos só na interface com a API (`STOPS_LEVEL`, `FREEZE_LEVEL`, desvio). Exceção: `InpDesvioMaximoPontos`. Fração de Kelly é fração (`0.25`).
- `InpUsar...` mora no `.mq5`; peça não tem `if(usar)`. Inputs padrão do núcleo mantêm o nome (presets `.set`). Renomear input quebra `.set`: é mudança de versão.

## 7. Orientação a objeto (EA e biblioteca)
- Hierarquia de **2 níveis**: base abstrata do papel → concreta; nunca herdar de concreta. Toda base com **destrutor virtual** [mec]. Comportamento comum vai para função sem estado ou serviço do núcleo. Contrato substituível em teste (conta, execução, histórico) é abstrato + `...MT5` + falso.
- **Quem faz `new` é dono.** Peça entregue ao orquestrador passa a ser dele (destrói em `Finalizar()`; a receita não usa mais o ponteiro). Sem `delete` fora do dono; peça não destrói peça. `NULL` após `delete`. Preferir objeto automático.
- Sem exceções: inicialização e cálculo devolvem `bool`; o motivo vai ao logger com o `Nome()` da peça. Parâmetro inválido no construtor é validado em `Iniciar()` → `INIT_PARAMETERS_INCORRECT`.
- Membros privados `m_`; **nenhum `input` nem global em `.mqh` de peça** [mec]; constantes `#define`/`const`.
- Peça não inclui nem chama outra peça (só contratos, `Tipos.mqh`, serviços do `Iniciar()`) [mec]; só propõe, nunca opera [mec]. Recursos criados em `Iniciar()`, liberados no destrutor/`Finalizar()`.
- Toda decisão relevante é logada com o `Nome()` da peça, estável [jul].
