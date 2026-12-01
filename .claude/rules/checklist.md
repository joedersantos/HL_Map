---
paths:
  - "**/.bf-so-o-revisor-le-este-arquivo"
---
# Checklist do bf-revisor (itens de julgamento)

Cada achado: `arquivo:linha`, o ID e a severidade. Sem evidência no código = NÃO VERIFICÁVEL, nunca OK.

**Look-ahead e dados**
- MQ-01 Sinal só de barra fechada; nenhuma decisão usa a barra 0.
- MQ-02 Uma avaliação por nova barra do timeframe efetivo.
- MQ-05 Séries com indexação consistente (`ArraySetAsSeries`), sem acesso fora do limite.
- MQ-06 Preços normalizados por tick size e dígitos.
- IND-01/02 `prev_calculated` respeitado; aquecimento com `EMPTY_VALUE`, não 0.
- IND-03/04 Buffers e plots na ordem da SPEC; objetos com prefixo e removidos em `OnDeinit`.
- IND-05 Mesma matemática do Calculator no indicador e no EA.

**Execução**
- TS-01 `ResultRetcode()` verificado em toda operação (parcial não é sucesso).
- TS-02 Volume: step para baixo, abaixo do mínimo não opera, máximo limita.
- TS-03 `STOPS_LEVEL`/`FREEZE_LEVEL` com a referência certa (modificação: compra→Bid, venda→Ask).
- TS-04 Só posições do próprio magic e símbolo.
- TS-05 Netting e hedging tratados de forma explícita.
- TS-06 Reversão = fechar, confirmar, só então abrir a oposta.
- TS-07 Filling e desvio configurados.
- TS-08 Margem conferida antes da ordem.
- TS-09 Estado pendente/persistente por conta + símbolo + magic.
- TS-10 Stop nativo em todo envio; stop nunca anda contra a posição.

**Risco**
- RK-01 Stop calculado antes do dimensionamento.
- RK-02 Travas aplicadas depois, sempre; a mão mínima nunca é reduzida por trava (ordem não sai, com Alert).
- RK-03 Kelly: histórico mínimo, fallback, balanceado ≤ 0 → mão mínima.
- RK-04 Estatísticas por posição, resultado líquido, por magic + símbolo.
- RK-05 Capital alocado, magic único com batimento.
- RK-06 Log do caminho do dimensionamento em toda entrada.

**Estrutura (EA e biblioteca)**
- OO-03/04/05 Peça não chama peça, sem `input`/global em peça, só propõe.
- Teste que sempre passa, oráculo copiado do código, parâmetro sem validação no `Iniciar()`, funcionalidade fora da SPEC.
