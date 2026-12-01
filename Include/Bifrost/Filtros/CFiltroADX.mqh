//+------------------------------------------------------------------+
//| CFiltroADX — filtro de força de tendência: linha principal do    |
//| ADX no shift 1; reprova se ADX < nível mínimo. Filtro NEUTRO     |
//| (não depende da direção do sinal). Sem dado (falha de CopyBuffer)|
//| reprova, com aviso (conservador).                                |
//| Spec: library/specs/CFiltroADX.md                                |
//+------------------------------------------------------------------+
#ifndef BF_CFILTROADX_MQH
#define BF_CFILTROADX_MQH

#include "..\Contratos\CFiltro.mqh"
#include "..\Nucleo\CLogger.mqh"

class CFiltroADX : public CFiltro
{
private:
   int               m_periodo;
   double            m_nivel;
   string            m_simbolo;
   ENUM_TIMEFRAMES   m_tf;
   int               m_handle;
   CLogger          *m_log;
   string            m_motivo;

public:
                     CFiltroADX(const int periodo, const double nivel_minimo)
                        : m_periodo(periodo), m_nivel(nivel_minimo), m_simbolo(""), m_tf(PERIOD_CURRENT), m_handle(INVALID_HANDLE), m_log(NULL), m_motivo("") {}
                    ~CFiltroADX() { if(m_handle != INVALID_HANDLE) { IndicatorRelease(m_handle); m_handle = INVALID_HANDLE; } }

   // @req R-ADX-001
   static bool       Aprova(const double adx, const double nivel_minimo) { return adx >= nivel_minimo; }

   // @req R-ADX-003
   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf)
   {
      m_log = svc.log; m_simbolo = simbolo; m_tf = tf;
      if(m_periodo < 1)
      {
         if(m_log != NULL) m_log.Erro(Nome(), StringFormat("periodo do ADX (%d) deve ser >= 1", m_periodo));
         return false;
      }
      m_handle = iADX(simbolo, tf, m_periodo);
      if(m_handle == INVALID_HANDLE)
      {
         if(m_log != NULL) m_log.Erro(Nome(), StringFormat("iADX invalido para %s (periodo %d)", simbolo, m_periodo));
         return false;
      }
      return true;
   }

   bool              Pronto() { return m_handle != INVALID_HANDLE && BarsCalculated(m_handle) > 0; }

   // Decisão como se a barra atual fosse a de `k` barras atrás (k = 0: agora). Sem dado: reprova com aviso.
   // @req R-ADX-001 R-ADX-002
   bool              AprovaNoDeslocamento(const int k)
   {
      double buf[];
      ArraySetAsSeries(buf, true);
      if(m_handle == INVALID_HANDLE || CopyBuffer(m_handle, 0, 1 + k, 1, buf) < 1)
      {
         m_motivo = "sem dado do ADX";
         if(m_log != NULL) m_log.Aviso(Nome(), StringFormat("CopyBuffer(ADX) falhou para %s: reprova (conservador)", m_simbolo));
         return false;
      }
      const bool ok = Aprova(buf[0], m_nivel);
      if(!ok) m_motivo = StringFormat("ADX %.2f abaixo do nivel minimo %.2f (mercado lateral)", buf[0], m_nivel);
      return ok;
   }

   // @req R-ADX-001 R-ADX-002
   virtual bool      Permitir(const SBfSinal &sinal, string &motivo)
   {
      m_motivo = "";
      if(AprovaNoDeslocamento(0)) return true;
      motivo = m_motivo;
      return false;
   }

   virtual string    Nome() { return "FiltroADX"; }
};

#endif
