//+------------------------------------------------------------------+
//| CDimPercentualFixo — arrisca X% do capital base por operação.    |
//|   valor em risco = capital base × X%                             |
//|   volume = valor em risco ÷ perda por lote (pela distância do    |
//|            stop inicial), arredondado PARA BAIXO ao passo.       |
//| É o que o HiLo faz hoje e o fallback do Kelly.                   |
//+------------------------------------------------------------------+
#ifndef BF_CDIMPERCENTUALFIXO_MQH
#define BF_CDIMPERCENTUALFIXO_MQH

#include "..\Contratos\CDimensionamento.mqh"
#include "..\Nucleo\CRisco.mqh"
#include "..\Nucleo\CLogger.mqh"

class CDimPercentualFixo : public CDimensionamento
{
private:
   double            m_risco_pct;
   CLogger          *m_log;

public:
                     CDimPercentualFixo(const double risco_pct) : m_risco_pct(risco_pct), m_log(NULL) {}

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf)
   {
      m_log = svc.log;
      if(m_risco_pct <= 0.0 || m_risco_pct > 100.0) { if(m_log != NULL) m_log.Erro(Nome(), "risco % deve estar em (0, 100]"); return false; }
      return true;
   }

   virtual bool      Calcular(const SBfContextoDimensionamento &ctx, double &volume, string &detalhe)
   {
      volume = 0.0;
      const double perda_lote = CRisco::PerdaPorLote(ctx);
      if(perda_lote <= 0.0) { detalhe = "NAO_OPERA:perda por lote invalida (stop = entrada ou dados do simbolo)"; return false; }
      const double valor_risco = ctx.capital_base * m_risco_pct / 100.0;
      volume = CRisco::VolumeParaRisco(valor_risco, ctx);
      detalhe = StringFormat("PERCENTUAL_FIXO:risco=%.4f%%;valor_risco=%.2f;perda_lote=%.2f;volume=%.4f", m_risco_pct, valor_risco, perda_lote, volume);
      return true;
   }

   virtual string    Nome() { return "DimPercentualFixo"; }
};

#endif
