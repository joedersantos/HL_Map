//+------------------------------------------------------------------+
//| CHlmDados.mqh — contrato de leitura de barras (substituível em   |
//| teste) e a implementação do MT5.                                 |
//+------------------------------------------------------------------+
#ifndef HLM_DADOS_MQH
#define HLM_DADOS_MQH

#property strict

class CHlmDados
{
public:
   virtual         ~CHlmDados() {}
   // abertura da barra em formação (barra 0); 0 = ainda não carregado
   virtual datetime AberturaAtual(const ENUM_TIMEFRAMES tf) = 0;
   // últimas 'quantidade' barras em ordem cronológica (a última é a em formação); <= 0 = sem dados
   virtual int      Ultimas(const ENUM_TIMEFRAMES tf, const int quantidade, MqlRates &barras[]) = 0;
   // barras com abertura em [de, ate], em ordem cronológica; <= 0 = sem dados
   virtual int      Intervalo(const ENUM_TIMEFRAMES tf, const datetime de, const datetime ate, MqlRates &barras[]) = 0;
   virtual bool     Sincronizado(const ENUM_TIMEFRAMES tf) = 0;
};

class CHlmDadosMT5 : public CHlmDados
{
private:
   string           m_simbolo;

public:
                    CHlmDadosMT5(const string simbolo) : m_simbolo(simbolo) {}

   virtual datetime AberturaAtual(const ENUM_TIMEFRAMES tf) { return iTime(m_simbolo, tf, 0); }

   virtual int      Ultimas(const ENUM_TIMEFRAMES tf, const int quantidade, MqlRates &barras[])
   {
      ArraySetAsSeries(barras, false);
      return CopyRates(m_simbolo, tf, 0, quantidade, barras);
   }

   virtual int      Intervalo(const ENUM_TIMEFRAMES tf, const datetime de, const datetime ate, MqlRates &barras[])
   {
      ArraySetAsSeries(barras, false);
      return CopyRates(m_simbolo, tf, de, ate, barras);
   }

   virtual bool     Sincronizado(const ENUM_TIMEFRAMES tf)
   {
      return SeriesInfoInteger(m_simbolo, tf, SERIES_SYNCHRONIZED) != 0;
   }
};

#endif // HLM_DADOS_MQH
