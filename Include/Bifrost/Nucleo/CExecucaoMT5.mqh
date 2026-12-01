//+------------------------------------------------------------------+
//| CExecucaoMT5 — execução real sobre o CTrade padrão (BF-DEC-032). |
//| Portada do TradeExecution do HiLo + lições:                      |
//|  TS-01 ResultRetcode() verificado (DONE_PARTIAL conta como falha)|
//|  TS-02 volume validado contra mínimo/máximo/passo                |
//|  TS-03 STOPS_LEVEL e FREEZE_LEVEL ANTES de enviar (DEC-032: o    |
//|        stop de COMPRA valida contra o Bid; o de VENDA, contra o  |
//|        Ask) — sem enviar ordem que o servidor vai rejeitar       |
//|  TS-06 fechamento só "confirma" quando a posição sumiu de fato   |
//|  TS-07 filling mode (FOK -> IOC -> RETURN) e desvio máximo       |
//|  TS-10 SL nativo enviado junto com a ordem                       |
//|  MQ-06 preços normalizados por tick size / dígitos               |
//| As validações são funções estáticas puras (testáveis sem         |
//| mercado).                                                        |
//+------------------------------------------------------------------+
#ifndef BF_CEXECUCAOMT5_MQH
#define BF_CEXECUCAOMT5_MQH

#include <Trade\Trade.mqh>
#include "CExecucao.mqh"
#include "CRisco.mqh"

class CExecucaoMT5 : public CExecucao
{
private:
   CTrade            m_trade;
   string            m_simbolo;
   long              m_magic;
   CLogger          *m_log;       // NÃO é dono
   bool              m_iniciada;

   void              Erro(const string msg)  { if(m_log != NULL) m_log.Erro(Nome(), msg); }
   void              Aviso(const string msg) { if(m_log != NULL) m_log.Aviso(Nome(), msg); }
   void              Info(const string msg)  { if(m_log != NULL) m_log.Info(Nome(), msg); }

   ENUM_ORDER_TYPE_FILLING Filling() const
   {
      const int modo = (int)SymbolInfoInteger(m_simbolo, SYMBOL_FILLING_MODE);
      if((modo & SYMBOL_FILLING_FOK) != 0) return ORDER_FILLING_FOK;
      if((modo & SYMBOL_FILLING_IOC) != 0) return ORDER_FILLING_IOC;
      return ORDER_FILLING_RETURN;
   }

   // DONE_PARTIAL é falha (posição parcial não confirma o resultado esperado)
   bool              ResultadoOk(const string acao)
   {
      const uint rc = m_trade.ResultRetcode();
      if(rc != TRADE_RETCODE_DONE)
      {
         Erro(StringFormat("%s em %s falhou. Retcode=%u (%s) Comentario=%s", acao, m_simbolo, rc, m_trade.ResultRetcodeDescription(), m_trade.ResultComment()));
         return false;
      }
      Info(StringFormat("%s em %s OK. Ordem=%I64u Deal=%I64u Volume=%.2f Preco=%.5f", acao, m_simbolo, m_trade.ResultOrder(), m_trade.ResultDeal(), m_trade.ResultVolume(), m_trade.ResultPrice()));
      return true;
   }

