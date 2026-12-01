//+------------------------------------------------------------------+
//| CFiltroFalso — permite ou nega conforme programado.              |
//+------------------------------------------------------------------+
#ifndef BF_CFILTROFALSO_MQH
#define BF_CFILTROFALSO_MQH

#include "..\..\Contratos\CFiltro.mqh"

class CFiltroFalso : public CFiltro
{
private:
   string            m_nome;

public:
   bool              permite;
   string            motivo_negacao;
   bool              iniciar_ok;
   int               chamadas;
   ENUM_BF_DIRECAO   ultima_direcao;

                     CFiltroFalso(const bool permitir = true, const string nome = "FiltroFalso", const string motivo = "negado pelo teste")
                     : m_nome(nome), permite(permitir), motivo_negacao(motivo), iniciar_ok(true), chamadas(0), ultima_direcao(BF_NENHUMA) {}

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return iniciar_ok; }
   virtual bool      Permitir(const SBfSinal &sinal, string &motivo)
   {
      chamadas++;
      ultima_direcao = sinal.direcao;
      if(permite) return true;
      motivo = motivo_negacao;
      return false;
   }
   virtual string    Nome() { return m_nome; }
};

#endif
