//+------------------------------------------------------------------+
//| CFiltro — papel "Filtro": dado este sinal, eu permito?           |
//| 0..N por robô; todos precisam permitir. O primeiro que negar     |
//| DESCARTA o sinal (não fica pendente).                            |
//+------------------------------------------------------------------+
#ifndef BF_CFILTRO_MQH
#define BF_CFILTRO_MQH

#include "..\Nucleo\Tipos.mqh"

class CFiltro
{
public:
   virtual          ~CFiltro() {}
   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return true; }
   // true = permite. Ao negar, devolve o motivo (vai para o log com o Nome() da peça).
   virtual bool      Permitir(const SBfSinal &sinal, string &motivo) = 0;
   virtual string    Nome() = 0;
};

#endif
