# ROBO — papéis, execução de ordens, risco

Só EA. Leia junto com `MQL5.md`. Em divergência vale o código de `Include/Bifrost` (não editável no produto). `[mec]`/`[jul]` como em `MQL5.md`.

## 1. Papéis e fluxo
Robô = **receita** que monta peças plugáveis sobre o núcleo (`COrquestrador`, `CExecucao`, `CConta`, `CEstatisticasOperacoes`, `CTravasRisco`, `CLogger`, `CNovaBarra`). Cada peça responde a uma pergunta e não conhece as outras.

| Papel | Contrato | Qtde |
|---|---|---|
| Gatilho (há entrada? compra/venda) | `CGatilho::Avaliar` | 1 |
| Filtro (permito este sinal?) | `CFiltro::Permitir(sinal, motivo)` | 0..N, todos permitem |
| Gestão de entrada (volume entra como?) | `CGestaoEntrada::Planejar/Acompanhar` (devolve parcelas; nunca envia) | 1 (padrão `CEntradaUnica`) |
| Stop inicial | `CStopInicial::Calcular` | 1, obrigatório |
| Manejo (alvo, trailing, breakeven, parcial) | `CManejo::Avaliar` (só propõe) | 0..N |
| Dimensionamento | `CDimensionamento::Calcular` (`false` = não operar, com o caminho no log) | 1 |

Stop vem antes do dimensionamento: o lote depende da distância do stop. `Avaliar` devolve `false` para erro de dados (≠ "sem sinal"); o sinal carrega a barra fechada que o gerou.

**Nova barra:** gatilho → filtros (o primeiro que nega **descarta**, com nome e motivo no log) → política de posição → stop → dimensionamento → travas → gestão de entrada → execução (retcode verificado, stop nativo junto). **Posição aberta** (tick ou barra, conforme a SPEC): cada manejo propõe; o orquestrador consolida (saída total prevalece; entre stops vale o mais protetor; stop nunca anda contra a posição; soma das parciais ≤ volume aberto); a execução aplica. `OnTradeTransaction` alimenta as estatísticas; `EventSetTimer` mantém o batimento do magic.

**Composição:** nenhuma peça inclui ou chama outra; `input` só no `.mq5`; ligar/desligar peça = a receita (não) a adicionar (exceção: Kelly, com fallback próprio); a receita só declara inputs, monta peças e delega eventos, sem regra de negócio. Peça nova nasce em `Include/<Produto>/` com o mesmo contrato; só vai ao catálogo com spec, testes e decisão. Receita: `Configurar(InpMagic, InpCapitalAlocadoPct, política)` → `DefinirGatilho/AdicionarFiltro/DefinirGestaoEntrada/DefinirStopInicial/DefinirDimensionamento` → `Iniciar(_Symbol,_Period)`; `Finalizar` em `OnDeinit`; `AoTick`; `AoTransacao`.

## 2. Execução (`CExecucao`)
- Toda operação lê `ResultRetcode()`; diferente de sucesso = falha (`DONE_PARTIAL` não é sucesso completo). Log com retcode, descrição, comentário e `GetLastError()` [mec]. Falha transitória não descarta o sinal em silêncio (§4).
- **Volume:** arredonda **para baixo** ao `SYMBOL_VOLUME_STEP`; abaixo do mínimo **não opera** (nunca sobe ao mínimo); acima do máximo limita; confira a margem (`OrderCalcMargin`) e, insuficiente, não opere. Entrada parcial: normalize cada parcela; a soma bate com o total aprovado [jul].
- **Stop nativo** em todo envio; nunca envie sem stop. Confira `STOPS_LEVEL` e `FREEZE_LEVEL` antes, com a referência certa: ordem nova, compra contra Ask e venda contra Bid; **modificação** de stop de posição, contra o preço de fechamento (compra→Bid, venda→Ask). Violou o mínimo: alargue até o mínimo e avise. O TP reenviado numa modificação também é validado. Stop nunca anda contra a posição [jul].
- **Isolamento:** só toca posição com o **seu** magic e símbolo; `InpMagic ≠ 0`, único por robô [mec].
- **Netting/hedging:** leia `ACCOUNT_MARGIN_MODE` no início. Hedging: mais de uma posição do magic quando a SPEC prevê uma é erro crítico (não abre, fecha nem reverte). Netting: no máximo uma posição por símbolo de qualquer dono; posição de outro magic → o robô não opera o símbolo (conta dedicada é requisito operacional a avisar). Parciais usam **uma única posição** com volumes rastreados (`PositionClosePartial`), igual nos dois modos.
- **Reversão** = duas operações: fechar → validar retcode → confirmar que a posição sumiu → recalcular risco → abrir a oposta; nunca ordem única de volume dobrado.
- **Filling** por `SYMBOL_FILLING_MODE` (FOK→IOC→RETURN) e `SetDeviationInPoints` [jul].
- Lógica de execução só vale com ordem simulada no Tester; o que exige servidor real fica NOT_VERIFIED. Nunca ordem real em teste.

