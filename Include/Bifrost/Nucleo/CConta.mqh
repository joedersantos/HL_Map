//+------------------------------------------------------------------+
//| CConta — contrato da conta (BF-DEC-032). Implementações:         |
//|   CContaMT5 (real) e CContaFalsa (testes). Só leitura.           |
//+------------------------------------------------------------------+
#ifndef BF_CCONTA_MQH
#define BF_CCONTA_MQH

#include "Tipos.mqh"

class CConta
{
public:
   virtual               ~CConta() {}
   virtual double         Saldo() = 0;
   virtual double         Patrimonio() = 0;
   virtual double         MargemLivre() = 0;
   virtual ENUM_BF_MODO_CONTA ModoConta() = 0;
   virtual datetime       HoraServidor() = 0;                        // define o "dia" da trava de perda diária
   virtual bool           InfoSimbolo(const string simbolo, SBfInfoSimbolo &info) = 0;
   // Margem para abrir `volume` a `preco`; < 0 = indisponível (a trava de margem então não opera)
   virtual double         MargemNecessaria(const string simbolo, const ENUM_BF_DIRECAO direcao, const double volume, const double preco) = 0;
   // Posição agregada do robô (símbolo + magic). p.existe = false quando não há; false só em erro.
   virtual bool           Posicao(const long magic, const string simbolo, SBfPosicao &p) = 0;
   // Há posição de OUTRO magic no símbolo? (BF-DEC-076, L-01). Padrão false: implementações antigas não mudam.
   virtual bool           PosicaoAlheia(const long magic, const string simbolo) { return false; }
   // Login da conta (chave da persistência, L-03). Padrão 0: implementações antigas não mudam.
   virtual long           Login() { return 0; }
   // Roda no Strategy Tester? (BF-DEC-088: InpTravaRiscoBacktestOff só vale lá). Padrão false: implementações antigas não mudam.
   virtual bool           EmTester() { return false; }
   virtual string         Nome() = 0;
};

#endif
