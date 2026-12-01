//+------------------------------------------------------------------+
//| CHistorico — contrato da fonte do histórico de operações         |
//| (BF-DEC-032). Implementações: CHistoricoMT5 e CHistoricoFalso.   |
//| O histórico da corretora é a fonte da verdade (§7.6.2).          |
//+------------------------------------------------------------------+
#ifndef BF_CHISTORICO_MQH
#define BF_CHISTORICO_MQH

#include "Tipos.mqh"

class CHistorico
{
public:
   virtual          ~CHistorico() {}
   // Todas as operações ENCERRADAS do robô (magic + símbolo), em ordem crescente de tempo_fechamento.
   // Uma operação = uma posição (DEAL_POSITION_ID); resultado = lucro + swap + comissão (+ fee).
   virtual bool      Operacoes(const long magic, const string simbolo, SBfOperacao &ops[]) = 0;
   // Em OnTradeTransaction: true se a transação encerrou por completo uma posição do robô (op é preenchida).
   // Saídas parciais NÃO encerram a posição => false.
   virtual bool      ProcessarTransacao(const MqlTradeTransaction &t, const long magic, const string simbolo, SBfOperacao &op) = 0;
   virtual string    Nome() = 0;
};

#endif
