//+------------------------------------------------------------------+
//| CNovaBarra — detecção de nova barra no timeframe efetivo (MQ-02).|
//| A 1ª chamada só registra a barra atual e devolve false (não é    |
//| "nova": o robô não age sobre uma barra que já estava em curso).  |
//+------------------------------------------------------------------+
#ifndef BF_CNOVABARRA_MQH
#define BF_CNOVABARRA_MQH

#include "Tipos.mqh"

class CNovaBarra
{
private:
   string            m_simbolo;
   ENUM_TIMEFRAMES   m_tf;
   datetime          m_ultima;
   bool              m_iniciada;
   bool              m_processa_primeira;

public:
                     CNovaBarra() : m_simbolo(""), m_tf(PERIOD_CURRENT), m_ultima(0), m_iniciada(false), m_processa_primeira(false) {}

   void              ProcessarPrimeiraBarra(const bool v) { m_processa_primeira = v; }

   bool              Iniciar(const string simbolo, const ENUM_TIMEFRAMES tf)
   {
      if(simbolo == "") return false;
      m_simbolo = simbolo; m_tf = tf; m_ultima = 0; m_iniciada = false;
      return true;
   }

   // Lê a barra 0 do símbolo/timeframe
   bool              Verificar()
   {
      const datetime t = iTime(m_simbolo, m_tf, 0);
      return Atualizar(t);
   }

   // Núcleo da lógica, testável sem mercado: t = abertura da barra atual
   bool              Atualizar(const datetime t)
   {
      if(t <= 0) return false;                       // sem dados
      if(!m_iniciada) { m_ultima = t; m_iniciada = true; return m_processa_primeira; }
      if(t > m_ultima) { m_ultima = t; return true; }
      return false;
   }

   datetime          UltimaBarra() const { return m_ultima; }
};

#endif