   bool              InfoSimbolo(SBfInfoSimbolo &i)
   {
      i.simbolo = m_simbolo;
      i.tick_size = SymbolInfoDouble(m_simbolo, SYMBOL_TRADE_TICK_SIZE);
      i.point = SymbolInfoDouble(m_simbolo, SYMBOL_POINT);
      i.digits = (int)SymbolInfoInteger(m_simbolo, SYMBOL_DIGITS);
      i.vol_min = SymbolInfoDouble(m_simbolo, SYMBOL_VOLUME_MIN);
      i.vol_max = SymbolInfoDouble(m_simbolo, SYMBOL_VOLUME_MAX);
      i.vol_step = SymbolInfoDouble(m_simbolo, SYMBOL_VOLUME_STEP);
      i.stops_level = (int)SymbolInfoInteger(m_simbolo, SYMBOL_TRADE_STOPS_LEVEL);
      i.freeze_level = (int)SymbolInfoInteger(m_simbolo, SYMBOL_TRADE_FREEZE_LEVEL);
      i.bid = SymbolInfoDouble(m_simbolo, SYMBOL_BID);
      i.ask = SymbolInfoDouble(m_simbolo, SYMBOL_ASK);
      i.tick_value = SymbolInfoDouble(m_simbolo, SYMBOL_TRADE_TICK_VALUE);
      return (i.tick_size > 0.0 && i.point > 0.0 && i.vol_step > 0.0 && i.bid > 0.0 && i.ask > 0.0);
   }

public:
                     CExecucaoMT5() : m_simbolo(""), m_magic(0), m_log(NULL), m_iniciada(false) {}

   //--- Validações puras ------------------------------------------------

   // MQ-06: preço no múltiplo do tick size, com os dígitos do símbolo
   static double     NormalizarPreco(const double preco, const double tick_size, const int digits)
   {
      return CRisco::NormalizarPreco(preco, tick_size, digits);
   }

   // O servidor rejeita modificar para o MESMO stop ("Invalid stops"/sem mudança): isso é no-op, não erro
   static bool       StopMudou(const double stop_atual, const double novo_stop, const double tick_size)
   {
      const double meio_tick = (tick_size > 0.0) ? tick_size / 2.0 : 1e-12;
      return MathAbs(novo_stop - stop_atual) > meio_tick;
   }

   // TS-02: volume para baixo ao passo; false se ficar abaixo do mínimo ou acima do máximo
   static bool       NormalizarVolume(const double volume, const double vol_min, const double vol_max, const double vol_step, double &normalizado, string &motivo)
   {
      normalizado = 0.0;
      if(volume <= 0.0) { motivo = "volume <= 0"; return false; }
      const double v = CRisco::ArredondarBaixo(volume, vol_step);
      if(v < vol_min - 1e-12) { motivo = StringFormat("volume %.4f abaixo do minimo %.4f", v, vol_min); return false; }
      if(v > vol_max + 1e-12) { motivo = StringFormat("volume %.4f acima do maximo %.4f", v, vol_max); return false; }
      normalizado = v; motivo = "";
      return true;
   }

   // TS-03 (DEC-032): stop (e alvo) na distância mínima do STOPS_LEVEL, medidos do preço de SAÍDA:
   // compra -> Bid (stop abaixo, alvo acima); venda -> Ask (stop acima, alvo abaixo). 0 = sem stop/alvo.
   static bool       ValidarStops(const ENUM_BF_DIRECAO direcao, const double sl, const double tp, const double bid, const double ask,
                                  const int stops_level, const double point, string &motivo)
   {
      const double dmin = stops_level * point;
      motivo = "";
      if(direcao == BF_COMPRA)
      {
         if(sl > 0.0 && !(sl <= bid - dmin + 1e-12)) { motivo = StringFormat("stop de compra %.5f deve ficar <= Bid %.5f - STOPS_LEVEL %.5f", sl, bid, dmin); return false; }
         if(tp > 0.0 && !(tp >= bid + dmin - 1e-12)) { motivo = StringFormat("alvo de compra %.5f deve ficar >= Bid %.5f + STOPS_LEVEL %.5f", tp, bid, dmin); return false; }
      }
      else if(direcao == BF_VENDA)
      {
         if(sl > 0.0 && !(sl >= ask + dmin - 1e-12)) { motivo = StringFormat("stop de venda %.5f deve ficar >= Ask %.5f + STOPS_LEVEL %.5f", sl, ask, dmin); return false; }
         if(tp > 0.0 && !(tp <= ask - dmin + 1e-12)) { motivo = StringFormat("alvo de venda %.5f deve ficar <= Ask %.5f - STOPS_LEVEL %.5f", tp, ask, dmin); return false; }
      }
      else { motivo = "direcao invalida"; return false; }
      return true;
   }

