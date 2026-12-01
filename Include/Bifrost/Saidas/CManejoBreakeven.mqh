//+------------------------------------------------------------------+
//| CManejoBreakeven — quando o preço anda X% a favor, propõe mover  |
//| o stop para o preço de abertura (+ margem de M%). Só propõe.     |
//| Não repete proposta que não melhora o stop atual.                |
//| Spec: library/specs/CManejoBreakeven.md                          |
//+------------------------------------------------------------------+
#ifndef BF_CMANEJOBREAKEVEN_MQH
#define BF_CMANEJOBREAKEVEN_MQH

#include "..\Contratos\CManejo.mqh"
#include "..\Nucleo\CLogger.mqh"
#include "..\Nucleo\CConta.mqh"
#include "..\Nucleo\CRisco.mqh"

class CManejoBreakeven : public CManejo
{
private:
   double            m_gatilho_pct;
   double            m_margem_pct;
   CLogger          *m_log;
   CConta           *m_conta;     // NÃO é dono
   string            m_simbolo;
   double            m_tick;       // 0 = ainda não lido
   int               m_digits;

public:
                     CManejoBreakeven(const double gatilho_pct, const double margem_pct = 0.0)
                     : m_gatilho_pct(gatilho_pct), m_margem_pct(margem_pct), m_log(NULL), m_conta(NULL), m_simbolo(""), m_tick(0.0), m_digits(8) {}

   // Regra pura (oráculo testável). true e novo_stop preenchido quando deve propor.
   // @req R-BE-001 R-BE-002 R-BE-003
   // tick_size > 0: o alvo é normalizado ao tick e só se propõe o que melhora o stop em pelo menos meio tick
   // (sem isso, o alvo 1,1012297 "melhorava" por 3e-7 o stop já aplicado 1,10123 e era proposto a cada tick).
   static bool       Propor(const ENUM_BF_DIRECAO direcao, const double abertura, const double preco_atual, const double stop_atual,
                            const double gatilho_pct, const double margem_pct, double &novo_stop,
                            const double tick_size = 0.0, const int digits = 8)
   {
      novo_stop = 0.0;
      if(abertura <= 0.0 || preco_atual <= 0.0) return false;
      double alvo = 0.0;
      if(direcao == BF_COMPRA)
      {
         if(preco_atual < abertura * (1.0 + gatilho_pct / 100.0) - 1e-12) return false;
         alvo = abertura * (1.0 + margem_pct / 100.0);
      }
      else if(direcao == BF_VENDA)
      {
         if(preco_atual > abertura * (1.0 - gatilho_pct / 100.0) + 1e-12) return false;
         alvo = abertura * (1.0 - margem_pct / 100.0);
      }
      else return false;
      if(tick_size > 0.0) alvo = CRisco::NormalizarPreco(alvo, tick_size, digits);
      if(!CRisco::StopMelhora(direcao, stop_atual, alvo, tick_size)) return false;     // já protegido
      novo_stop = alvo;
      return true;
   }

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf)
   {
      m_log = svc.log; m_conta = svc.conta; m_simbolo = simbolo; m_tick = 0.0;
      if(m_gatilho_pct <= 0.0 || m_gatilho_pct >= 100.0) { if(m_log != NULL) m_log.Erro(Nome(), "InpBreakevenGatilhoPct deve estar em (0, 100)"); return false; }
      if(m_margem_pct < 0.0 || m_margem_pct >= m_gatilho_pct) { if(m_log != NULL) m_log.Erro(Nome(), "InpBreakevenMargemPct deve estar em [0, gatilho)"); return false; }
      return true;
   }

   virtual void      Avaliar(const SBfPosicao &posicao, SBfAcaoManejo &acoes[])
   {
      if(!posicao.existe) return;
      if(m_tick <= 0.0 && m_conta != NULL)                 // tick e dígitos do símbolo, lidos uma vez que estejam disponíveis
      {
         SBfInfoSimbolo info;
         if(m_conta.InfoSimbolo(m_simbolo, info)) { m_tick = info.tick_size; m_digits = info.digits; }
      }
      double novo = 0.0;
      if(!Propor(posicao.direcao, posicao.preco_abertura, posicao.preco_atual, posicao.stop, m_gatilho_pct, m_margem_pct, novo, m_tick, m_digits)) return;
      const int n = ArraySize(acoes);
      ArrayResize(acoes, n + 1);
      acoes[n].tipo = BF_ACAO_MOVER_STOP; acoes[n].novo_stop = novo; acoes[n].volume = 0.0; acoes[n].origem = "";
      acoes[n].motivo = StringFormat("breakeven: preco andou %.4f%% a favor", m_gatilho_pct);
   }

   virtual string    Nome() { return "ManejoBreakeven"; }
};

#endif
