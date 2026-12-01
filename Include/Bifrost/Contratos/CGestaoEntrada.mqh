//+------------------------------------------------------------------+
//| CGestaoEntrada — papel "Gestão de entrada": como o volume entra? |
//| Exatamente 1 por robô (padrão: CEntradaUnica).                   |
//+------------------------------------------------------------------+
#ifndef BF_CGESTAOENTRADA_MQH
#define BF_CGESTAOENTRADA_MQH

#include "..\Nucleo\Tipos.mqh"

class CGestaoEntrada
{
public:
   virtual          ~CGestaoEntrada() {}
   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return true; }
   // Divide o volume total em ordens (parcelas). A soma dos volumes deve ser <= volume_total.
   // As parcelas a_mercado são enviadas já; as demais a própria peça guarda e libera em Acompanhar().
   // Com entrada parcial, o risco da posição inteira é limitado pelas travas (somando as parcelas até o stop).
   virtual bool      Planejar(const SBfSinal &sinal, const double volume_total, SBfOrdemEntrada &ordens[]) = 0;
   // Chamado a cada tick (expiração, recuo atingido...). Peças NÃO executam (OO-05): devolvem em `liberadas`
   // as parcelas prontas para enviar; o orquestrador envia com o stop da posição aberta.
   virtual void      Acompanhar(const SBfPosicao &posicao, SBfOrdemEntrada &liberadas[]) { ArrayResize(liberadas, 0); }
   virtual string    Nome() = 0;
};

#endif
