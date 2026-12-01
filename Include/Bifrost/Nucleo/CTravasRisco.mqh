//+------------------------------------------------------------------+
//| CTravasRisco — limites que NENHUMA peça ultrapassa (§7.6.3, P10).|
//| Aplicadas DEPOIS de qualquer dimensionamento (RK-02):            |
//|  1. perda máxima diária do robô (dia do servidor; fechadas do    |
//|     dia + prejuízo flutuante da posição aberta do robô)          |
//|  2. risco máximo por operação (% do capital base; reduz o volume)|
//|  3. volume do símbolo (máx., passo para BAIXO, mínimo: se ficar  |
//|     abaixo do mínimo NÃO opera — não sobe, TS-02)                |
//|  4. margem livre (TS-08)                                         |
//|  5. risco agregado da conta (B11, opcional): soma do risco aberto |
//|     dos outros robôs + o próprio + a nova entrada <= limite      |
//| BF-DEC-088: com TravaBacktestOff(true) E a conta no Strategy     |
//| Tester, as travas 1, 2, 4 e 5 NÃO bloqueiam nem reduzem: cada    |
//| violação vira uma linha TRAVA_IGNORADA no log. O volume do       |
//| símbolo (passo, máximo, mínimo) vale sempre: é validade da ordem.|
//| Com entrada parcial, o risco da posição inteira (parcelas somadas|
//| até o stop) não pode passar do valor em risco permitido.         |
//+------------------------------------------------------------------+
#ifndef BF_CTRAVASRISCO_MQH
#define BF_CTRAVASRISCO_MQH

#include "Tipos.mqh"
#include "CRisco.mqh"
#include "CConta.mqh"
#include "CEstatisticasOperacoes.mqh"
#include "CLogger.mqh"

class CTravasRisco
{
private:
   double                  m_risco_max_operacao_pct;
   double                  m_perda_max_diaria_pct;
   double                  m_risco_agregado_pct;   // 0 = desligada
   bool                    m_off_pedido;           // InpTravaRiscoBacktestOff (BF-DEC-088)
   bool                    m_off_ativo;            // pedido E conta no tester
   string                  m_ultima_trava;         // trava que limitou/bloqueou na última chamada (para o Alert da mão mínima)
   string                  m_ultimo_param;         // parâmetro a ajustar
   int                     m_ignoradas;            // violações ignoradas (estouros)
   double                  m_risco_max_pct;        // maior risco de entrada visto (% do capital base), só com a trava desligada
   double                  m_perda_dia_max_pct;    // maior perda do dia vista (% do capital base), idem
   CConta                 *m_conta;          // NÃO é dono
   CEstatisticasOperacoes *m_est;            // NÃO é dono
   CLogger                *m_log;            // NÃO é dono
   long                    m_magic;
   string                  m_simbolo;

public:
                     CTravasRisco(const double risco_max_operacao_pct, const double perda_max_diaria_pct)
                     : m_risco_max_operacao_pct(risco_max_operacao_pct), m_perda_max_diaria_pct(perda_max_diaria_pct), m_risco_agregado_pct(0.0),
                       m_off_pedido(false), m_off_ativo(false), m_ultima_trava(""), m_ultimo_param(""), m_ignoradas(0), m_risco_max_pct(0.0), m_perda_dia_max_pct(0.0),
                       m_conta(NULL), m_est(NULL), m_log(NULL), m_magic(0), m_simbolo("") {}

   string            Nome() const { return "TravasRisco"; }

