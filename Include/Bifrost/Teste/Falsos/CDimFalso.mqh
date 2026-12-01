//+------------------------------------------------------------------+
//| CDimFalso — volume fixo programado (ou "não operar").            |
//+------------------------------------------------------------------+
#ifndef BF_CDIMFALSO_MQH
#define BF_CDIMFALSO_MQH

#include "..\..\Contratos\CDimensionamento.mqh"

class CDimFalso : public CDimensionamento
{
public:
   double                      volume_sugerido;
   bool                        opera;
   bool                        iniciar_ok;
   int                         chamadas;
   SBfContextoDimensionamento  ultimo_ctx;

                     CDimFalso(const double v = 1.0, const bool operar = true) : volume_sugerido(v), opera(operar), iniciar_ok(true), chamadas(0) {}

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return iniciar_ok; }
   virtual bool      Calcular(const SBfContextoDimensionamento &ctx, double &volume, string &detalhe)
   {
      chamadas++;
      ultimo_ctx = ctx;
      if(!opera) { detalhe = "NAO_OPERA:falso"; return false; }
      volume = volume_sugerido;
      detalhe = "FALSO:volume=" + DoubleToString(volume, 2);
      return true;
   }
   virtual string    Nome() { return "DimFalso"; }
};

#endif
