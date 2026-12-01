//+------------------------------------------------------------------+
//| CEstatisticasOperacoes — histórico de operações DESTE robô       |
//| (magic + símbolo), por posição, com resultado líquido (RK-04).   |
//|   W (taxa de acerto) = operações com resultado > 0 ÷ n           |
//|     (zero a zero conta como PERDA de valor zero)                 |
//|   R (payoff)         = ganho médio ÷ |perda média|               |
//|   f (Kelly)          = W − (1 − W) ÷ R                           |
//|   janela sem perdas  => f = W ; janela sem ganhos => f = −1      |
//| Reinício: relê o histórico da conta (a corretora é a fonte da    |
//| verdade); depois é mantido por Registrar() (OnTradeTransaction). |
//+------------------------------------------------------------------+
#ifndef BF_CESTATISTICASOPERACOES_MQH
#define BF_CESTATISTICASOPERACOES_MQH

#include "Tipos.mqh"
#include "CHistorico.mqh"

class CEstatisticasOperacoes
{
private:
   CHistorico       *m_hist;        // NÃO é dono
   long              m_magic;
   string            m_simbolo;
   SBfOperacao       m_ops[];
   bool              m_iniciada;

public:
                     CEstatisticasOperacoes() : m_hist(NULL), m_magic(0), m_simbolo(""), m_iniciada(false) {}

   // Carrega todas as operações já encerradas do robô
   bool              Iniciar(CHistorico *historico, const long magic, const string simbolo)
   {
      if(historico == NULL) return false;
      m_hist = historico; m_magic = magic; m_simbolo = simbolo;
      m_iniciada = true;
      return Recarregar();
   }

   bool              Recarregar()
   {
      if(!m_iniciada || m_hist == NULL) return false;
      ArrayResize(m_ops, 0);
      return m_hist.Operacoes(m_magic, m_simbolo, m_ops);
   }

   // Ignora duplicata (mesma posição já registrada)
   bool              Registrar(const SBfOperacao &op)
   {
      const int n = ArraySize(m_ops);
      for(int i = n - 1; i >= 0 && i >= n - 50; i--) if(m_ops[i].id_posicao == op.id_posicao) return false;
      ArrayResize(m_ops, n + 1);
      m_ops[n] = op;
      return true;
   }

   int               Total() const { return ArraySize(m_ops); }
   SBfOperacao       Operacao(const int i) const { return m_ops[i]; }

   // Soma dos resultados das operações encerradas a partir de `t` (perda diária, §7.6.3)
   double            ResultadoDesde(const datetime t) const
   {
      double soma = 0.0;
      for(int i = ArraySize(m_ops) - 1; i >= 0; i--)
      {
         if(m_ops[i].tempo_fechamento < t) break;      // as operações estão em ordem crescente de fechamento
         soma += m_ops[i].resultado;
      }
      return soma;
   }

   // Janela das últimas min(n, Total()) operações
   bool              Janela(const int n, SBfEstatisticaJanela &e) const
   {
      e.n = 0; e.ganhos = 0; e.perdas = 0; e.taxa_acerto = 0.0; e.payoff = 0.0; e.kelly = 0.0; e.valida = false;
      const int total = ArraySize(m_ops);
      const int tam = MathMin(n, total);
      if(tam <= 0) return false;
      double soma_ganhos = 0.0, soma_perdas = 0.0;
      for(int i = total - tam; i < total; i++)
      {
         const double r = m_ops[i].resultado;
         if(r > 0.0) { e.ganhos++; soma_ganhos += r; }
         else        { e.perdas++; soma_perdas += r; }        // inclui zero a zero (perda de valor 0)
      }
      e.n = tam;
      e.taxa_acerto = (double)e.ganhos / (double)tam;
      e.valida = true;
      if(e.ganhos == 0) { e.payoff = 0.0; e.kelly = -1.0; return true; }          // sem ganhos
      const double perda_media_abs = MathAbs(soma_perdas) / (e.perdas > 0 ? e.perdas : 1);
      const double ganho_medio = soma_ganhos / e.ganhos;
      if(e.perdas == 0 || perda_media_abs <= 0.0) { e.payoff = 0.0; e.kelly = e.taxa_acerto; return true; }   // sem perdas
      e.payoff = ganho_medio / perda_media_abs;
      e.kelly = e.taxa_acerto - (1.0 - e.taxa_acerto) / e.payoff;
      return true;
   }
};

#endif
