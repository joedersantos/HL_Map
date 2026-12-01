//+------------------------------------------------------------------+
//| CExecucaoFalsa — registra as ordens e reflete o estado na        |
//| CContaFalsa (que não é dona). Permite testar o orquestrador sem  |
//| mercado.                                                         |
//+------------------------------------------------------------------+
#ifndef BF_CEXECUCAOFALSA_MQH
#define BF_CEXECUCAOFALSA_MQH

#include "..\..\Nucleo\CExecucao.mqh"
#include "CContaFalsa.mqh"

struct SBfChamadaExec
{
   string          tipo;       // ENVIAR | STOP | PARCIAL | FECHAR
   ENUM_BF_DIRECAO direcao;
   double          volume;
   double          sl;
   double          tp;
   double          novo_stop;
   string          comentario;
};

class CExecucaoFalsa : public CExecucao
{
private:
   CContaFalsa      *m_conta;
   SBfChamadaExec    m_chamadas[];

   void              Registrar(const string tipo, const ENUM_BF_DIRECAO d, const double vol, const double sl, const double tp, const double ns, const string com)
   {
      const int n = ArraySize(m_chamadas);
      ArrayResize(m_chamadas, n + 1);
      m_chamadas[n].tipo = tipo; m_chamadas[n].direcao = d; m_chamadas[n].volume = vol;
      m_chamadas[n].sl = sl; m_chamadas[n].tp = tp; m_chamadas[n].novo_stop = ns; m_chamadas[n].comentario = com;
   }

public:
   double            preco_mercado;      // preço usado como preço de abertura
   bool              falhar_envio;
   bool              falhar_modificacao;
   bool              falhar_fechamento;
   string            simbolo;
   long              magic;
   bool              iniciou;

                     CExecucaoFalsa() : m_conta(NULL), preco_mercado(1.10000), falhar_envio(false), falhar_modificacao(false), falhar_fechamento(false), magic(0), iniciou(false) {}

   // a conta NÃO é de propriedade da execução falsa
   void              ConectarConta(CContaFalsa *c) { m_conta = c; }

   int               Total() const { return ArraySize(m_chamadas); }
   SBfChamadaExec    Chamada(const int i) const { return m_chamadas[i]; }
   int               Contar(const string tipo) const
   {
      int c = 0;
      for(int i = 0; i < ArraySize(m_chamadas); i++) if(m_chamadas[i].tipo == tipo) c++;
      return c;
   }
   void              LimparChamadas() { ArrayResize(m_chamadas, 0); }

   virtual bool      Iniciar(const string simb, const long mg, const int desvio_pontos, CLogger *log) { simbolo = simb; magic = mg; iniciou = true; return true; }

   virtual bool      Enviar(const ENUM_BF_DIRECAO direcao, const double volume, const double sl, const double tp, const string comentario)
   {
      Registrar("ENVIAR", direcao, volume, sl, tp, 0.0, comentario);
      if(falhar_envio) return false;
      if(m_conta != NULL)
      {
         SBfPosicao p = m_conta.posicao;
         if(p.existe && p.direcao == direcao)
         {
            p.preco_abertura = (p.preco_abertura * p.volume + preco_mercado * volume) / (p.volume + volume);
            p.volume += volume;
         }
         else
         {
            p.existe = true; p.direcao = direcao; p.volume = volume; p.preco_abertura = preco_mercado;
            p.tempo_abertura = m_conta.hora; p.mista = false; p.lucro_flutuante = 0.0;
         }
         p.stop = sl; p.alvo = tp; p.preco_atual = preco_mercado;
         m_conta.posicao = p;
      }
      return true;
   }
   virtual bool      ModificarStop(const double novo_stop)
   {
      Registrar("STOP", BF_NENHUMA, 0.0, 0.0, 0.0, novo_stop, "");
      if(falhar_modificacao) return false;
      if(m_conta != NULL && m_conta.posicao.existe) m_conta.posicao.stop = novo_stop;
      return true;
   }
   virtual bool      FecharParcial(const double volume)
   {
      Registrar("PARCIAL", BF_NENHUMA, volume, 0.0, 0.0, 0.0, "");
      if(falhar_fechamento) return false;
      if(m_conta != NULL && m_conta.posicao.existe)
      {
         m_conta.posicao.volume -= volume;
         if(m_conta.posicao.volume <= 1e-8) m_conta.SemPosicao();
      }
      return true;
   }
   virtual bool      FecharTudo()
   {
      Registrar("FECHAR", BF_NENHUMA, 0.0, 0.0, 0.0, 0.0, "");
      if(falhar_fechamento) return false;
      if(m_conta != NULL) m_conta.SemPosicao();
      return true;
   }
   virtual string    Nome() { return "ExecucaoFalsa"; }
};

#endif
