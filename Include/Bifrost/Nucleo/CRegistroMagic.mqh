//+------------------------------------------------------------------+
//| CRegistroMagic — magic number único por conta, com batimento     |
//| (§7.7 item 1, BF-DEC-036). Variável global do terminal           |
//| BF.MAGIC.<magic> guarda a hora do último batimento.              |
//|   - registro "vivo" (batimento recente) => outro robô é RECUSADO |
//|   - registro sem batimento há >= timeout (terminal caiu) =>      |
//|     considerado abandonado e pode ser assumido                   |
//|   - o relógio é injetado (parâmetro `agora`) para os testes.     |
//+------------------------------------------------------------------+
#ifndef BF_CREGISTROMAGIC_MQH
#define BF_CREGISTROMAGIC_MQH

#include "Tipos.mqh"

class CRegistroMagic
{
private:
   string            m_nome;
   bool              m_ativo;
   int               m_timeout;

public:
                     CRegistroMagic(const int timeout_seg = 180) : m_nome(""), m_ativo(false), m_timeout(timeout_seg > 0 ? timeout_seg : 180) {}
                    ~CRegistroMagic() { Liberar(); }

   static string     NomeDaVariavel(const long magic) { return "BF.MAGIC." + IntegerToString(magic); }

   // true = registrou (ou assumiu um registro abandonado); false = magic em uso por outro robô
   bool              Registrar(const long magic, const datetime agora)
   {
      if(magic == 0) return false;
      const string nome = NomeDaVariavel(magic);
      if(m_ativo && m_nome == nome)                       // o próprio dono renovando o registro
      {
         GlobalVariableSet(nome, (double)agora);
         return true;
      }
      if(GlobalVariableCheck(nome))
      {
         const long dif = (long)agora - (long)GlobalVariableGet(nome);
         if(dif >= 0 && dif < m_timeout) return false;      // batimento recente: em uso
         // dif < 0 (relógio voltou) ou >= timeout: abandonado
      }
      if(GlobalVariableSet(nome, (double)agora) == 0) return false;
      m_nome = nome; m_ativo = true;
      return true;
   }

   // A cada ~60 s (OnTimer)
   void              Batimento(const datetime agora)
   {
      if(m_ativo) GlobalVariableSet(m_nome, (double)agora);
   }

   void              Liberar()
   {
      if(m_ativo) { GlobalVariableDel(m_nome); m_ativo = false; }
   }

   bool              Ativo() const { return m_ativo; }
   string            Nome() const  { return m_nome; }
};

#endif