## 3. Política de posição e pendência
`IGNORAR_SINAL` (oposto aberto → descarta) ou `REVERTER_APOS_FECHAR` (padrão). Sem confirmar o fechamento, o sinal fica **pendente** e é retomado na próxima **barra** (não por tick); sinal novo substitui o pendente; falha de envio mantém; "não operar" do dimensionamento, bloqueio de trava ou negativa de filtro **descartam** (perseguir o sinal entra tarde). Filtro de qualidade bloqueia só **abertura**, nunca fechar ou reverter. Posição mista (hedging) bloqueia novas entradas.

## 4. Persistência
Estado que sobrevive a reinício (pendente, entrada parcial, registro de magic) vai em `GlobalVariable` do terminal ou no histórico, nunca só em global do EA; nome único por **conta + símbolo + magic**; uma função grava memória e variável juntas; restaure no início e avise se restaurou algo; remova só em `REASON_REMOVE`. Estatísticas de operações vêm do histórico da conta (verdade), não de arquivo. Com `orq.Persistencia(true)` o pendente é restaurado se `idade ≤ 1 + InpPendenteValidadeBarras` barras; nunca persiste no tester.

## 5. Risco: ordem e dimensionamento
1. **Stop primeiro** (sem stop não há ordem) → 2. dimensionamento → 3. **travas depois, sempre**, qualquer que seja o dimensionamento → 4. volume ao step para baixo.
```
capital base = saldo × InpCapitalAlocadoPct / 100        (saldo, não patrimônio)
perda/lote  = (|entrada − stop| / tick size) × tick value
volume      = (capital base × risco%) / perda/lote  → para baixo ao step
```
Entrada parcial: o valor em risco vale para a **posição inteira**; a soma das perdas das parcelas até o stop inicial não passa dele. Risco > 0 exige distância de stop > 0 (valide no `Iniciar()`). Catálogo: `CDimLoteFixo`, `CDimPercentualFixo` (padrão e fallback), `CDimKelly`.

**Kelly balanceado.** Operação = posição encerrada (`DEAL_POSITION_ID`, filtrada por magic + símbolo; parciais = uma); resultado = lucro+swap+comissão. W = fração com resultado > 0 (zero conta como perda); R = ganho médio ÷ |perda média|; f = W − (1−W)/R (sem perdas f = W; sem ganhos f = −1).
1. Desligado → fallback `InpRiscoFallbackPct`. 2. N < `InpKellyHistoricoMinimo` → fallback (não calcula). 3. `f_longo`/`f_curto` das últimas min(N, período) operações. 4. `f_bal = (f_longo+f_curto)/2` (valores brutos). 5. `f_bal ≤ 0` → log (1× na transição) e a **mão mínima substitui** o volume. 6. risco = `f_bal × InpKellyFracao`; mão mínima é o piso quando f > 0. 7. Travas têm a palavra final, inclusive sobre a mão mínima.
Exemplo: longo W 0,45 R 2,0 → 0,175; curto W 0,40 R 1,8 → 0,067; bal 0,121; ×¼ = 3,02%. Saldo 100.000 × 40% = 40.000 → 1.208 em risco; trava de 2% → 800.
Mão mínima = `InpKellyLoteMinimo` (0 = `SYMBOL_VOLUME_MIN`; abaixo do mínimo ou negativa → `INIT_PARAMETERS_INCORRECT`; ao step para baixo). **Nunca é reduzida por trava:** se excede qualquer uma, a ordem não é enviada, sai `Alert` (≤ 1 por barra) com a trava e o parâmetro, motivo no log, sinal descartado. Log obrigatório por entrada: caminho (`KELLY`, `KELLY_NEGATIVO_MINIMO`, `FALLBACK:<motivo>`), N, W/R/f das duas janelas, f_bal, fração, risco final, volume antes e depois das travas. No `Iniciar()` reconstrua as estatísticas do histórico (`HistorySelect`) das últimas `PeriodoLongo` operações; no Tester o histórico começa vazio (fallback até acumular). **A baseline oficial roda com Kelly desligado ou % fixo.**
Testes obrigatórios (com `CHistoricoFalso`): abaixo do mínimo e desligado → fallback; W 0,5 R 2 → f 0,25; janela parcial; curto negativo; bal ≤ 0 → mão mínima (piso, recusa abaixo do mínimo, bloqueada por trava → sem ordem e Alert, log único); sem perdas e sem ganhos; parciais = uma operação; zero a zero = perda; reinício reconstrói; parcial não excede o risco; perda diária com flutuante bloqueia; arredondamento ao step; trava limitando volume.

