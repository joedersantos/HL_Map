//+------------------------------------------------------------------+
//| CExecucao — contrato de execução de ordens (BF-DEC-032).         |
//| Implementações: CExecucaoMT5 (sobre CTrade) e CExecucaoFalsa.    |
//| Toda operação devolve bool e o motivo vai para o logger (§7.8).  |
//+------------------------------------------------------------------+
#ifndef BF_CEXECUCAO_MQH
#define BF_CEXECUCAO_MQH

#include "Tipos.mqh"
#include "CLogger.mqh"

class CExecucao
{
public:
   virtual          ~CExecucao() {}
   // desvio em pontos; o logger não é dono (quem cria é o orquestrador)
   virtual bool      Iniciar(const string simbolo, const long magic, const int desvio_pontos, CLogger *log) = 0;
   // Envia a mercado com SL nativo junto da ordem (TS-10). sl/tp = 0 => sem.
   virtual bool      Enviar(const ENUM_BF_DIRECAO direcao, const double volume, const double sl, const double tp, const string comentario) = 0;
   virtual bool      ModificarStop(const double novo_stop) = 0;
   virtual bool      FecharParcial(const double volume) = 0;
   // Fecha tudo do robô neste símbolo. true só quando o fechamento foi CONFIRMADO (TS-06).
   virtual bool      FecharTudo() = 0;
   virtual string    Nome() = 0;
};

#endif
