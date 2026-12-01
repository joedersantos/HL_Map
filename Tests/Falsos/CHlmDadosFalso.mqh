//+------------------------------------------------------------------+
//| CHlmDadosFalso.mqh — barras montadas à mão para os testes        |
//+------------------------------------------------------------------+
#ifndef HLM_DADOS_FALSO_MQH
#define HLM_DADOS_FALSO_MQH

#property strict

#include "..\..\Include\HL_Map\CHlmDados.mqh"

#define HLM_FALSO_SERIES 9

class CHlmSerieFalsa
{
public:
   MqlRates barras[];
};

class CHlmDadosFalso : public CHlmDados
{
private:
   CHlmSerieFalsa   m_series[HLM_FALSO_SERIES];

   int              Indice(const ENUM_TIMEFRAMES tf) const
   {
      switch(tf)
      {
         case PERIOD_MN1: return 0;
         case PERIOD_W1:  return 1;
         case PERIOD_D1:  return 2;
         case PERIOD_M1:  return 3;
         case PERIOD_M5:  return 4;
         case PERIOD_M15: return 5;
         case PERIOD_M30: return 6;
         case PERIOD_H1:  return 7;
         default:         return 8;
      }
   }

public:
   bool             sincronizado;

                    CHlmDadosFalso() : sincronizado(true) {}

   void             Limpar()
   {
      for(int i = 0; i < HLM_FALSO_SERIES; i++) ArrayResize(m_series[i].barras, 0);
   }

   // acrescenta uma barra (em ordem cronológica); mesma abertura da última = atualiza
   void             Barra(const ENUM_TIMEFRAMES tf, const datetime t, const double high, const double low, const double close)
   {
      const int s = Indice(tf);
      int n = ArraySize(m_series[s].barras);
      if(n == 0 || m_series[s].barras[n - 1].time != t) { n++; ArrayResize(m_series[s].barras, n); }
      MqlRates r;
      ZeroMemory(r);
      r.time = t; r.open = close; r.high = high; r.low = low; r.close = close;
      m_series[s].barras[n - 1] = r;
   }

   virtual datetime AberturaAtual(const ENUM_TIMEFRAMES tf)
   {
      const int s = Indice(tf);
      const int n = ArraySize(m_series[s].barras);
      return (n > 0) ? m_series[s].barras[n - 1].time : (datetime)0;
   }

   virtual int      Ultimas(const ENUM_TIMEFRAMES tf, const int quantidade, MqlRates &barras[])
   {
      const int s = Indice(tf);
      const int n = ArraySize(m_series[s].barras);
      const int q = MathMin(n, quantidade);
      ArrayResize(barras, q);
      for(int i = 0; i < q; i++) barras[i] = m_series[s].barras[n - q + i];
      return q;
   }

   virtual int      Intervalo(const ENUM_TIMEFRAMES tf, const datetime de, const datetime ate, MqlRates &barras[])
   {
      const int s = Indice(tf);
      int q = 0;
      ArrayResize(barras, 0);
      for(int i = 0; i < ArraySize(m_series[s].barras); i++)
      {
         const datetime t = m_series[s].barras[i].time;
         if(t < de || t > ate) continue;
         ArrayResize(barras, q + 1);
         barras[q++] = m_series[s].barras[i];
      }
      return q;
   }

   virtual bool     Sincronizado(const ENUM_TIMEFRAMES tf) { return sincronizado; }
};

#endif // HLM_DADOS_FALSO_MQH
