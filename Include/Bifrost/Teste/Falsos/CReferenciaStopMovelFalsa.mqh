//+------------------------------------------------------------------+
//| CReferenciaStopMovelFalsa — nível programável para testes.       |
//+------------------------------------------------------------------+
#ifndef BF_CREFERENCIASTOPMOVELFALSA_MQH
#define BF_CREFERENCIASTOPMOVELFALSA_MQH

#include "..\..\Contratos\CReferenciaStopMovel.mqh"

class CReferenciaStopMovelFalsa : public CReferenciaStopMovel
{
public:
   double            nivel_compra;     // devolvido para posição comprada
   double            nivel_venda;      // devolvido para posição vendida
   bool              disponivel;       // false: Nivel devolve false (sem dado)
   bool              iniciar_ok;
   int               chamadas;

                     CReferenciaStopMovelFalsa() : nivel_compra(0.0), nivel_venda(0.0), disponivel(true), iniciar_ok(true), chamadas(0) {}

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return iniciar_ok; }
   virtual bool      Nivel(const ENUM_BF_DIRECAO direcao, double &nivel)
   {
      chamadas++;
      if(!disponivel) return false;
      nivel = (direcao == BF_COMPRA) ? nivel_compra : nivel_venda;
      return nivel > 0.0;
   }
   virtual string    Nome() { return "ReferenciaStopMovelFalsa"; }
};

#endif
