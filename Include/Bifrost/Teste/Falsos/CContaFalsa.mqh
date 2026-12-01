//+------------------------------------------------------------------+
//| CContaFalsa — conta programável para testes (sem terminal).      |
//+------------------------------------------------------------------+
#ifndef BF_CCONTAFALSA_MQH
#define BF_CCONTAFALSA_MQH

#include "..\..\Nucleo\CConta.mqh"

class CContaFalsa : public CConta
{
public:
   double              saldo;
   double              patrimonio;
   double              margem_livre;
   double              margem_por_lote;    // < 0 => MargemNecessaria indisponível
   ENUM_BF_MODO_CONTA  modo;
   datetime            hora;
   SBfInfoSimbolo      info;
   SBfPosicao          posicao;
   int                 chamadas_posicao;
   bool                posicao_alheia;
   long                login;
   bool                em_tester;

                     CContaFalsa()
   {
      saldo = 10000.0; patrimonio = 10000.0; margem_livre = 10000.0; margem_por_lote = 1000.0;
      modo = BF_CONTA_NETTING; hora = D'2024.01.03 10:00:00';
      info.simbolo = "EURUSD"; info.tick_size = 0.00001; info.tick_value = 1.0; info.point = 0.00001; info.digits = 5;
      info.vol_min = 0.01; info.vol_max = 100.0; info.vol_step = 0.01; info.stops_level = 10; info.freeze_level = 0;
      info.bid = 1.10000; info.ask = 1.10010;
      posicao_alheia = false; login = 4242; em_tester = false;
      chamadas_posicao = 0;
      SemPosicao();
   }

   void              SemPosicao()
   {
      posicao.existe = false; posicao.direcao = BF_NENHUMA; posicao.volume = 0.0; posicao.preco_abertura = 0.0;
      posicao.stop = 0.0; posicao.alvo = 0.0; posicao.lucro_flutuante = 0.0; posicao.preco_atual = 0.0;
      posicao.tempo_abertura = 0; posicao.mista = false;
   }

   virtual double    Saldo()       { return saldo; }
   virtual double    Patrimonio()  { return patrimonio; }
   virtual double    MargemLivre() { return margem_livre; }
   virtual ENUM_BF_MODO_CONTA ModoConta() { return modo; }
   virtual datetime  HoraServidor() { return hora; }
   virtual bool      InfoSimbolo(const string simbolo, SBfInfoSimbolo &i) { i = info; return true; }
   virtual double    MargemNecessaria(const string simbolo, const ENUM_BF_DIRECAO direcao, const double volume, const double preco)
   {
      return (margem_por_lote < 0.0) ? -1.0 : margem_por_lote * volume;
   }
   virtual bool      Posicao(const long magic, const string simbolo, SBfPosicao &p) { chamadas_posicao++; p = posicao; return true; }
   virtual bool      PosicaoAlheia(const long magic, const string simbolo) { return posicao_alheia; }
   virtual long      Login() { return login; }
   virtual bool      EmTester() { return em_tester; }
   virtual string    Nome() { return "ContaFalsa"; }
};

#endif
