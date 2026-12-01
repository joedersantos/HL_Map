//+------------------------------------------------------------------+
//| CStopFalso — stop a uma distância fixa (ou indisponível).        |
//+------------------------------------------------------------------+
#ifndef BF_CSTOPFALSO_MQH
#define BF_CSTOPFALSO_MQH

#include "..\..\Contratos\CStopInicial.mqh"

class CStopFalso : public CStopInicial
{
public:
   bool              disponivel;
   double            distancia;        // em preço
   bool              iniciar_ok;
   int               chamadas;

                     CStopFalso(const double dist = 0.00300, const bool ok = true) : disponivel(ok), distancia(dist), iniciar_ok(true), chamadas(0) {}

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return iniciar_ok; }
   virtual bool      Calcular(const SBfSinal &sinal, const double preco_entrada, double &preco_stop)
   {
      chamadas++;
      if(!disponivel) return false;
      preco_stop = (sinal.direcao == BF_COMPRA) ? preco_entrada - distancia : preco_entrada + distancia;
      return true;
   }
   virtual string    Nome() { return "StopFalso"; }
};

#endif
