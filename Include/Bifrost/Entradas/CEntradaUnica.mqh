//+------------------------------------------------------------------+
//| CEntradaUnica — gestão de entrada padrão: uma só ordem a         |
//| mercado com o volume total. Sem inputs próprios.                 |
//| Spec: library/specs/CEntradaUnica.md                             |
//+------------------------------------------------------------------+
#ifndef BF_CENTRADAUNICA_MQH
#define BF_CENTRADAUNICA_MQH

#include "..\Contratos\CGestaoEntrada.mqh"

class CEntradaUnica : public CGestaoEntrada
{
public:
   // @req R-ENT-001
   virtual bool      Planejar(const SBfSinal &sinal, const double volume_total, SBfOrdemEntrada &ordens[])
   {
      if(volume_total <= 0.0) return false;
      ArrayResize(ordens, 1);
      ordens[0].volume = volume_total;
      ordens[0].preco_planejado = 0.0;      // a mercado: o risco usa o preço de entrada
      ordens[0].a_mercado = true;
      ordens[0].expira_barras = 0;
      return true;
   }

   virtual string    Nome() { return "EntradaUnica"; }
};

#endif
