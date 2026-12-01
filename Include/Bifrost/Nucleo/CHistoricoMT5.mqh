//+------------------------------------------------------------------+
//| CHistoricoMT5 — carrega os deals do terminal (HistorySelect) e   |
//| delega o agrupamento por posição ao CAgrupadorOperacoes (puro).  |
//+------------------------------------------------------------------+
#ifndef BF_CHISTORICOMT5_MQH
#define BF_CHISTORICOMT5_MQH

#include "CHistorico.mqh"
#include "CAgrupadorOperacoes.mqh"

class CHistoricoMT5 : public CHistorico
{
private:
   // Lê o deal selecionado/ticket para SBfDeal
   static bool       LerDeal(const ulong ticket, SBfDeal &d)
   {
      d.ticket = ticket;
      d.id_posicao = (ulong)HistoryDealGetInteger(ticket, DEAL_POSITION_ID);
      d.tempo = (datetime)HistoryDealGetInteger(ticket, DEAL_TIME);
      d.magic = HistoryDealGetInteger(ticket, DEAL_MAGIC);
      d.simbolo = HistoryDealGetString(ticket, DEAL_SYMBOL);
      const ENUM_DEAL_TYPE tipo = (ENUM_DEAL_TYPE)HistoryDealGetInteger(ticket, DEAL_TYPE);
      d.e_trade = (tipo == DEAL_TYPE_BUY || tipo == DEAL_TYPE_SELL);
      d.compra = (tipo == DEAL_TYPE_BUY);
      d.entrada = (int)HistoryDealGetInteger(ticket, DEAL_ENTRY);
      d.volume = HistoryDealGetDouble(ticket, DEAL_VOLUME);
      d.lucro = HistoryDealGetDouble(ticket, DEAL_PROFIT);
      d.swap = HistoryDealGetDouble(ticket, DEAL_SWAP);
      d.comissao = HistoryDealGetDouble(ticket, DEAL_COMMISSION);
      d.fee = HistoryDealGetDouble(ticket, DEAL_FEE);
      return true;
   }

public:
   virtual bool      Operacoes(const long magic, const string simbolo, SBfOperacao &ops[])
   {
      ArrayResize(ops, 0);
      if(!HistorySelect(0, D'2100.01.01 00:00')) return false;
      SBfDeal deals[];
      const int total = HistoryDealsTotal();
      for(int i = 0; i < total; i++)
      {
         const ulong ticket = HistoryDealGetTicket(i);
         if(ticket == 0) continue;
         if(HistoryDealGetInteger(ticket, DEAL_MAGIC) != magic) continue;          // filtra cedo: só deals do robô
         if(HistoryDealGetString(ticket, DEAL_SYMBOL) != simbolo) continue;
         SBfDeal d;
         LerDeal(ticket, d);
         const int n = ArraySize(deals);
         ArrayResize(deals, n + 1);
         deals[n] = d;
      }
      CAgrupadorOperacoes::Agrupar(deals, magic, simbolo, ops);
      return true;
   }

   virtual bool      ProcessarTransacao(const MqlTradeTransaction &t, const long magic, const string simbolo, SBfOperacao &op)
   {
      if(t.type != TRADE_TRANSACTION_DEAL_ADD) return false;
      if(!HistoryDealSelect(t.deal)) return false;
      if(HistoryDealGetInteger(t.deal, DEAL_MAGIC) != magic || HistoryDealGetString(t.deal, DEAL_SYMBOL) != simbolo) return false;
      const ENUM_DEAL_ENTRY entrada = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(t.deal, DEAL_ENTRY);
      if(entrada == DEAL_ENTRY_IN) return false;                                  // abertura não encerra nada
      const ulong pid = (ulong)HistoryDealGetInteger(t.deal, DEAL_POSITION_ID);
      if(!HistorySelectByPosition(pid)) return false;
      SBfDeal deals[];
      const int total = HistoryDealsTotal();
      for(int i = 0; i < total; i++)
      {
         const ulong ticket = HistoryDealGetTicket(i);
         if(ticket == 0) continue;
         SBfDeal d;
         LerDeal(ticket, d);
         const int n = ArraySize(deals);
         ArrayResize(deals, n + 1);
         deals[n] = d;
      }
      SBfOperacao ops[];
      CAgrupadorOperacoes::Agrupar(deals, magic, simbolo, ops);                   // só devolve se a posição fechou por completo
      if(ArraySize(ops) != 1) return false;
      op = ops[0];
      return true;
   }

   virtual string    Nome() { return "HistoricoMT5"; }
};

#endif
