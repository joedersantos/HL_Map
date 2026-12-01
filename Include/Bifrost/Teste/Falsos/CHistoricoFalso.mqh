//+------------------------------------------------------------------+
//| CHistoricoFalso — histórico programável para testes.             |
//+------------------------------------------------------------------+
#ifndef BF_CHISTORICOFALSO_MQH
#define BF_CHISTORICOFALSO_MQH

#include "..\..\Nucleo\CHistorico.mqh"

class CHistoricoFalso : public CHistorico
{
private:
   SBfOperacao       m_ops[];
   SBfOperacao       m_fechamentos[];   // fila devolvida por ProcessarTransacao
   int               m_prox_fechamento;

public:
   int               chamadas_operacoes;

                     CHistoricoFalso() : m_prox_fechamento(0), chamadas_operacoes(0) {}

   void              Adicionar(const double resultado, const datetime t = 0)
   {
      SBfOperacao op;
      op.id_posicao = (ulong)(ArraySize(m_ops) + 1);
      op.tempo_fechamento = (t != 0) ? t : (datetime)(1700000000 + ArraySize(m_ops) * 60);
      op.resultado = resultado; op.volume = 0.1; op.direcao = BF_COMPRA;
      const int n = ArraySize(m_ops);
      ArrayResize(m_ops, n + 1);
      m_ops[n] = op;
   }
   void              AdicionarVarios(const double &resultados[])
   {
      for(int i = 0; i < ArraySize(resultados); i++) Adicionar(resultados[i]);
   }
   int               Total() const { return ArraySize(m_ops); }
   void              Limpar() { ArrayResize(m_ops, 0); ArrayResize(m_fechamentos, 0); m_prox_fechamento = 0; }

   // a próxima chamada de ProcessarTransacao devolverá esta operação (e ela passa a constar do histórico)
   void              ProgramarFechamento(const double resultado, const datetime t = 0)
   {
      SBfOperacao op;
      op.id_posicao = (ulong)(1000 + ArraySize(m_fechamentos));
      op.tempo_fechamento = t; op.resultado = resultado; op.volume = 0.1; op.direcao = BF_COMPRA;
      const int n = ArraySize(m_fechamentos);
      ArrayResize(m_fechamentos, n + 1);
      m_fechamentos[n] = op;
   }

   virtual bool      Operacoes(const long magic, const string simbolo, SBfOperacao &ops[])
   {
      chamadas_operacoes++;
      ArrayResize(ops, ArraySize(m_ops));
      for(int i = 0; i < ArraySize(m_ops); i++) ops[i] = m_ops[i];
      return true;
   }
   virtual bool      ProcessarTransacao(const MqlTradeTransaction &t, const long magic, const string simbolo, SBfOperacao &op)
   {
      if(m_prox_fechamento >= ArraySize(m_fechamentos)) return false;
      op = m_fechamentos[m_prox_fechamento++];
      const int n = ArraySize(m_ops);
      ArrayResize(m_ops, n + 1);
      m_ops[n] = op;
      return true;
   }
   virtual string    Nome() { return "HistoricoFalso"; }
};

#endif
