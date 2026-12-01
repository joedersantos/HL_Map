//+------------------------------------------------------------------+
//| CStopPercentual — stop inicial a X% do preço de entrada.         |
//|   compra: entrada × (1 − X/100)    venda: entrada × (1 + X/100)  |
//| Preço normalizado ao tick size (MQ-06). Não considera o          |
//| STOPS_LEVEL: a execução recusa (e registra) o que o servidor     |
//| rejeitaria.                                                      |
//| Spec: library/specs/CStopPercentual.md                           |
//+------------------------------------------------------------------+
#ifndef BF_CSTOPPERCENTUAL_MQH
#define BF_CSTOPPERCENTUAL_MQH

#include "..\Contratos\CStopInicial.mqh"
#include "..\Nucleo\CLogger.mqh"
#include "..\Nucleo\CConta.mqh"

class CStopPercentual : public CStopInicial
{
private:
   double            m_percentual;
   string            m_simbolo;
   CLogger          *m_log;
   CConta           *m_conta;    // NÃO é dono

public:
                     CStopPercentual(const double percentual) : m_percentual(percentual), m_simbolo(""), m_log(NULL), m_conta(NULL) {}

   // Regra pura (oráculo testável)
   // @req R-STP-001 R-STP-002
   static double     Preco(const ENUM_BF_DIRECAO direcao, const double entrada, const double percentual, const double tick_size, const int digits)
   {
      const double bruto = (direcao == BF_COMPRA) ? entrada * (1.0 - percentual / 100.0) : entrada * (1.0 + percentual / 100.0);
      if(tick_size <= 0.0) return NormalizeDouble(bruto, digits);
      return NormalizeDouble(MathRound(bruto / tick_size) * tick_size, digits);
   }

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf)
   {
      m_log = svc.log; m_conta = svc.conta; m_simbolo = simbolo;
      if(m_percentual <= 0.0 || m_percentual >= 50.0) { if(m_log != NULL) m_log.Erro(Nome(), "InpStopPercentual deve estar em (0, 50)"); return false; }
      if(m_conta == NULL) { if(m_log != NULL) m_log.Erro(Nome(), "precisa da conta para ler o tick size"); return false; }
      return true;
   }

   // @req R-STP-001 R-STP-002 R-STP-003
   virtual bool      Calcular(const SBfSinal &sinal, const double preco_entrada, double &preco_stop)
   {
      if(sinal.direcao != BF_COMPRA && sinal.direcao != BF_VENDA) return false;
      if(preco_entrada <= 0.0) return false;
      SBfInfoSimbolo info;
      if(!m_conta.InfoSimbolo(m_simbolo, info)) return false;
      preco_stop = Preco(sinal.direcao, preco_entrada, m_percentual, info.tick_size, info.digits);
      return (preco_stop > 0.0 && preco_stop != preco_entrada);
   }

   virtual string    Nome() { return "StopPercentual"; }
};

#endif
