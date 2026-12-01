//+------------------------------------------------------------------+
//| CRisco — conversão de risco em volume (§7.6.1), usada por todos  |
//| os dimensionamentos e pelas travas. Funções puras e estáticas.   |
//|   perda por lote = (|entrada − stop| ÷ tamanho do tick) × valor  |
//|                    do tick                                       |
//|   volume         = valor em risco ÷ perda por lote, arredondado  |
//|                    PARA BAIXO ao SYMBOL_VOLUME_STEP              |
//+------------------------------------------------------------------+
#ifndef BF_CRISCO_MQH
#define BF_CRISCO_MQH

#include "Tipos.mqh"

class CRisco
{
public:
   // nº de casas decimais do passo (0.01 => 2; 0.5 => 1; 1 => 0)
   static int        DecimaisDoPasso(const double passo)
   {
      int d = 0;
      double p = passo;
      while(d < 8 && MathAbs(p - MathRound(p)) > 1e-9) { p *= 10.0; d++; }
      return d;
   }

   // Arredonda PARA BAIXO ao passo (nunca sobe). passo <= 0 devolve o valor.
   static double     ArredondarBaixo(const double valor, const double passo)
   {
      if(passo <= 0.0) return valor;
      const double n = MathFloor(valor / passo + 1e-9);
      return NormalizeDouble(n * passo, DecimaisDoPasso(passo));
   }

   // MQ-06: preço no múltiplo do tick size, com os dígitos do símbolo
   static double     NormalizarPreco(const double preco, const double tick_size, const int digits)
   {
      if(tick_size <= 0.0) return NormalizeDouble(preco, digits);
      return NormalizeDouble(MathRound(preco / tick_size) * tick_size, digits);
   }

   // true se `novo` é MELHOR que `atual` em pelo menos meio tick (stop de compra sobe, de venda desce).
   // Comparar sem a granularidade do tick gera propostas "melhores" por 1e-7 que o servidor rejeita como "sem mudança".
   static bool       StopMelhora(const ENUM_BF_DIRECAO direcao, const double atual, const double novo, const double tick_size)
   {
      if(novo <= 0.0) return false;
      if(atual <= 0.0) return true;
      const double meio_tick = (tick_size > 0.0) ? tick_size / 2.0 : 1e-12;
      return (direcao == BF_COMPRA) ? (novo > atual + meio_tick) : (novo < atual - meio_tick);
   }

   // Perda em moeda da conta, por 1,0 lote, se o stop for atingido. 0 = dados inválidos.
   static double     PerdaPorLote(const double preco_entrada, const double preco_stop, const double tamanho_tick, const double valor_tick)
   {
      if(tamanho_tick <= 0.0 || valor_tick <= 0.0) return 0.0;
      const double dist = MathAbs(preco_entrada - preco_stop);
      if(dist <= 0.0) return 0.0;
      return (dist / tamanho_tick) * valor_tick;
   }

   static double     PerdaPorLote(const SBfContextoDimensionamento &ctx)
   {
      return PerdaPorLote(ctx.preco_entrada, ctx.preco_stop, ctx.tamanho_tick, ctx.valor_tick);
   }

   // Risco aberto de uma posição (B11, R-COORD-01): perda até o stop ATUAL, em moeda da conta.
   // Stop em breakeven ou a favor = 0 (nunca negativo). Sem stop ou dados do símbolo inválidos = `risco_sem_stop` (conservador).
   static double     RiscoDaPosicao(const ENUM_BF_DIRECAO direcao, const double volume, const double preco_abertura, const double stop,
                                    const double tamanho_tick, const double valor_tick, const double risco_sem_stop)
   {
      if(volume <= 0.0) return 0.0;
      if(stop <= 0.0 || tamanho_tick <= 0.0 || valor_tick <= 0.0) return risco_sem_stop;
      const double dist = (direcao == BF_VENDA) ? (stop - preco_abertura) : (preco_abertura - stop);
      if(dist <= 0.0) return 0.0;
      return volume * (dist / tamanho_tick) * valor_tick;
   }

   // Volume (arredondado para baixo ao passo) que arrisca `valor_risco`. 0 = impossível.
   static double     VolumeParaRisco(const double valor_risco, const SBfContextoDimensionamento &ctx)
   {
      const double perda = PerdaPorLote(ctx);
      if(perda <= 0.0 || valor_risco <= 0.0) return 0.0;
      return ArredondarBaixo(valor_risco / perda, ctx.vol_step);
   }

   // Início (00:00) do dia do servidor que contém t
   static datetime   InicioDoDia(const datetime t)
   {
      return (datetime)((long)t - ((long)t % 86400));
   }
};

#endif