   // false = parâmetro inválido (INIT_PARAMETERS_INCORRECT)
   bool              Iniciar(CConta *conta, CEstatisticasOperacoes *est, CLogger *log, const long magic, const string simbolo)
   {
      if(conta == NULL || est == NULL) return false;
      if(m_risco_max_operacao_pct <= 0.0 || m_risco_max_operacao_pct > 100.0) { if(log != NULL) log.Erro(Nome(), "InpRiscoMaximoOperacaoPct deve estar em (0, 100]"); return false; }
      if(m_perda_max_diaria_pct <= 0.0 || m_perda_max_diaria_pct > 100.0)     { if(log != NULL) log.Erro(Nome(), "InpPerdaMaximaDiariaPct deve estar em (0, 100]"); return false; }
      if(m_risco_agregado_pct < 0.0 || m_risco_agregado_pct > 100.0) { if(log != NULL) log.Erro(Nome(), "InpRiscoAgregadoMaxPct deve estar em [0, 100] (0 = desligado)"); return false; }
      m_conta = conta; m_est = est; m_log = log; m_magic = magic; m_simbolo = simbolo;
      m_off_ativo = false;
      if(m_off_pedido)
      {
         if(conta.EmTester())
         {
            m_off_ativo = true;
            if(log != NULL) log.Aviso(Nome(), "InpTravaRiscoBacktestOff LIGADO no Strategy Tester: as travas de risco NAO bloqueiam; cada entrada barrada vira TRAVA_IGNORADA (a baseline oficial usa false)");
         }
         else if(log != NULL)
            log.Aviso(Nome(), "TRAVA_BACKTEST_IGNORADA_FORA_DO_TESTER: InpTravaRiscoBacktestOff so vale no Strategy Tester; as travas continuam ativas");
      }
      return true;
   }

   // % do SALDO da conta (não do capital alocado). 0 = desligada (padrão).
   void              RiscoAgregadoMaxPct(const double pct) { m_risco_agregado_pct = pct; }
   double            RiscoAgregadoMaxPct() const { return m_risco_agregado_pct; }

   double            RiscoMaximoOperacaoPct() const { return m_risco_max_operacao_pct; }

   // BF-DEC-088: pedido de desligar as travas de risco. Só vale no Strategy Tester (decidido no Iniciar). Padrão false.
   void              TravaBacktestOff(const bool v) { m_off_pedido = v; }
   bool              BacktestOffAtivo() const { return m_off_ativo; }
   int               Ignoradas() const { return m_ignoradas; }
   double            RiscoMaxVistoPct() const { return m_risco_max_pct; }
   double            PerdaDiaMaxVistaPct() const { return m_perda_dia_max_pct; }
   // Trava que limitou ou bloqueou na última chamada de Aplicar/AplicarAgregado ("" = nenhuma) e o parâmetro a ajustar
   string            UltimaTrava() const { return m_ultima_trava; }
   string            UltimoParametro() const { return m_ultimo_param; }
   string            Resumo() const
   {
      return StringFormat("TRAVA_BACKTEST_RESUMO;estouros=%d;risco_max_pct=%.4f;perda_dia_max_pct=%.4f", m_ignoradas, m_risco_max_pct, m_perda_dia_max_pct);
   }

   // Perda do dia do robô (positiva = prejuízo). Dia = do horário do servidor.
   double            PerdaDoDia()
   {
      const datetime inicio = CRisco::InicioDoDia(m_conta.HoraServidor());
      double resultado = m_est.ResultadoDesde(inicio);
      SBfPosicao p;
      if(m_conta.Posicao(m_magic, m_simbolo, p) && p.existe) resultado += p.lucro_flutuante;
      return -resultado;
   }

   // BF-DEC-088: com a trava desligada (só no tester) a violação não bloqueia nem reduz; vira uma linha TRAVA_IGNORADA
   void              Ignorar(const string trava, const string parametro, const double volume, const double permitido, const string motivo)
   {
      m_ignoradas++;
      if(m_log != NULL)
         m_log.Info(Nome(), StringFormat("TRAVA_IGNORADA;trava=%s;parametro=%s;volume=%.4f;permitido=%.4f;motivo=%s", trava, parametro, volume, permitido, motivo));
   }
   void              Marcar(const string trava, const string parametro)
   {
      if(m_ultima_trava == "") { m_ultima_trava = trava; m_ultimo_param = parametro; }
   }

