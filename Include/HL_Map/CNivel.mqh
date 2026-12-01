//+------------------------------------------------------------------+
//| CNivel.mqh — um nível: tipo, preço, tempo de origem e estado     |
//+------------------------------------------------------------------+
#ifndef HLM_NIVEL_MQH
#define HLM_NIVEL_MQH

#property strict

#include "HLM_Regras.mqh"

enum ENUM_HLM_ESTADO
{
   HLM_ATIVO   = 0,
   HLM_ROMPIDO = 1
};

class CNivel
{
private:
   ENUM_HLM_TIPO    m_tipo;
   double           m_preco;
   datetime         m_origem;     // abertura do candle de origem no gráfico
   datetime         m_abertura;   // abertura do período
   datetime         m_fim;        // abertura do período seguinte
   ENUM_HLM_ESTADO  m_estado;
   bool             m_suprimido;  // coberto por um tipo superior (continua rastreado)

public:
                    CNivel(const ENUM_HLM_TIPO tipo, const double preco, const datetime origem,
                           const datetime abertura, const datetime fim)
      : m_tipo(tipo), m_preco(preco), m_origem(origem), m_abertura(abertura), m_fim(fim),
        m_estado(HLM_ATIVO), m_suprimido(false) {}

   ENUM_HLM_TIPO    Tipo() const      { return m_tipo; }
   double           Preco() const     { return m_preco; }
   datetime         Origem() const    { return m_origem; }
   datetime         Abertura() const  { return m_abertura; }
   datetime         Fim() const       { return m_fim; }
   bool             Maxima() const    { return HlmEhMaxima(m_tipo); }
   bool             Ativo() const     { return m_estado == HLM_ATIVO; }
   bool             Suprimido() const { return m_suprimido; }
   bool             Desenhavel() const { return m_estado == HLM_ATIVO && !m_suprimido; }

   void             Suprimir(const bool v) { m_suprimido = v; }

   // aplica F-1; devolve true só na transição para rompido
   bool             Testar(const double high, const double low, const double close,
                           const ENUM_HLM_MODO_ROMPIMENTO modo, const double tick, const int digitos)
   {
      if(m_estado != HLM_ATIVO) return false;
      if(!HlmRompeu(Maxima(), m_preco, high, low, close, modo, tick, digitos)) return false;
      m_estado = HLM_ROMPIDO;
      return true;
   }
};

#endif // HLM_NIVEL_MQH
