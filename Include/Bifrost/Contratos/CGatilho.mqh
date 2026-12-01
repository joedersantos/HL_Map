//+------------------------------------------------------------------+
//| CGatilho — papel "Gatilho": há entrada agora? compra ou venda?   |
//| Exatamente 1 por robô. Peça não conhece as demais (§7.4).        |
//+------------------------------------------------------------------+
#ifndef BF_CGATILHO_MQH
#define BF_CGATILHO_MQH

#include "..\Nucleo\Tipos.mqh"

class CGatilho
{
public:
   virtual          ~CGatilho() {}
   // Valida parâmetros, cria handles (MQ-03) e guarda os serviços. false = parâmetro inválido.
   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { return true; }
   // Chamado uma vez por nova barra. false = erro de dados (o orquestrador registra e segue).
   virtual bool      Avaliar(SBfSinal &sinal) = 0;
   virtual string    Nome() = 0;
};

#endif
