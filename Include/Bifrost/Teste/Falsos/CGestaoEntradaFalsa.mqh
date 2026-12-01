//+------------------------------------------------------------------+
//| CGestaoEntradaFalsa — divide o volume em parcelas programadas    |
//| (fração do volume total + preço planejado). A 1ª é a mercado.    |
//+------------------------------------------------------------------+
#ifndef BF_CGESTAOENTRADAFALSA_MQH
#define BF_CGESTAOENTRADAFALSA_MQH

#include "..\..\Contratos\CGestaoEntrada.mqh"

class CGestaoEntradaFalsa : public CGestaoEntrada
{
private:
   double            m_fracoes[];
   double            m_deslocamentos[];   // somados ao preço de referência do sinal
   double            m_liberacoes[];      // volumes a liberar em Acompanhar()

public:
   int               acompanhar_chamadas;
   bool              iniciar_ok;
   bool              planejar_ok;

                     CGestaoEntradaFalsa() : acompanhar_chamadas(0), iniciar_ok(true), planejar_ok(true) {}

   void              AdicionarParcela(const double fracao, const double deslocamento_preco = 0.0)
   {
      const int n = ArraySize(m_fracoes);
      ArrayResize(m_fracoes, n + 1); ArrayResize(m_deslocamentos, n + 1);
      m_fracoes[n] = fracao; m_deslocamentos[n] = deslocamento_preco;
   }

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return iniciar_ok; }
   virtual bool      Planejar(const SBfSinal &sinal, const double volume_total, SBfOrdemEntrada &ordens[])
   {
      if(!planejar_ok) return false;
      ArrayResize(ordens, ArraySize(m_fracoes));
      for(int i = 0; i < ArraySize(m_fracoes); i++)
      {
         ordens[i].volume = volume_total * m_fracoes[i];
         ordens[i].preco_planejado = sinal.preco_referencia + m_deslocamentos[i];
         ordens[i].a_mercado = (i == 0);
         ordens[i].expira_barras = 0;
      }
      return true;
   }
   // parcelas liberadas programadas: a cada Acompanhar devolve (e consome) as liberações enfileiradas
   void              LiberarNoProximoAcompanhar(const double volume)
   {
      const int n = ArraySize(m_liberacoes);
      ArrayResize(m_liberacoes, n + 1);
      m_liberacoes[n] = volume;
   }
   virtual void      Acompanhar(const SBfPosicao &posicao, SBfOrdemEntrada &liberadas[])
   {
      acompanhar_chamadas++;
      ArrayResize(liberadas, ArraySize(m_liberacoes));
      for(int i = 0; i < ArraySize(m_liberacoes); i++)
      {
         liberadas[i].volume = m_liberacoes[i]; liberadas[i].preco_planejado = 0.0; liberadas[i].a_mercado = true; liberadas[i].expira_barras = 0;
      }
      ArrayResize(m_liberacoes, 0);
   }
   virtual string    Nome() { return "GestaoEntradaFalsa"; }
};

#endif
