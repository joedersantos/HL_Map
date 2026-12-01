//+------------------------------------------------------------------+
//| CGatilhoFalso — devolve uma sequência programada de sinais.      |
//+------------------------------------------------------------------+
#ifndef BF_CGATILHOFALSO_MQH
#define BF_CGATILHOFALSO_MQH

#include "..\..\Contratos\CGatilho.mqh"

class CGatilhoFalso : public CGatilho
{
private:
   int               m_seq[];
   int               m_pos;

public:
   double            preco_referencia;
   double            nivel_estrutural;
   bool              falhar;           // Avaliar devolve false (erro de dados)
   bool              iniciar_ok;
   int               chamadas;
   bool              iniciou;
   datetime          tempo_fixo;       // > 0: tempo_barra de todo sinal (testes de validade do pendente)

                     CGatilhoFalso() : m_pos(0), preco_referencia(1.10000), nivel_estrutural(0.0), falhar(false), iniciar_ok(true), chamadas(0), iniciou(false), tempo_fixo(0) {}

   // 1 = compra, -1 = venda, 0 = nenhuma; depois do fim devolve "nenhuma"
   void              Programar(const int &sequencia[])
   {
      ArrayResize(m_seq, ArraySize(sequencia));
      for(int i = 0; i < ArraySize(sequencia); i++) m_seq[i] = sequencia[i];
      m_pos = 0;
   }
   void              Proximo(const ENUM_BF_DIRECAO d)
   {
      const int n = ArraySize(m_seq);
      ArrayResize(m_seq, n + 1);
      m_seq[n] = (int)d;
   }

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { iniciou = true; return iniciar_ok; }
   virtual bool      Avaliar(SBfSinal &sinal)
   {
      chamadas++;
      sinal.direcao = BF_NENHUMA; sinal.tempo_barra = (tempo_fixo > 0) ? tempo_fixo : (datetime)(1700000000 + chamadas * 900);
      sinal.preco_referencia = preco_referencia; sinal.nivel_estrutural = nivel_estrutural;
      if(falhar) return false;
      if(m_pos < ArraySize(m_seq)) sinal.direcao = (ENUM_BF_DIRECAO)m_seq[m_pos++];
      return true;
   }
   virtual string    Nome() { return "GatilhoFalso"; }
};

#endif