   // FREEZE_LEVEL: não se modifica stop/alvo que já está a <= freeze pontos do preço de saída
   static bool       ForaDaZonaDeCongelamento(const double nivel_atual, const double preco_saida, const int freeze_level, const double point)
   {
      if(nivel_atual <= 0.0 || freeze_level <= 0) return true;
      return MathAbs(preco_saida - nivel_atual) > freeze_level * point + 1e-12;
   }

   //--- CExecucao -------------------------------------------------------

   virtual bool      Iniciar(const string simbolo, const long magic, const int desvio_pontos, CLogger *log)
   {
      m_log = log; m_simbolo = simbolo; m_magic = magic;
      if(simbolo == "" || magic == 0) { Erro("simbolo ou magic invalido"); return false; }
      if(desvio_pontos < 0) { Erro("desvio maximo em pontos nao pode ser negativo"); return false; }
      if(!SymbolSelect(simbolo, true)) { Erro("SymbolSelect falhou para " + simbolo); return false; }
      m_trade.SetExpertMagicNumber(magic);
      m_trade.SetDeviationInPoints(desvio_pontos);
      m_trade.SetAsyncMode(false);           // síncrono: o retcode vale para a ordem enviada
      m_iniciada = true;
      return true;
   }

   virtual bool      Enviar(const ENUM_BF_DIRECAO direcao, const double volume, const double sl, const double tp, const string comentario)
   {
      if(!m_iniciada) { Erro("Enviar antes de Iniciar"); return false; }
      if(direcao != BF_COMPRA && direcao != BF_VENDA) { Erro("direcao invalida"); return false; }
      SBfInfoSimbolo i;
      if(!InfoSimbolo(i)) { Erro("dados do simbolo indisponiveis"); return false; }
      double vol; string motivo;
      if(!NormalizarVolume(volume, i.vol_min, i.vol_max, i.vol_step, vol, motivo)) { Erro("ordem nao enviada: " + motivo); return false; }
      const double sln = NormalizarPreco(sl, i.tick_size, i.digits), tpn = (tp > 0.0) ? NormalizarPreco(tp, i.tick_size, i.digits) : 0.0;
      if(!ValidarStops(direcao, sln, tpn, i.bid, i.ask, i.stops_level, i.point, motivo)) { Erro("ordem nao enviada: " + motivo); return false; }
      m_trade.SetTypeFilling(Filling());
      const bool enviou = (direcao == BF_COMPRA) ? m_trade.Buy(vol, m_simbolo, 0.0, sln, tpn, comentario)
                                                 : m_trade.Sell(vol, m_simbolo, 0.0, sln, tpn, comentario);
      if(!enviou) { Erro(StringFormat("envio de %s falhou para %s. Retcode=%u (%s)", direcao == BF_COMPRA ? "BUY" : "SELL", m_simbolo, m_trade.ResultRetcode(), m_trade.ResultRetcodeDescription())); return false; }
      return ResultadoOk(direcao == BF_COMPRA ? "BUY" : "SELL");
   }

