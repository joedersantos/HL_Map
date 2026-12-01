//+------------------------------------------------------------------+
//| CDimKelly — Kelly balanceado (§7.6.2, D12/D13/D16).              |
//|  1. desligado                      -> fallback em % fixo         |
//|  2. N < histórico mínimo           -> fallback (Kelly NÃO é      |
//|                                       calculado)                 |
//|  3. f_longo = f das últimas min(N, longo) operações  (opção A)   |
//|     f_curto = f das últimas min(N, curto) operações              |
//|  4. f_balanceado = (f_longo + f_curto) ÷ 2   (valores brutos)    |
//|  5. f_balanceado <= 0              -> a MÃO MÍNIMA substitui o   |
//|     volume do Kelly (BF-DEC-087); log uma vez na transição; as   |
//|     travas continuam valendo (a peça só sinaliza UsouMaoMinima)  |
//|  6. risco = f_balanceado × fração; volume pela conversão do      |
//|     §7.6.1 sobre o capital base; a mão mínima é o PISO           |
//| Mão mínima = InpKellyLoteMinimo (0 = SYMBOL_VOLUME_MIN), para    |
//| baixo ao passo.                                                  |
//| O detalhe devolvido traz o caminho (KELLY | FALLBACK:<motivo> | |
//| KELLY_NEGATIVO_MINIMO | NAO_OPERA:<motivo>) e todos os números   |
//| exigidos no log (RK-06).                                         |
//| O liga/desliga e o fallback são parâmetros desta peça (não há    |
//| troca de peça).                                                  |
//+------------------------------------------------------------------+
#ifndef BF_CDIMKELLY_MQH
#define BF_CDIMKELLY_MQH

#include "..\Contratos\CDimensionamento.mqh"
#include "..\Nucleo\CRisco.mqh"
#include "..\Nucleo\CLogger.mqh"
#include "..\Nucleo\CEstatisticasOperacoes.mqh"

class CDimKelly : public CDimensionamento
{
private:
   bool                     m_usar;
   int                      m_periodo_longo;
   int                      m_periodo_curto;
   int                      m_historico_minimo;
   double                   m_fracao;
   double                   m_risco_fallback_pct;
   CLogger                 *m_log;
   CEstatisticasOperacoes  *m_est;
   string                   m_caminho;        // KELLY | FALLBACK | KELLY_NEGATIVO_MINIMO | NAO_OPERA (última chamada)
   double                   m_risco_pct;      // risco aplicado na última chamada (% do capital base)
   double                   m_lote_minimo;    // InpKellyLoteMinimo: 0 = SYMBOL_VOLUME_MIN
   bool                     m_negativo;       // último f_balanceado calculado foi <= 0 (log só na transição)
   bool                     m_mao_minima;     // o volume da última chamada é a mão mínima

   // Mão mínima: parâmetro (ou SYMBOL_VOLUME_MIN), para baixo ao passo, nunca abaixo do mínimo do símbolo.
   // Não é limitada ao volume máximo: se exceder, a trava de volume bloqueia (BF-DEC-087).
   double            MaoMinima(const SBfContextoDimensionamento &ctx) const
   {
      double v = (m_lote_minimo > 0.0) ? m_lote_minimo : ctx.vol_min;
      v = CRisco::ArredondarBaixo(v, ctx.vol_step);
      if(v < ctx.vol_min - 1e-12) v = ctx.vol_min;
      return v;
   }

   bool              Fallback(const string motivo, const SBfContextoDimensionamento &ctx, double &volume, string &detalhe)
   {
      const double perda_lote = CRisco::PerdaPorLote(ctx);
      if(perda_lote <= 0.0) { m_caminho = "NAO_OPERA"; detalhe = "NAO_OPERA:perda por lote invalida (stop = entrada ou dados do simbolo)"; return false; }
      const double valor_risco = ctx.capital_base * m_risco_fallback_pct / 100.0;
      volume = CRisco::VolumeParaRisco(valor_risco, ctx);
      m_caminho = "FALLBACK"; m_risco_pct = m_risco_fallback_pct;
      detalhe = StringFormat("FALLBACK:%s;risco=%.4f%%;valor_risco=%.2f;perda_lote=%.2f;volume=%.4f", motivo, m_risco_fallback_pct, valor_risco, perda_lote, volume);
      return true;
   }

public:
                     CDimKelly(const bool usar, const int periodo_longo, const int periodo_curto, const int historico_minimo,
                               const double fracao, const double risco_fallback_pct)
                     : m_usar(usar), m_periodo_longo(periodo_longo), m_periodo_curto(periodo_curto), m_historico_minimo(historico_minimo),
                       m_fracao(fracao), m_risco_fallback_pct(risco_fallback_pct), m_log(NULL), m_est(NULL), m_caminho(""), m_risco_pct(0.0),
                       m_lote_minimo(0.0), m_negativo(false), m_mao_minima(false) {}

