//+------------------------------------------------------------------+
//| CContaMT5 — leitura real da conta e do símbolo (só leitura).     |
//+------------------------------------------------------------------+
#ifndef BF_CCONTAMT5_MQH
#define BF_CCONTAMT5_MQH

#include "CConta.mqh"

class CContaMT5 : public CConta
{
public:
   virtual double    Saldo()       { return AccountInfoDouble(ACCOUNT_BALANCE); }
   virtual double    Patrimonio()  { return AccountInfoDouble(ACCOUNT_EQUITY); }
   virtual double    MargemLivre() { return AccountInfoDouble(ACCOUNT_MARGIN_FREE); }

   virtual ENUM_BF_MODO_CONTA ModoConta()
   {
      return (AccountInfoInteger(ACCOUNT_MARGIN_MODE) == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING) ? BF_CONTA_HEDGING : BF_CONTA_NETTING;
   }

   virtual datetime  HoraServidor() { return TimeTradeServer(); }

   virtual bool      InfoSimbolo(const string simbolo, SBfInfoSimbolo &info)
   {
      if(!SymbolSelect(simbolo, true)) return false;
      info.simbolo = simbolo;
      info.tick_size   = SymbolInfoDouble(simbolo, SYMBOL_TRADE_TICK_SIZE);
      info.tick_value  = SymbolInfoDouble(simbolo, SYMBOL_TRADE_TICK_VALUE);
      info.point       = SymbolInfoDouble(simbolo, SYMBOL_POINT);
      info.digits      = (int)SymbolInfoInteger(simbolo, SYMBOL_DIGITS);
      info.vol_min     = SymbolInfoDouble(simbolo, SYMBOL_VOLUME_MIN);
      info.vol_max     = SymbolInfoDouble(simbolo, SYMBOL_VOLUME_MAX);
      info.vol_step    = SymbolInfoDouble(simbolo, SYMBOL_VOLUME_STEP);
      info.stops_level = (int)SymbolInfoInteger(simbolo, SYMBOL_TRADE_STOPS_LEVEL);
      info.freeze_level = (int)SymbolInfoInteger(simbolo, SYMBOL_TRADE_FREEZE_LEVEL);
      info.bid         = SymbolInfoDouble(simbolo, SYMBOL_BID);
      info.ask         = SymbolInfoDouble(simbolo, SYMBOL_ASK);
      return (info.tick_size > 0.0 && info.tick_value > 0.0 && info.vol_step > 0.0);
   }

   virtual double    MargemNecessaria(const string simbolo, const ENUM_BF_DIRECAO direcao, const double volume, const double preco)
   {
      double margem = 0.0;
      const ENUM_ORDER_TYPE tipo = (direcao == BF_VENDA) ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
      if(!OrderCalcMargin(tipo, simbolo, volume, preco, margem)) return -1.0;
      return margem;
   }

   // Posição agregada do robô (símbolo + magic). Hedging: soma os tickets do mesmo sentido; "mista" se houver os dois.
   virtual bool      Posicao(const long magic, const string simbolo, SBfPosicao &p)
   {
      p.existe = false; p.direcao = BF_NENHUMA; p.volume = 0.0; p.preco_abertura = 0.0; p.stop = 0.0; p.alvo = 0.0;
      p.lucro_flutuante = 0.0; p.preco_atual = 0.0; p.tempo_abertura = 0; p.mista = false;
      double vol_compra = 0.0, vol_venda = 0.0, soma_preco_vol = 0.0;
      bool primeiro = true;
      const int total = PositionsTotal();
      for(int i = 0; i < total; i++)
      {
         const ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) != simbolo || PositionGetInteger(POSITION_MAGIC) != magic) continue;
         const bool compra = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
         const double vol = PositionGetDouble(POSITION_VOLUME);
         if(compra) vol_compra += vol; else vol_venda += vol;
         soma_preco_vol += PositionGetDouble(POSITION_PRICE_OPEN) * vol;
         p.lucro_flutuante += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
         const datetime t = (datetime)PositionGetInteger(POSITION_TIME);
         if(primeiro)
         {
            p.stop = PositionGetDouble(POSITION_SL); p.alvo = PositionGetDouble(POSITION_TP); p.tempo_abertura = t;
            primeiro = false;
         }
         else if(t < p.tempo_abertura) p.tempo_abertura = t;
      }
      if(primeiro) return true;                       // nenhuma posição: existe = false
      p.existe = true;
      p.volume = vol_compra + vol_venda;
      p.mista = (vol_compra > 0.0 && vol_venda > 0.0);
      p.direcao = (vol_compra >= vol_venda) ? BF_COMPRA : BF_VENDA;
      p.preco_abertura = (p.volume > 0.0) ? soma_preco_vol / p.volume : 0.0;
      p.preco_atual = (p.direcao == BF_COMPRA) ? SymbolInfoDouble(simbolo, SYMBOL_BID) : SymbolInfoDouble(simbolo, SYMBOL_ASK);
      return true;
   }

   virtual bool      PosicaoAlheia(const long magic, const string simbolo)
   {
      const int total = PositionsTotal();
      for(int i = 0; i < total; i++)
      {
         if(PositionGetTicket(i) == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) == simbolo && PositionGetInteger(POSITION_MAGIC) != magic) return true;
      }
      return false;
   }

   virtual long      Login() { return AccountInfoInteger(ACCOUNT_LOGIN); }
   virtual bool      EmTester() { return MQLInfoInteger(MQL_TESTER) != 0; }
   virtual string    Nome() { return "ContaMT5"; }
};

#endif