   // Aplica o novo stop a TODAS as posições do robô (preserva o alvo). Pré-valida STOPS/FREEZE; não envia o que o servidor rejeitaria.
   virtual bool      ModificarStop(const double novo_stop)
   {
      if(!m_iniciada) { Erro("ModificarStop antes de Iniciar"); return false; }
      SBfInfoSimbolo i;
      if(!InfoSimbolo(i)) { Erro("dados do simbolo indisponiveis"); return false; }
      const double sln = NormalizarPreco(novo_stop, i.tick_size, i.digits);
      bool achou = false, tudo_ok = true;
      for(int k = PositionsTotal() - 1; k >= 0; k--)
      {
         const ulong ticket = PositionGetTicket(k);
         if(ticket == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) != m_simbolo || PositionGetInteger(POSITION_MAGIC) != m_magic) continue;
         achou = true;
         const ENUM_BF_DIRECAO dir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? BF_COMPRA : BF_VENDA;
         const double tp = PositionGetDouble(POSITION_TP), sl_atual = PositionGetDouble(POSITION_SL);
         const double preco_saida = (dir == BF_COMPRA) ? i.bid : i.ask;
         string motivo;
         if(!StopMudou(sl_atual, sln, i.tick_size)) continue;                 // já está nesse stop: nada a enviar
         if(!ValidarStops(dir, sln, 0.0, i.bid, i.ask, i.stops_level, i.point, motivo)) { Aviso("stop nao modificado: " + motivo); tudo_ok = false; continue; }
         if(!ForaDaZonaDeCongelamento(sl_atual, preco_saida, i.freeze_level, i.point) || !ForaDaZonaDeCongelamento(tp, preco_saida, i.freeze_level, i.point))
         { Aviso("stop nao modificado: stop/alvo atual dentro do FREEZE_LEVEL"); tudo_ok = false; continue; }
         if(!m_trade.PositionModify(ticket, sln, tp) || !ResultadoOk("MODIFY_SL")) tudo_ok = false;
      }
      if(!achou) { Aviso("ModificarStop sem posicao do robo aberta"); return false; }
      return tudo_ok;
   }

   virtual bool      FecharParcial(const double volume)
   {
      if(!m_iniciada) { Erro("FecharParcial antes de Iniciar"); return false; }
      SBfInfoSimbolo i;
      if(!InfoSimbolo(i)) { Erro("dados do simbolo indisponiveis"); return false; }
      double vol; string motivo;
      if(!NormalizarVolume(volume, i.vol_min, i.vol_max, i.vol_step, vol, motivo)) { Erro("fechamento parcial recusado: " + motivo); return false; }
      bool achou = false, tudo_ok = true;
      for(int k = PositionsTotal() - 1; k >= 0; k--)
      {
         const ulong ticket = PositionGetTicket(k);
         if(ticket == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) != m_simbolo || PositionGetInteger(POSITION_MAGIC) != m_magic) continue;
         achou = true;
         if(vol >= PositionGetDouble(POSITION_VOLUME) - 1e-12) { Erro("fechamento parcial >= volume da posicao: use FecharTudo"); tudo_ok = false; continue; }
         m_trade.SetTypeFilling(Filling());
         if(!m_trade.PositionClosePartial(ticket, vol) || !ResultadoOk("CLOSE_PARTIAL")) tudo_ok = false;
      }
      if(!achou) { Aviso("FecharParcial sem posicao do robo aberta"); return false; }
      return tudo_ok;
   }

   // Fecha tudo do robô neste símbolo e só devolve true com a posição CONFIRMADAMENTE ausente (TS-06)
   virtual bool      FecharTudo()
   {
      if(!m_iniciada) { Erro("FecharTudo antes de Iniciar"); return false; }
      bool tudo_ok = true;
      for(int k = PositionsTotal() - 1; k >= 0; k--)
      {
         const ulong ticket = PositionGetTicket(k);
         if(ticket == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) != m_simbolo || PositionGetInteger(POSITION_MAGIC) != m_magic) continue;
         m_trade.SetTypeFilling(Filling());
         if(!m_trade.PositionClose(ticket) || !ResultadoOk("CLOSE")) tudo_ok = false;
      }
      if(!tudo_ok) return false;
      for(int k = PositionsTotal() - 1; k >= 0; k--)        // confirmação: nada do robô pode restar
      {
         const ulong ticket = PositionGetTicket(k);
         if(ticket == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) == m_simbolo && PositionGetInteger(POSITION_MAGIC) == m_magic)
         { Erro("fechamento NAO confirmado: ainda ha posicao do robo"); return false; }
      }
      return true;
   }

   virtual string    Nome() { return "ExecucaoMT5"; }
};

#endif
