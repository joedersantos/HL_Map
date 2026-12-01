//+------------------------------------------------------------------+
//| CFiltroAmplitude — filtro de amplitude: a maior High−Low entre   |
//| as N barras fechadas mais recentes contra o fechamento da última |
//| fechada × percentual/100; reprova se for menor. Filtro NEUTRO.   |
//| Sem dado suficiente reprova, com aviso.                          |
//| Spec: library/specs/CFiltroAmplitude.md                          |
//+------------------------------------------------------------------+
#ifndef BF_CFILTROAMPLITUDE_MQH
#define BF_CFILTROAMPLITUDE_MQH

#include "..\Contratos\CFiltro.mqh"
#include "..\Nucleo\CLogger.mqh"

class CFiltroAmplitude : public CFiltro
{
private:
   int               m_barras;
   double            m_pct;
   string            m_simbolo;
   ENUM_TIMEFRAMES   m_tf;
   CLogger          *m_log;
   string            m_motivo;

public:
                     CFiltroAmplitude(const int barras, const double percentual_minimo)
                        : m_barras(barras), m_pct(percentual_minimo), m_simbolo(""), m_tf(PERIOD_CURRENT), m_log(NULL), m_motivo("") {}

   // Séries em índice natural (0 = mais antiga; o último = barra em formação). Usa as `barras` fechadas antes da em formação.
   // false = séries menores que barras + 1 (sem dado).
   // @req R-AMP-001 R-AMP-002
   static bool       Aprova(const double &high[], const double &low[], const double &close[], const int barras, const double percentual)
   {
      const int count = barras + 1;
      if(barras < 1 || ArraySize(high) < count || ArraySize(low) < count || ArraySize(close) < count) return false;
      const double minima = close[count - 2] * (percentual / 100.0);
      double maior = 0.0;
      for(int i = 0; i < count - 1; i++)
         if(high[i] - low[i] > maior) maior = high[i] - low[i];
      return maior >= minima;
   }

   // @req R-AMP-003
   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf)
   {
      m_log = svc.log; m_simbolo = simbolo; m_tf = tf;
      if(m_barras < 1 || m_pct <= 0.0)
      {
         if(m_log != NULL) m_log.Erro(Nome(), StringFormat("parametros invalidos: barras=%d percentual_minimo=%.4f (barras >= 1, percentual > 0)", m_barras, m_pct));
         return false;
      }
      return true;
   }

   // @req R-AMP-001 R-AMP-002
   bool              AprovaNoDeslocamento(const int k)
   {
      const int count = m_barras + 1;
      double high[], low[], close[];
      ArraySetAsSeries(high, false); ArraySetAsSeries(low, false); ArraySetAsSeries(close, false);
      const int ch = CopyHigh(m_simbolo, m_tf, k, count, high);
      const int cl = CopyLow(m_simbolo, m_tf, k, count, low);
      const int cc = CopyClose(m_simbolo, m_tf, k, count, close);
      if(ch < count || cl < count || cc < count)
      {
         m_motivo = "historico insuficiente para a amplitude";
         if(m_log != NULL) m_log.Aviso(Nome(), StringFormat("historico insuficiente para amplitude em %s (H=%d L=%d C=%d, esperado %d): reprova (conservador)", m_simbolo, ch, cl, cc, count));
         return false;
      }
      const bool ok = Aprova(high, low, close, m_barras, m_pct);
      if(!ok) m_motivo = StringFormat("amplitude das ultimas %d barras abaixo de %.2f%% do preco (mercado lateral)", m_barras, m_pct);
      return ok;
   }

   // @req R-AMP-001 R-AMP-002
   virtual bool      Permitir(const SBfSinal &sinal, string &motivo)
   {
      m_motivo = "";
      if(AprovaNoDeslocamento(0)) return true;
      motivo = m_motivo;
      return false;
   }

   virtual string    Nome() { return "FiltroAmplitude"; }
};

#endif
