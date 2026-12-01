//+------------------------------------------------------------------+
//| CReferenciaStopMovel — de onde vem o nível do stop móvel.        |
//| Cada robô informa a sua (HiLo: GHLA; outro: o indicador que ele  |
//| escolher); o manejo por perna cuida das regras comuns (nunca     |
//| afrouxa, distância mínima do servidor, barras). BF-DEC-081.      |
//+------------------------------------------------------------------+
#ifndef BF_CREFERENCIASTOPMOVEL_MQH
#define BF_CREFERENCIASTOPMOVEL_MQH

#include "..\Nucleo\Tipos.mqh"

class CReferenciaStopMovel
{
public:
   virtual          ~CReferenciaStopMovel() {}
   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return true; }
   // Nível de stop para a posição na direção dada (compra: abaixo do preço; venda: acima). false = sem dado nesta chamada.
   virtual bool      Nivel(const ENUM_BF_DIRECAO direcao, double &nivel) = 0;
   virtual string    Nome() = 0;
};

#endif