   // Travas 1..4. true = pode operar com `volume_final`; false = bloqueio (motivo preenchido).
   bool              Aplicar(const SBfContextoDimensionamento &ctx, const double volume_sugerido, double &volume_final, string &motivo)
   {
      volume_final = 0.0; motivo = ""; m_ultima_trava = ""; m_ultimo_param = "";
      if(volume_sugerido <= 0.0) { motivo = "BLOQUEIO:volume sugerido <= 0"; return false; }

      // 1. perda diária (inclui o flutuante)
      const double limite_dia = ctx.capital_base * m_perda_max_diaria_pct / 100.0;
      const double perda_dia = PerdaDoDia();
      if(m_off_ativo && ctx.capital_base > 0.0) m_perda_dia_max_pct = MathMax(m_perda_dia_max_pct, perda_dia / ctx.capital_base * 100.0);
      if(perda_dia >= limite_dia)
      {
         const string m = StringFormat("perda diaria %.2f >= limite %.2f (%.2f%% de %.2f)", perda_dia, limite_dia, m_perda_max_diaria_pct, ctx.capital_base);
         if(!m_off_ativo) { Marcar("PERDA_DIARIA", "InpPerdaMaximaDiariaPct"); motivo = "BLOQUEIO:" + m; return false; }
         Ignorar("PERDA_DIARIA", "InpPerdaMaximaDiariaPct", volume_sugerido, 0.0, m);
      }

      // 2. risco máximo por operação
      double volume = volume_sugerido;
      const double perda_lote = CRisco::PerdaPorLote(ctx);
      if(perda_lote <= 0.0) { Marcar("STOP_INICIAL", "stop inicial (distancia = 0 ou dados do simbolo)"); motivo = "BLOQUEIO:perda por lote invalida (stop = entrada ou dados do simbolo)"; return false; }
      const double valor_max = ctx.capital_base * m_risco_max_operacao_pct / 100.0;
      const double vol_risco = CRisco::ArredondarBaixo(valor_max / perda_lote, ctx.vol_step);
      if(volume > vol_risco)
      {
         if(!m_off_ativo) { Marcar("RISCO_OPERACAO", "InpRiscoMaximoOperacaoPct"); volume = vol_risco; }
         else Ignorar("RISCO_OPERACAO", "InpRiscoMaximoOperacaoPct", volume, vol_risco,
                      StringFormat("risco do volume %.2f > maximo %.2f (%.2f%% de %.2f)", volume * perda_lote, valor_max, m_risco_max_operacao_pct, ctx.capital_base));
      }

      // 3. volume do símbolo (validade da ordem: vale mesmo com a trava desligada)
      if(volume > ctx.vol_max) { Marcar("VOLUME_SIMBOLO", "volume maximo do simbolo (SYMBOL_VOLUME_MAX)"); volume = ctx.vol_max; }
      volume = CRisco::ArredondarBaixo(volume, ctx.vol_step);
      if(volume < ctx.vol_min - 1e-12)
      {
         Marcar("VOLUME_SIMBOLO", "volume minimo do simbolo (SYMBOL_VOLUME_MIN)");
         motivo = StringFormat("BLOQUEIO:volume %.4f abaixo do minimo %.4f (nao sobe para o minimo)", volume, ctx.vol_min);
         return false;
      }

      // 4. margem
      const double margem = m_conta.MargemNecessaria(m_simbolo, ctx.direcao, volume, ctx.preco_entrada);
      if(margem < 0.0) { Marcar("MARGEM", "margem da conta (indisponivel)"); motivo = "BLOQUEIO:margem indisponivel"; return false; }
      if(margem > m_conta.MargemLivre())
      {
         const string m = StringFormat("margem necessaria %.2f > margem livre %.2f", margem, m_conta.MargemLivre());
         if(!m_off_ativo) { Marcar("MARGEM", "margem livre da conta"); motivo = "BLOQUEIO:" + m; return false; }
         Ignorar("MARGEM", "margem livre da conta", volume, 0.0, m);
      }

      volume_final = volume;
      if(m_off_ativo && ctx.capital_base > 0.0) m_risco_max_pct = MathMax(m_risco_max_pct, volume * perda_lote / ctx.capital_base * 100.0);
      if(volume < volume_sugerido - 1e-12)
      {
         Marcar("VOLUME_SIMBOLO", "passo do volume do simbolo (SYMBOL_VOLUME_STEP)");
         motivo = StringFormat("LIMITADO:%.4f -> %.4f", volume_sugerido, volume);
      }
      return true;
   }

