//+------------------------------------------------------------------+
//| CDimLoteFixo — volume fixo por operação (testes, prototipação).  |
//| Não considera risco: as travas ainda limitam (P10).              |
//+------------------------------------------------------------------+
#ifndef BF_CDIMLOTEFIXO_MQH
#define BF_CDIMLOTEFIXO_MQH

#include "..\Contratos\CDimensionamento.mqh"
#include "..\Nucleo\CLogger.mqh"

class CDimLoteFixo : public CDimensionamento
{
private:
   double            m_volume;
   CLogger          *m_log;

public:
                     CDimLoteFixo(const double volume) : m_volume(volume), m_log(NULL) {}

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf)
   {
      m_log = svc.log;
      if(m_volume <= 0.0) { if(m_log != NULL) m_log.Erro(Nome(), "volume fixo deve ser > 0"); return false; }
      return true;
   }

   virtual bool      Calcular(const SBfContextoDimensionamento &ctx, double &volume, string &detalhe)
   {
      volume = m_volume;
      detalhe = StringFormat("LOTE_FIXO:volume=%.4f", volume);
      return true;
   }

   virtual string    Nome() { return "DimLoteFixo"; }
};

#endif
