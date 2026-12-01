//+------------------------------------------------------------------+
//| CRegistroRisco — coordenação de vários robôs na conta (B11,      |
//| §7.7 item 5, BF-DEC-083/084). Variáveis globais do terminal:     |
//|   BF.RISCO.<magic>  risco aberto do robô (moeda da conta)        |
//|   BF.ALOC.<magic>   capital alocado do robô (% do saldo)         |
//| Só entram na soma os robôs VIVOS: o BF.MAGIC.<magic> do outro    |
//| tem batimento recente (CRegistroMagic). O próprio robô nunca     |
//| entra. O relógio é injetado (`agora`) para os testes.            |
//| Limite conhecido: globais são do TERMINAL, não da conta.         |
//+------------------------------------------------------------------+
#ifndef BF_CREGISTRORISCO_MQH
#define BF_CREGISTRORISCO_MQH

#include "Tipos.mqh"
#include "CRegistroMagic.mqh"

class CRegistroRisco
{
private:
   long              m_magic;
   bool              m_ativo;
   int               m_timeout;
   double            m_publicado;

   // robô `m` (≠ próprio) está vivo? (batimento do BF.MAGIC dele < timeout e não no futuro)
   bool              Vivo(const long m, const datetime agora) const
   {
      const string nome = CRegistroMagic::NomeDaVariavel(m);
      if(!GlobalVariableCheck(nome)) return false;
      const long dif = (long)agora - (long)GlobalVariableGet(nome);
      return (dif >= 0 && dif < m_timeout);
   }

   double            SomaDosOutros(const string prefixo, const datetime agora) const
   {
      double soma = 0.0;
      const int tam = StringLen(prefixo);
      const int total = GlobalVariablesTotal();
      for(int i = 0; i < total; i++)
      {
         const string nome = GlobalVariableName(i);
         if(StringFind(nome, prefixo) != 0) continue;
         const string resto = StringSubstr(nome, tam);
         const long m = StringToInteger(resto);
         if(m <= 0 || IntegerToString(m) != resto) continue;      // nome fora do padrão
         if(m_ativo && m == m_magic) continue;                    // o próprio não conta
         if(!Vivo(m, agora)) continue;
         soma += GlobalVariableGet(nome);
      }
      return soma;
   }

public:
                     CRegistroRisco(const int timeout_seg = 180) : m_magic(0), m_ativo(false), m_timeout(timeout_seg > 0 ? timeout_seg : 180), m_publicado(0.0) {}
                    ~CRegistroRisco() { Liberar(); }

   static string     NomeRisco(const long magic) { return "BF.RISCO." + IntegerToString(magic); }
   static string     NomeAloc(const long magic)  { return "BF.ALOC." + IntegerToString(magic); }

   // Publica a alocação e risco 0. false = magic inválido ou globais indisponíveis.
   bool              Iniciar(const long magic, const double alocacao_pct)
   {
      if(magic <= 0) return false;
      if(GlobalVariableSet(NomeAloc(magic), alocacao_pct) == 0) return false;
      if(GlobalVariableSet(NomeRisco(magic), 0.0) == 0) return false;
      m_magic = magic; m_ativo = true; m_publicado = 0.0;
      return true;
   }

   void              Publicar(const double risco)
   {
      if(!m_ativo) return;
      m_publicado = (risco > 0.0) ? risco : 0.0;
      GlobalVariableSet(NomeRisco(m_magic), m_publicado);
   }

   double            RiscoPublicado() const { return m_publicado; }
   double            RiscoDosOutros(const datetime agora) const    { return SomaDosOutros("BF.RISCO.", agora); }
   double            AlocacaoDosOutros(const datetime agora) const { return SomaDosOutros("BF.ALOC.", agora); }

   void              Liberar()
   {
      if(!m_ativo) return;
      GlobalVariableDel(NomeRisco(m_magic));
      GlobalVariableDel(NomeAloc(m_magic));
      m_ativo = false;
   }

   bool              Ativo() const { return m_ativo; }
};

#endif
