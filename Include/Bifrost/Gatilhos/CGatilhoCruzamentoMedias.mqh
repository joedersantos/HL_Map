//+------------------------------------------------------------------+
//| CGatilhoCruzamentoMedias — cruzamento de duas médias simples.    |
//|   COMPRA: a rápida cruza a lenta de baixo para cima              |
//|   VENDA : a rápida cruza a lenta de cima para baixo              |
//| Só barras FECHADAS (shift 1 e 2): sem look-ahead (MQ-01).        |
//| Handles criados em Iniciar() e liberados no destrutor (MQ-03).   |
//| Spec: library/specs/CGatilhoCruzamentoMedias.md                  |
//+------------------------------------------------------------------+
#ifndef BF_CGATILHOCRUZAMENTOMEDIAS_MQH
#define BF_CGATILHOCRUZAMENTOMEDIAS_MQH

#include "..\Contratos\CGatilho.mqh"
#include "..\Nucleo\CLogger.mqh"

class CGatilhoCruzamentoMedias : public CGatilho
{
private:
   int               m_rapida;
   int               m_lenta;
   string            m_simbolo;
   ENUM_TIMEFRAMES   m_tf;
   int               m_h_rapida;
   int               m_h_lenta;
   CLogger          *m_log;

   void              Liberar()
   {
      if(m_h_rapida != INVALID_HANDLE) { IndicatorRelease(m_h_rapida); m_h_rapida = INVALID_HANDLE; }
      if(m_h_lenta != INVALID_HANDLE)  { IndicatorRelease(m_h_lenta);  m_h_lenta = INVALID_HANDLE; }
   }

public:
                     CGatilhoCruzamentoMedias(const int periodo_rapida, const int periodo_lenta)
                     : m_rapida(periodo_rapida), m_lenta(periodo_lenta), m_simbolo(""), m_tf(PERIOD_CURRENT),
                       m_h_rapida(INVALID_HANDLE), m_h_lenta(INVALID_HANDLE), m_log(NULL) {}
                    ~CGatilhoCruzamentoMedias() { Liberar(); }

   // Regra pura (oráculo testável): r/l = média rápida/lenta; ant = barra anterior à do sinal, atu = barra do sinal
   // @req R-GAT-001 R-GAT-002 R-GAT-003
   static ENUM_BF_DIRECAO Cruzamento(const double r_ant, const double l_ant, const double r_atu, const double l_atu)
   {
      if(r_ant <= l_ant && r_atu > l_atu) return BF_COMPRA;
      if(r_ant >= l_ant && r_atu < l_atu) return BF_VENDA;
      return BF_NENHUMA;
   }

   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf)
   {
      m_log = svc.log; m_simbolo = simbolo; m_tf = tf;
      if(m_rapida < 1)            { if(m_log != NULL) m_log.Erro(Nome(), "InpMediaRapida deve ser >= 1"); return false; }
      if(m_lenta <= m_rapida)     { if(m_log != NULL) m_log.Erro(Nome(), "InpMediaLenta deve ser > InpMediaRapida"); return false; }
      Liberar();
      m_h_rapida = iMA(simbolo, tf, m_rapida, 0, MODE_SMA, PRICE_CLOSE);
      m_h_lenta  = iMA(simbolo, tf, m_lenta,  0, MODE_SMA, PRICE_CLOSE);
      if(m_h_rapida == INVALID_HANDLE || m_h_lenta == INVALID_HANDLE)
      {
         if(m_log != NULL) m_log.Erro(Nome(), "nao foi possivel criar os handles das medias");
         Liberar();
         return false;
      }
      return true;
   }

   // @req R-GAT-001 R-GAT-002 R-GAT-003 R-GAT-004
   virtual bool      Avaliar(SBfSinal &sinal) { return AvaliarEm(1, sinal); }

   // true quando as duas médias já têm barras calculadas para avaliar o cruzamento em `deslocamento`
   bool              Pronto(const int deslocamento) const
   {
      if(m_h_rapida == INVALID_HANDLE || m_h_lenta == INVALID_HANDLE) return false;
      return (BarsCalculated(m_h_rapida) >= m_lenta + 2 + deslocamento && BarsCalculated(m_h_lenta) >= m_lenta + 2 + deslocamento);
   }

   // Avalia o cruzamento que se completou na barra `deslocamento` (1 = última barra FECHADA, que é o que o robô usa).
   // Público para os testes compararem com um oráculo em várias barras do histórico.
   bool              AvaliarEm(const int deslocamento, SBfSinal &sinal)
   {
      sinal.direcao = BF_NENHUMA; sinal.tempo_barra = 0; sinal.preco_referencia = 0.0; sinal.nivel_estrutural = 0.0;
      if(deslocamento < 1) return false;                   // barra 0 está em formação: proibido (MQ-01)
      // médias ainda sem histórico suficiente: não é erro, é "sem sinal" (R-GAT-004)
      if(BarsCalculated(m_h_rapida) < m_lenta + 2 + deslocamento || BarsCalculated(m_h_lenta) < m_lenta + 2 + deslocamento) return true;
      double r[], l[];
      ArraySetAsSeries(r, true); ArraySetAsSeries(l, true);
      if(CopyBuffer(m_h_rapida, 0, deslocamento, 2, r) != 2 || CopyBuffer(m_h_lenta, 0, deslocamento, 2, l) != 2) return false;   // MQ-04
      // r[0]/l[0] = barra do sinal; r[1]/l[1] = a anterior
      sinal.direcao = Cruzamento(r[1], l[1], r[0], l[0]);
      sinal.tempo_barra = iTime(m_simbolo, m_tf, deslocamento);
      sinal.preco_referencia = iClose(m_simbolo, m_tf, deslocamento);
      return true;
   }

   virtual string    Nome() { return "GatilhoCruzamentoMedias"; }
};

#endif
