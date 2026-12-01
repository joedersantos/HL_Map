//+------------------------------------------------------------------+
//| CAgrupadorOperacoes — agrupa deals em operações (RK-04).         |
//| Função PURA (testável com deals sintéticos): o CHistoricoMT5     |
//| só carrega os deals do terminal e chama este agrupador.          |
//|   - agrupa por DEAL_POSITION_ID                                   |
//|   - só deals do magic + símbolo do robô, só BUY/SELL              |
//|   - resultado líquido = lucro + swap + comissão + fee             |
//|   - entradas e saídas parciais da mesma posição = UMA operação    |
//|   - posição ainda aberta (volume líquido > 0) NÃO entra           |
//+------------------------------------------------------------------+
#ifndef BF_CAGRUPADOROPERACOES_MQH
#define BF_CAGRUPADOROPERACOES_MQH

#include "Tipos.mqh"

// Dados de um deal (espelha HistoryDeal*)
struct SBfDeal
{
   ulong     ticket;
   ulong     id_posicao;
   datetime  tempo;
   long      magic;
   string    simbolo;
   bool      compra;       // DEAL_TYPE_BUY; false = DEAL_TYPE_SELL
   bool      e_trade;      // true se DEAL_TYPE_BUY/SELL (false para saldo, crédito, etc.)
   int       entrada;      // 0 = IN, 1 = OUT, 2 = INOUT, 3 = OUT_BY (ENUM_DEAL_ENTRY)
   double    volume;
   double    lucro;
   double    swap;
   double    comissao;
   double    fee;
};

class CAgrupadorOperacoes
{
private:
   // Ordenação estável por tempo de fechamento (inserção; n pequeno a moderado)
   static void       InserirOrdenado(SBfOperacao &ops[], const SBfOperacao &op)
   {
      const int n = ArraySize(ops);
      ArrayResize(ops, n + 1);
      int i = n;
      while(i > 0 && ops[i - 1].tempo_fechamento > op.tempo_fechamento)
      {
         ops[i] = ops[i - 1];
         i--;
      }
      ops[i] = op;
   }

public:
   // deals em qualquer ordem; ops[] sai em ordem crescente de tempo_fechamento
   static int        Agrupar(const SBfDeal &deals[], const long magic, const string simbolo, SBfOperacao &ops[])
   {
      ArrayResize(ops, 0);
      const int n = ArraySize(deals);
      bool usado[];
      ArrayResize(usado, n);
      ArrayInitialize(usado, false);

      for(int i = 0; i < n; i++)
      {
         if(usado[i]) continue;
         if(!deals[i].e_trade || deals[i].magic != magic || deals[i].simbolo != simbolo) { usado[i] = true; continue; }

         const ulong pid = deals[i].id_posicao;
         double vol_entrada = 0.0, vol_saida = 0.0, resultado = 0.0, vol_max = 0.0;
         datetime t_fecha = 0;
         ENUM_BF_DIRECAO dir = BF_NENHUMA;
         datetime t_primeiro = 0;

         for(int j = i; j < n; j++)
         {
            if(usado[j] || deals[j].id_posicao != pid) continue;
            if(!deals[j].e_trade || deals[j].magic != magic || deals[j].simbolo != simbolo) { usado[j] = true; continue; }
            usado[j] = true;
            resultado += deals[j].lucro + deals[j].swap + deals[j].comissao + deals[j].fee;
            if(deals[j].entrada == 0)
            {
               vol_entrada += deals[j].volume;
               if(t_primeiro == 0 || deals[j].tempo < t_primeiro)
               {
                  t_primeiro = deals[j].tempo;
                  dir = deals[j].compra ? BF_COMPRA : BF_VENDA;
               }
            }
            else
            {
               vol_saida += deals[j].volume;
               if(deals[j].tempo > t_fecha) t_fecha = deals[j].tempo;
            }
         }
         vol_max = vol_entrada;
         // aberta (ou só saída sem entrada conhecida) => fora
         if(vol_entrada <= 0.0 || vol_saida <= 0.0) continue;
         if(vol_entrada - vol_saida > 1e-8) continue;

         SBfOperacao op;
         op.id_posicao = pid;
         op.tempo_fechamento = t_fecha;
         op.resultado = resultado;
         op.volume = vol_max;
         op.direcao = dir;
         InserirOrdenado(ops, op);
      }
      return ArraySize(ops);
   }
};

#endif