   // Trava 5 (R-COORD-05): reduz `volume` até a nova entrada caber na folga do limite agregado
   // (saldo × limite − risco dos outros − risco já aberto do próprio). Abaixo do mínimo: bloqueia (não sobe).
   bool              AplicarAgregado(const SBfContextoDimensionamento &ctx, const double saldo, const double risco_outros, const double risco_proprio, double &volume, string &motivo)
   {
      motivo = "";
      if(m_risco_agregado_pct <= 0.0) return true;
      if(volume <= 0.0) { volume = 0.0; motivo = "BLOQUEIO:volume <= 0 no risco agregado"; return false; }
      const double perda_lote = CRisco::PerdaPorLote(ctx);
      if(perda_lote <= 0.0) { volume = 0.0; Marcar("STOP_INICIAL", "stop inicial (distancia = 0 ou dados do simbolo)"); motivo = "BLOQUEIO:perda por lote invalida (risco agregado)"; return false; }
      const double limite = saldo * m_risco_agregado_pct / 100.0;
      const double folga = limite - risco_outros - risco_proprio;
      if(folga <= 0.0)
      {
         const string m = StringFormat("risco agregado %.2f (outros %.2f + proprio %.2f) >= limite %.2f (%.2f%% de %.2f)", risco_outros + risco_proprio, risco_outros, risco_proprio, limite, m_risco_agregado_pct, saldo);
         if(m_off_ativo) { Ignorar("RISCO_AGREGADO", "InpRiscoAgregadoMaxPct", volume, 0.0, m); return true; }
         Marcar("RISCO_AGREGADO", "InpRiscoAgregadoMaxPct");
         volume = 0.0;
         motivo = "BLOQUEIO:" + m;
         return false;
      }
      const double cabe = CRisco::ArredondarBaixo(folga / perda_lote, ctx.vol_step);
      if(cabe >= volume - 1e-12) return true;
      if(m_off_ativo)
      {
         Ignorar("RISCO_AGREGADO", "InpRiscoAgregadoMaxPct", volume, cabe, StringFormat("folga %.2f comporta %.4f lote (limite %.2f)", folga, cabe, limite));
         return true;
      }
      Marcar("RISCO_AGREGADO", "InpRiscoAgregadoMaxPct");
      if(cabe < ctx.vol_min - 1e-12)
      {
         const double pedido = volume;
         volume = 0.0;
         motivo = StringFormat("BLOQUEIO:risco agregado: folga %.2f comporta %.4f lote, abaixo do minimo %.4f (pedido %.4f; nao sobe para o minimo)", folga, cabe, ctx.vol_min, pedido);
         return false;
      }
      motivo = StringFormat("LIMITADO:risco agregado %.4f -> %.4f (folga %.2f de limite %.2f)", volume, cabe, folga, limite);
      volume = cabe;
      return true;
   }

   // Entrada parcial: o risco da POSIÇÃO INTEIRA (cada parcela pelo seu preço planejado até o stop inicial)
   // não pode passar de `risco_permitido` (moeda da conta). Reduz proporcionalmente; abaixo do mínimo => bloqueia.
   bool              LimitarParcelas(const SBfContextoDimensionamento &ctx, const double risco_permitido, SBfOrdemEntrada &ordens[], string &motivo)
   {
      motivo = "";
      const int n = ArraySize(ordens);
      if(n == 0) { motivo = "BLOQUEIO:nenhuma parcela planejada"; return false; }
      double risco_total = 0.0;
      for(int i = 0; i < n; i++)
      {
         const double preco = (ordens[i].preco_planejado > 0.0) ? ordens[i].preco_planejado : ctx.preco_entrada;
         risco_total += ordens[i].volume * CRisco::PerdaPorLote(preco, ctx.preco_stop, ctx.tamanho_tick, ctx.valor_tick);
      }
      if(risco_total <= risco_permitido + 1e-9)
      {
         for(int i = 0; i < n; i++)    // ainda garante passo/mínimo de cada parcela
         {
            ordens[i].volume = CRisco::ArredondarBaixo(MathMin(ordens[i].volume, ctx.vol_max), ctx.vol_step);
            if(ordens[i].volume < ctx.vol_min - 1e-12) { motivo = "BLOQUEIO:parcela abaixo do minimo do simbolo"; return false; }
         }
         return true;
      }
      const double fator = risco_permitido / risco_total;
      for(int i = 0; i < n; i++)
      {
         ordens[i].volume = CRisco::ArredondarBaixo(ordens[i].volume * fator, ctx.vol_step);
         if(ordens[i].volume < ctx.vol_min - 1e-12) { motivo = "BLOQUEIO:parcela abaixo do minimo apos limitar o risco da posicao"; return false; }
      }
      motivo = StringFormat("LIMITADO:risco das parcelas %.2f > permitido %.2f (fator %.4f)", risco_total, risco_permitido, fator);
      return true;
   }
};

#endif
