//+------------------------------------------------------------------+
//| CManejo — papel "Gestão de saída / manejo"                       |
//| Com a posição aberta, o que faço agora? (alvo, trailing,         |
//| breakeven, saída parcial). 0..N por robô. SÓ PROPÕE (OO-05):     |
//| quem executa é o orquestrador, depois de consolidar.             |
//+------------------------------------------------------------------+
#ifndef BF_CMANEJO_MQH
#define BF_CMANEJO_MQH

#include "..\Nucleo\Tipos.mqh"

class CManejo
{
public:
   virtual          ~CManejo() {}
   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return true; }
   // Acrescenta (ArrayResize) propostas em acoes[]; nunca executa nada.
   virtual void      Avaliar(const SBfPosicao &posicao, SBfAcaoManejo &acoes[]) = 0;
   // Alvo inicial enviado junto da ordem (TP nativo, BF-DEC-076 L-02). Padrão: sem alvo. 1º manejo que devolver true vale.
   virtual bool      AlvoInicial(const SBfSinal &sinal, const double preco_entrada, double &alvo) { return false; }
   virtual string    Nome() = 0;
};

#endif