   string            Caminho() const { return m_caminho; }
   double            RiscoAplicadoPct() const { return m_risco_pct; }
   // InpKellyLoteMinimo (BF-DEC-087): 0 = SYMBOL_VOLUME_MIN; positivo abaixo dele é recusado no Iniciar.
   void              LoteMinimo(const double lotes) { m_lote_minimo = lotes; }
   virtual bool      UsouMaoMinima() { return m_mao_minima; }

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf)
   {
      m_log = svc.log; m_est = svc.estatisticas;
      if(m_risco_fallback_pct <= 0.0 || m_risco_fallback_pct > 100.0) { if(m_log != NULL) m_log.Erro(Nome(), "InpRiscoFallbackPct deve estar em (0, 100]"); return false; }
      if(m_usar)
      {
         if(m_periodo_curto < 1)                        { if(m_log != NULL) m_log.Erro(Nome(), "InpKellyPeriodoCurto deve ser >= 1"); return false; }
         if(m_periodo_longo < m_periodo_curto)          { if(m_log != NULL) m_log.Erro(Nome(), "InpKellyPeriodoLongo deve ser >= InpKellyPeriodoCurto"); return false; }
         if(m_historico_minimo < 1)                     { if(m_log != NULL) m_log.Erro(Nome(), "InpKellyHistoricoMinimo deve ser >= 1"); return false; }
         if(m_fracao <= 0.0 || m_fracao > 1.0)          { if(m_log != NULL) m_log.Erro(Nome(), "InpKellyFracao deve estar em (0, 1]"); return false; }
         if(m_est == NULL)                              { if(m_log != NULL) m_log.Erro(Nome(), "Kelly ligado exige as estatisticas de operacoes"); return false; }
         if(m_lote_minimo < 0.0)                        { if(m_log != NULL) m_log.Erro(Nome(), "InpKellyLoteMinimo deve ser >= 0 (0 = SYMBOL_VOLUME_MIN)"); return false; }
         if(m_lote_minimo > 0.0 && svc.conta != NULL)
         {
            SBfInfoSimbolo info;
            if(svc.conta.InfoSimbolo(simbolo, info) && m_lote_minimo < info.vol_min - 1e-12)
            {
               if(m_log != NULL) m_log.Erro(Nome(), StringFormat("InpKellyLoteMinimo %.4f abaixo do SYMBOL_VOLUME_MIN %.4f de %s", m_lote_minimo, info.vol_min, simbolo));
               return false;
            }
         }
      }
      return true;
   }

   virtual bool      Calcular(const SBfContextoDimensionamento &ctx, double &volume, string &detalhe)
   {
      volume = 0.0; m_risco_pct = 0.0; m_mao_minima = false;
      if(!m_usar) return Fallback("desligado", ctx, volume, detalhe);

      const int n = m_est.Total();
      if(n < m_historico_minimo)
         return Fallback(StringFormat("historico %d < minimo %d", n, m_historico_minimo), ctx, volume, detalhe);

      SBfEstatisticaJanela longa, curta;
      m_est.Janela(MathMin(n, m_periodo_longo), longa);      // opção A: com N < longo, usa todas as N
      m_est.Janela(MathMin(n, m_periodo_curto), curta);
      const double f_bal = (longa.kelly + curta.kelly) / 2.0;

      const string nums = StringFormat("N=%d;longo(n=%d,W=%.4f,R=%.4f,f=%.4f);curto(n=%d,W=%.4f,R=%.4f,f=%.4f);f_bal=%.4f;fracao=%.4f",
                                       n, longa.n, longa.taxa_acerto, longa.payoff, longa.kelly,
                                       curta.n, curta.taxa_acerto, curta.payoff, curta.kelly, f_bal, m_fracao);
      const double perda_lote = CRisco::PerdaPorLote(ctx);
      if(perda_lote <= 0.0) { m_caminho = "NAO_OPERA"; detalhe = "NAO_OPERA:perda por lote invalida;" + nums; return false; }
      const double piso = MaoMinima(ctx);

      if(f_bal <= 0.0)
      {
         // BF-DEC-087 (substitui a BF-DEC-074): sem vantagem estatística, opera a mão mínima — que as travas ainda podem barrar
         if(!m_negativo && m_log != NULL)
            m_log.Aviso(Nome(), StringFormat("f_balanceado <= 0 (%.4f): sem vantagem estatistica; o volume do Kelly e substituido pela mao minima %.4f ate f_balanceado voltar a ser > 0 (as travas continuam valendo)", f_bal, piso));
         m_negativo = true;
         volume = piso; m_mao_minima = true;
         m_caminho = "KELLY_NEGATIVO_MINIMO";
         m_risco_pct = (ctx.capital_base > 0.0) ? volume * perda_lote / ctx.capital_base * 100.0 : 0.0;
         detalhe = StringFormat("KELLY_NEGATIVO_MINIMO:%s;mao_minima=%.4f;risco=%.4f%%;perda_lote=%.2f;volume=%.4f", nums, piso, m_risco_pct, perda_lote, volume);
         return true;
      }
      m_negativo = false;

      const double risco = f_bal * m_fracao;                       // fração do capital base
      const double valor_risco = ctx.capital_base * risco;
      volume = CRisco::VolumeParaRisco(valor_risco, ctx);
      bool piso_aplicado = false;
      if(volume < piso - 1e-12) { volume = piso; piso_aplicado = true; m_mao_minima = true; }   // a mão mínima é o piso do Kelly
      m_caminho = "KELLY"; m_risco_pct = risco * 100.0;
      detalhe = StringFormat("KELLY:%s;risco=%.4f%%;valor_risco=%.2f;perda_lote=%.2f;volume=%.4f;piso_aplicado=%d", nums, m_risco_pct, valor_risco, perda_lote, volume, piso_aplicado ? 1 : 0);
      return true;
   }

   virtual string    Nome() { return "DimKelly"; }
};

#endif
