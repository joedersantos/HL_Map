//+------------------------------------------------------------------+
//| CFiltroATR — filtro de volatilidade: o ATR do shift 1 contra a   |
//| média dos ATR dos shifts 1..N (incluindo o atual); reprova se    |
//| ATR < média × percentual/100. Filtro NEUTRO. Sem dado suficiente |
//| reprova, com aviso.                                              |
//| Spec: library/specs/CFiltroATR.md                                |
//+------------------------------------------------------------------+
#ifndef BF_CFILTROATR_MQH
#define BF_CFILTROATR_MQH

#include "..\Contratos\CFiltro.mqh"
#include "..\Nucleo\CLogger.mqh"

class CFiltroATR : public CFiltro
{
private:
   int               m_periodo;
   int               m_media;           // nº de ATR da média (shifts 1..N)
   double            m_pct;
   string            m_simbolo;
   ENUM_TIMEFRAMES   m_tf;
   int               m_handle;
   CLogger          *m_log;
   string            m_motivo;

public:
                     CFiltroATR(const int periodo, const int periodo_media, const double percentual_minimo)
                        : m_periodo(periodo), m_media(periodo_media), m_pct(percentual_minimo), m_simbolo(""), m_tf(PERIOD_CURRENT),
                          m_handle(INVALID_HANDLE), m_log(NULL), m_motivo("") {}
                    ~CFiltroATR() { if(m_handle != INVALID_HANDLE) { IndicatorRelease(m_handle); m_handle = INVALID_HANDLE; } }

   // atr[0] = ATR do shift 1 (o "atual"); atr[0..n-1] = shifts 1..n. false = série menor que n (sem dado).
   // @req R-ATR-001 R-ATR-002
   static bool       Aprova(const double &atr[], const int n, const double percentual)
   {
      if(n < 1 || ArraySize(atr) < n) return false;
      double soma = 0.0;
      for(int i = 0; i < n; i++) soma += atr[i];
      return atr[0] >= (soma / n) * (percentual / 100.0);
   }

   // @req R-ATR-003
   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf)
   {
      m_log = svc.log; m_simbolo = simbolo; m_tf = tf;
      if(m_periodo < 1 || m_media < 1 || m_pct <= 0.0)
      {
         if(m_log != NULL) m_log.Erro(Nome(), StringFormat("parametros invalidos: periodo=%d periodo_media=%d percentual_minimo=%.2f (periodos >= 1, percentual > 0)", m_periodo, m_media, m_pct));
         return false;
      }
      m_handle = iATR(simbolo, tf, m_periodo);
      if(m_handle == INVALID_HANDLE)
      {
         if(m_log != NULL) m_log.Erro(Nome(), StringFormat("iATR invalido para %s (periodo %d)", simbolo, m_periodo));
         return false;
      }
      return true;
   }

   bool              Pronto() { return m_handle != INVALID_HANDLE && BarsCalculated(m_handle) > 0; }

   // @req R-ATR-001 R-ATR-002
   bool              AprovaNoDeslocamento(const int k)
   {
      double buf[];
      ArraySetAsSeries(buf, true);
      const int copiados = (m_handle == INVALID_HANDLE) ? -1 : CopyBuffer(m_handle, 0, 1 + k, m_media, buf);
      if(copiados < m_media)
      {
         m_motivo = "historico de ATR insuficiente";
         if(m_log != NULL) m_log.Aviso(Nome(), StringFormat("historico insuficiente de ATR para %s (copiado=%d esperado=%d): reprova (conservador)", m_simbolo, copiados, m_media));
         return false;
      }
      const bool ok = Aprova(buf, m_media, m_pct);
      if(!ok) m_motivo = StringFormat("ATR %.5f abaixo de %.1f%% da media (volatilidade baixa)", buf[0], m_pct);
      return ok;
   }

   // @req R-ATR-001 R-ATR-002
   virtual bool      Permitir(const SBfSinal &sinal, string &motivo)
   {
      m_motivo = "";
      if(AprovaNoDeslocamento(0)) return true;
      motivo = m_motivo;
      return false;
   }

   virtual string    Nome() { return "FiltroATR"; }
};

#endif
