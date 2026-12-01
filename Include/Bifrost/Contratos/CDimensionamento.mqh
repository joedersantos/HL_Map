//+------------------------------------------------------------------+
//| CDimensionamento — papel "Dimensionamento": quanto volume?       |
//| Exatamente 1 por robô. Só SUGERE: as travas têm a palavra final  |
//| (P10).                                                           |
//+------------------------------------------------------------------+
#ifndef BF_CDIMENSIONAMENTO_MQH
#define BF_CDIMENSIONAMENTO_MQH

#include "..\Nucleo\Tipos.mqh"

class CDimensionamento
{
public:
   virtual          ~CDimensionamento() {}
   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return true; }
   // false = não operar (motivo em detalhe). detalhe também carrega o caminho usado, para o log (RK-06).
   virtual bool      Calcular(const SBfContextoDimensionamento &ctx, double &volume, string &detalhe) = 0;
   // true quando o volume devolvido por Calcular é a "mão mínima" (BF-DEC-087): o orquestrador então não reduz o volume
   // (se uma trava exceder, bloqueia) e avisa com Alert. Padrão false: as demais implementações não mudam.
   virtual bool      UsouMaoMinima() { return false; }
   virtual string    Nome() = 0;
};

#endif
