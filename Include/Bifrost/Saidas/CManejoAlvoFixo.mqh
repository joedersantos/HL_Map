//+------------------------------------------------------------------+
//| CManejoAlvoFixo — propõe SAÍDA TOTAL quando o preço anda X% a    |
//| favor da posição (em relação ao preço de abertura).              |
//| Só propõe (OO-05): quem fecha é o orquestrador.                  |
//| Spec: library/specs/CManejoAlvoFixo.md                           |
//+------------------------------------------------------------------+
#ifndef BF_CMANEJOALVOFIXO_MQH
#define BF_CMANEJOALVOFIXO_MQH

#include "..\Contratos\CManejo.mqh"
#include "..\Nucleo\CLogger.mqh"

class CManejoAlvoFixo : public CManejo
{
private:
   double            m_percentual;
   CLogger          *m_log;
   bool              m_alvo_na_ordem;   // true: TP nativo na ordem, medido do preço de entrada (BF-DEC-076); Avaliar não propõe saída

public:
                     CManejoAlvoFixo(const double percentual, const bool alvo_na_ordem = false) : m_percentual(percentual), m_log(NULL), m_alvo_na_ordem(alvo_na_ordem) {}

   virtual bool      AlvoInicial(const SBfSinal &sinal, const double preco_entrada, double &alvo)
   {
      if(!m_alvo_na_ordem || preco_entrada <= 0.0) return false;
      if(sinal.direcao == BF_COMPRA) { alvo = preco_entrada * (1.0 + m_percentual / 100.0); return true; }
      if(sinal.direcao == BF_VENDA)  { alvo = preco_entrada * (1.0 - m_percentual / 100.0); return true; }
      return false;
   }

   // Regra pura (oráculo testável). preco_atual = preço de SAÍDA da posição (Bid na compra, Ask na venda)
   // @req R-ALV-001 R-ALV-002
   static bool       AtingiuAlvo(const ENUM_BF_DIRECAO direcao, const double abertura, const double preco_atual, const double percentual)
   {
      if(abertura <= 0.0 || preco_atual <= 0.0) return false;
      if(direcao == BF_COMPRA) return (preco_atual >= abertura * (1.0 + percentual / 100.0) - 1e-12);
      if(direcao == BF_VENDA)  return (preco_atual <= abertura * (1.0 - percentual / 100.0) + 1e-12);
      return false;
   }

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf)
   {
      m_log = svc.log;
      if(m_percentual <= 0.0 || m_percentual >= 100.0) { if(m_log != NULL) m_log.Erro(Nome(), "InpAlvoPercentual deve estar em (0, 100)"); return false; }
      return true;
   }

   // @req R-ALV-001 R-ALV-002 R-ALV-003
   virtual void      Avaliar(const SBfPosicao &posicao, SBfAcaoManejo &acoes[])
   {
      if(!posicao.existe) return;
      if(m_alvo_na_ordem) return;
      if(!AtingiuAlvo(posicao.direcao, posicao.preco_abertura, posicao.preco_atual, m_percentual)) return;
      const int n = ArraySize(acoes);
      ArrayResize(acoes, n + 1);
      acoes[n].tipo = BF_ACAO_SAIDA_TOTAL; acoes[n].novo_stop = 0.0; acoes[n].volume = 0.0; acoes[n].origem = "";
      acoes[n].motivo = StringFormat("alvo de %.4f%% atingido (abertura %.5f, atual %.5f)", m_percentual, posicao.preco_abertura, posicao.preco_atual);
   }

   virtual string    Nome() { return "ManejoAlvoFixo"; }
};

#endif
