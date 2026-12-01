//+------------------------------------------------------------------+
//| CStopInicial — papel "Gestão de saída / stop inicial"            |
//| Onde fica o stop de proteção no momento da entrada? Exatamente 1 |
//| por robô; calculado ANTES do dimensionamento (BF-DEC-009).       |
//+------------------------------------------------------------------+
#ifndef BF_CSTOPINICIAL_MQH
#define BF_CSTOPINICIAL_MQH

#include "..\Nucleo\Tipos.mqh"

class CStopInicial
{
public:
   virtual          ~CStopInicial() {}
   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return true; }
   // false = não há stop calculável => o orquestrador NÃO envia ordem (RK-01).
   virtual bool      Calcular(const SBfSinal &sinal, const double preco_entrada, double &preco_stop) = 0;
   virtual string    Nome() = 0;
};

#endif