## 6. Travas (`CTravasRisco`) — sempre aplicadas
| Trava | Regra |
|---|---|
| Risco por operação | % do capital base, pela distância do stop inicial; reduz o volume até caber |
| Perda diária do robô | Dia = hora do **servidor**; perda = resultado encerrado do dia **+ flutuante** das posições do robô; atingida → sem novas entradas até o dia seguinte (manejos seguem) |
| Volume do símbolo | step para baixo; < mínimo não opera; > máximo limita |
| Margem | livre insuficiente → não opera |
| Risco agregado (opcional `InpRiscoAgregadoMaxPct`, 0 = off) | risco aberto dos outros robôs vivos + o próprio + a entrada ≤ % do **saldo**; reduz até caber, abaixo do mínimo bloqueia |

`InpTravaRiscoBacktestOff` (padrão `false`) vale **só no Tester** (`MQL_TESTER`): fora dele é ignorado e o log avisa `TRAVA_BACKTEST_IGNORADA_FORA_DO_TESTER`. Ligado, perda diária, risco, margem e agregado não bloqueiam; cada violação vira `TRAVA_IGNORADA` e o `Finalizar` registra `TRAVA_BACKTEST_RESUMO`; o volume do símbolo segue valendo. **A baseline de qualquer robô roda com `false`.**

## 7. Vários robôs na conta
- **Magic único com batimento:** `Iniciar()` registra `BF.MAGIC.<magic>` (global do terminal) e atualiza a hora a cada minuto (`OnTimer`); outro robô com o mesmo magic e batimento recente **recusa iniciar** (`INIT_FAILED`); registro parado há minutos é abandonado e pode ser assumido; removido em `OnDeinit`.
- **Capital alocado** (`InpCapitalAlocadoPct`): dimensionamento e travas sobre `saldo × %`; padrão 100, reduza com mais de um robô. Estatísticas e perda diária são por robô (magic + símbolo).
- **Coordenação:** cada robô publica `BF.RISCO.<magic>` (perda até o stop atual; breakeven = 0; sem stop = risco máximo) e `BF.ALOC.<magic>`; só robôs **vivos** (batimento < 180 s) somam, nunca o próprio. Alocações > 100% avisam (log e `Alert`); `InpRecusarAlocacaoExcedida=true` recusa iniciar. As globais são do **terminal**, não da conta; dois robôs no mesmo tick podem não se ver (erro máximo: uma operação a mais, ainda limitada pela trava por operação).

## 8. Inputs padrão (não remover nem renomear; ficam no `.mq5`)
`InpMagic`=0 (**obrigatório alterar**, 0 é recusado) · `InpComentario` · `InpCapitalAlocadoPct`=100 · `InpUsarKelly`=true · `InpKellyPeriodoLongo`/`Curto`=100/40 · `InpKellyHistoricoMinimo`=40 · `InpKellyFracao`=0.25 · `InpKellyLoteMinimo`=0 · `InpRiscoFallbackPct`=1.0 · `InpRiscoMaximoOperacaoPct`=2.0 · `InpPerdaMaximaDiariaPct`=5.0 · `InpTravaRiscoBacktestOff`=false · `InpRiscoAgregadoMaxPct`=0 · `InpPendenteValidadeBarras`=1 · `InpRecusarAlocacaoExcedida`=false · `InpDesvioMaximoPontos`=10 · `InpNivelLog`=`BF_LOG_INFO`. Valores são padrões do template e podem mudar; o `bf-ready real` confere `InpMagic`≠0 e as travas. Os inputs de cada papel vêm no bloco da peça.
