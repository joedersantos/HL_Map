//+------------------------------------------------------------------+
//| CLogger — log estruturado (§7.1). Toda decisão é registrada com  |
//| o Nome() da peça que a tomou. Guarda as últimas linhas em        |
//| memória para os testes conferirem o log (ex.: caminho do Kelly). |
//+------------------------------------------------------------------+
#ifndef BF_CLOGGER_MQH
#define BF_CLOGGER_MQH

#include "Tipos.mqh"

class CLogger
{
private:
   ENUM_BF_NIVEL_LOG m_nivel;
   bool              m_imprimir;
   int               m_max_linhas;
   string            m_linhas[];
   int               m_inicio;     // índice da linha mais antiga (buffer circular)
   int               m_qtd;

   string            Rotulo(const ENUM_BF_NIVEL_LOG n) const
   {
      switch(n)
      {
         case BF_LOG_ERRO:  return "ERRO";
         case BF_LOG_AVISO: return "AVISO";
         case BF_LOG_INFO:  return "INFO";
         case BF_LOG_DEBUG: return "DEBUG";
      }
      return "?";
   }

public:
                     CLogger(const ENUM_BF_NIVEL_LOG nivel = BF_LOG_INFO, const bool imprimir = true, const int max_linhas = 500)
                     : m_nivel(nivel), m_imprimir(imprimir), m_max_linhas(max_linhas > 0 ? max_linhas : 1), m_inicio(0), m_qtd(0)
   {
      ArrayResize(m_linhas, m_max_linhas);
   }

   void              Nivel(const ENUM_BF_NIVEL_LOG n) { m_nivel = n; }
   ENUM_BF_NIVEL_LOG Nivel() const                    { return m_nivel; }

   // origem = Nome() da peça (ou "Orquestrador")
   void              Log(const ENUM_BF_NIVEL_LOG n, const string origem, const string msg)
   {
      if(n == BF_LOG_NENHUM || n > m_nivel) return;
      const string linha = StringFormat("[Bifrost][%s][%s] %s", Rotulo(n), origem, msg);
      if(m_imprimir) Print(linha);
      const int pos = (m_inicio + m_qtd) % m_max_linhas;
      m_linhas[pos] = linha;
      if(m_qtd < m_max_linhas) m_qtd++;
      else m_inicio = (m_inicio + 1) % m_max_linhas;
   }

   void              Erro(const string origem, const string msg)  { Log(BF_LOG_ERRO,  origem, msg); }
   void              Aviso(const string origem, const string msg) { Log(BF_LOG_AVISO, origem, msg); }
   void              Info(const string origem, const string msg)  { Log(BF_LOG_INFO,  origem, msg); }
   void              Debug(const string origem, const string msg) { Log(BF_LOG_DEBUG, origem, msg); }

   int               Quantidade() const { return m_qtd; }
   string            Linha(const int i) const { return (i >= 0 && i < m_qtd) ? m_linhas[(m_inicio + i) % m_max_linhas] : ""; }

   // Quantas linhas capturadas contêm TODOS os trechos (separe por '|' para exigir vários)
   int               Contar(const string trechos) const
   {
      string partes[];
      const int np = StringSplit(trechos, '|', partes);
      int total = 0;
      for(int i = 0; i < m_qtd; i++)
      {
         const string l = Linha(i);
         bool ok = true;
         for(int k = 0; k < np; k++)
            if(StringFind(l, partes[k]) < 0) { ok = false; break; }
         if(ok) total++;
      }
      return total;
   }
   bool              Contem(const string trechos) const { return Contar(trechos) > 0; }
   void              Limpar() { m_inicio = 0; m_qtd = 0; }
};

#endif
