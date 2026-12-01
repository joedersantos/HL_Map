//+------------------------------------------------------------------+
//| CFiltroHorario — permite entradas só numa janela de horas do     |
//| servidor. Filtro NEUTRO (não depende da direção do sinal).       |
//| Hora da entrada = abertura da barra seguinte à do sinal.         |
//| Janela [inicio, fim): inicio < fim; se inicio > fim, atravessa a |
//| meia-noite; inicio == fim é inválido.                            |
//| Spec: library/specs/CFiltroHorario.md                            |
//+------------------------------------------------------------------+
#ifndef BF_CFILTROHORARIO_MQH
#define BF_CFILTROHORARIO_MQH

#include "..\Contratos\CFiltro.mqh"
#include "..\Nucleo\CLogger.mqh"

class CFiltroHorario : public CFiltro
{
private:
   int               m_inicio;
   int               m_fim;
   int               m_segundos_barra;
   CLogger          *m_log;

public:
                     CFiltroHorario(const int hora_inicio, const int hora_fim)
                     : m_inicio(hora_inicio), m_fim(hora_fim), m_segundos_barra(0), m_log(NULL) {}

   // Regra pura (oráculo testável)
   // @req R-FIL-001 R-FIL-002
   static bool       DentroDaJanela(const int hora, const int inicio, const int fim)
   {
      if(inicio < fim) return (hora >= inicio && hora < fim);
      return (hora >= inicio || hora < fim);          // atravessa a meia-noite
   }

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf)
   {
      m_log = svc.log;
      if(m_inicio < 0 || m_inicio > 23 || m_fim < 0 || m_fim > 23) { if(m_log != NULL) m_log.Erro(Nome(), "InpHoraInicio/InpHoraFim devem estar em [0, 23]"); return false; }
      if(m_inicio == m_fim) { if(m_log != NULL) m_log.Erro(Nome(), "InpHoraInicio nao pode ser igual a InpHoraFim (janela vazia)"); return false; }
      m_segundos_barra = PeriodSeconds(tf);
      return true;
   }

   // @req R-FIL-001 R-FIL-002 R-FIL-003
   virtual bool      Permitir(const SBfSinal &sinal, string &motivo)
   {
      const datetime hora_entrada = sinal.tempo_barra + m_segundos_barra;
      MqlDateTime t;
      TimeToStruct(hora_entrada, t);
      if(DentroDaJanela(t.hour, m_inicio, m_fim)) return true;
      motivo = StringFormat("entrada as %02d:%02d fora da janela [%02d:00, %02d:00)", t.hour, t.min, m_inicio, m_fim);
      return false;
   }

   virtual string    Nome() { return "FiltroHorario"; }
};

#endif
