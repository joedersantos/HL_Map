//+------------------------------------------------------------------+
//| CManejoFalso — devolve, a cada Avaliar, as propostas programadas.|
//+------------------------------------------------------------------+
#ifndef BF_CMANEJOFALSO_MQH
#define BF_CMANEJOFALSO_MQH

#include "..\..\Contratos\CManejo.mqh"

class CManejoFalso : public CManejo
{
private:
   string            m_nome;
   SBfAcaoManejo     m_propostas[];

public:
   int               chamadas;
   bool              iniciar_ok;
   double            alvo_inicial;      // > 0: AlvoInicial devolve este alvo (teste do TP na ordem)

                     CManejoFalso(const string nome = "ManejoFalso") : m_nome(nome), chamadas(0), iniciar_ok(true), alvo_inicial(0.0) {}

   virtual bool      AlvoInicial(const SBfSinal &sinal, const double preco_entrada, double &alvo) { if(alvo_inicial <= 0.0) return false; alvo = alvo_inicial; return true; }

   void              ProporMoverStop(const double novo_stop, const string motivo = "teste")
   {
      SBfAcaoManejo a; a.tipo = BF_ACAO_MOVER_STOP; a.novo_stop = novo_stop; a.volume = 0.0; a.motivo = motivo; a.origem = "";
      Acrescentar(a);
   }
   void              ProporSaidaParcial(const double volume, const string motivo = "teste")
   {
      SBfAcaoManejo a; a.tipo = BF_ACAO_SAIDA_PARCIAL; a.novo_stop = 0.0; a.volume = volume; a.motivo = motivo; a.origem = "";
      Acrescentar(a);
   }
   void              ProporSaidaTotal(const string motivo = "teste")
   {
      SBfAcaoManejo a; a.tipo = BF_ACAO_SAIDA_TOTAL; a.novo_stop = 0.0; a.volume = 0.0; a.motivo = motivo; a.origem = "";
      Acrescentar(a);
   }
   void              LimparPropostas() { ArrayResize(m_propostas, 0); }

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return iniciar_ok; }
   virtual void      Avaliar(const SBfPosicao &posicao, SBfAcaoManejo &acoes[])
   {
      chamadas++;
      for(int i = 0; i < ArraySize(m_propostas); i++)
      {
         const int n = ArraySize(acoes);
         ArrayResize(acoes, n + 1);
         acoes[n] = m_propostas[i];
      }
   }
   virtual string    Nome() { return m_nome; }

private:
   void              Acrescentar(const SBfAcaoManejo &a)
   {
      const int n = ArraySize(m_propostas);
      ArrayResize(m_propostas, n + 1);
      m_propostas[n] = a;
   }
};

#endif
