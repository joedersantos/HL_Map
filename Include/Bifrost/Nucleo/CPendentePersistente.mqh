//+------------------------------------------------------------------+
//| CPendentePersistente — o sinal pendente sobrevive ao restart     |
//| (L-03, BF-DEC-085). Quatro GlobalVariables do terminal:          |
//|   BF.PEND.<login>.<símbolo>.<tf>.<magic>.<campo>                 |
//|   D direção (+1/-1)  T barra do sinal  P referência  N nível     |
//| A chave inclui login e timeframe (o HiLo antigo não incluía).    |
//| Escrita: D é apagada primeiro e gravada por último, e a leitura  |
//| exige os quatro campos: estado parcial nunca vira sinal.         |
//+------------------------------------------------------------------+
#ifndef BF_CPENDENTEPERSISTENTE_MQH
#define BF_CPENDENTEPERSISTENTE_MQH

#include "Tipos.mqh"

class CPendentePersistente
{
private:
   string            m_chave;
   bool              m_pronto;

public:
                     CPendentePersistente() : m_chave(""), m_pronto(false) {}

   // false = parâmetro inválido ou nome de global acima do limite do MT5 (63 caracteres)
   bool              Iniciar(const long login, const string simbolo, const ENUM_TIMEFRAMES tf, const long magic)
   {
      m_pronto = false; m_chave = "";
      if(simbolo == "" || magic <= 0) return false;
      const ENUM_TIMEFRAMES efetivo = (tf == PERIOD_CURRENT) ? (ENUM_TIMEFRAMES)Period() : tf;
      const string nome_tf = StringSubstr(EnumToString(efetivo), 7);           // "PERIOD_M15" -> "M15"
      const string chave = "BF.PEND." + IntegerToString(login) + "." + simbolo + "." + nome_tf + "." + IntegerToString(magic);
      if(StringLen(chave) + 2 > 63) return false;                               // + ".D"
      m_chave = chave; m_pronto = true;
      return true;
   }

   bool              Pronto() const { return m_pronto; }
   string            Chave() const  { return m_chave; }

   void              Salvar(const SBfSinal &s)
   {
      if(!m_pronto) return;
      GlobalVariableDel(m_chave + ".D");
      GlobalVariableSet(m_chave + ".T", (double)s.tempo_barra);
      GlobalVariableSet(m_chave + ".P", s.preco_referencia);
      GlobalVariableSet(m_chave + ".N", s.nivel_estrutural);
      GlobalVariableSet(m_chave + ".D", (double)s.direcao);
   }

   bool              Ler(SBfSinal &s) const
   {
      if(!m_pronto) return false;
      if(!GlobalVariableCheck(m_chave + ".D") || !GlobalVariableCheck(m_chave + ".T") ||
         !GlobalVariableCheck(m_chave + ".P") || !GlobalVariableCheck(m_chave + ".N")) return false;
      const double d = GlobalVariableGet(m_chave + ".D");
      const double t = GlobalVariableGet(m_chave + ".T");
      if(d != 1.0 && d != -1.0) return false;
      if(t <= 0.0) return false;
      s.direcao = (d > 0.0) ? BF_COMPRA : BF_VENDA;
      s.tempo_barra = (datetime)t;
      s.preco_referencia = GlobalVariableGet(m_chave + ".P");
      s.nivel_estrutural = GlobalVariableGet(m_chave + ".N");
      return true;
   }

   void              Apagar()
   {
      if(!m_pronto) return;
      GlobalVariableDel(m_chave + ".D");
      GlobalVariableDel(m_chave + ".T");
      GlobalVariableDel(m_chave + ".P");
      GlobalVariableDel(m_chave + ".N");
   }

   // Barras entre a barra do sinal e a barra de `agora`. 1 = a barra seguinte (a 1ª em que o sinal pode ser executado).
   // Em W1/MN1 PeriodSeconds é aproximado (mesma limitação do A-015).
   static int        IdadeEmBarras(const datetime barra_sinal, const datetime agora, const ENUM_TIMEFRAMES tf)
   {
      const int seg = PeriodSeconds(tf);
      if(seg <= 0) return -1;
      const long inicio_agora = (long)agora - ((long)agora % seg);
      return (int)(((long)inicio_agora - (long)barra_sinal) / seg);
   }

   // Vale se idade <= 1 + N e o relógio não está antes da barra do sinal.
   static bool       Valido(const datetime barra_sinal, const datetime agora, const ENUM_TIMEFRAMES tf, const int validade_barras)
   {
      if(agora < barra_sinal) return false;
      const int idade = IdadeEmBarras(barra_sinal, agora, tf);
      return (idade >= 0 && idade <= 1 + validade_barras);
   }
};

#endif
