//+------------------------------------------------------------------+
//| Tipos.mqh — tipos compartilhados do núcleo do Bifrost (§7.2)     |
//| B2 entregou ENUM_BF_NIVEL_LOG; a B3 só ACRESCENTA (BF-DEC-028).  |
//+------------------------------------------------------------------+
#ifndef BF_TIPOS_MQH
#define BF_TIPOS_MQH

#property strict

// Serviços do núcleo entregues às peças no Iniciar() (BF-DEC-035)
class CLogger;
class CConta;
class CEstatisticasOperacoes;

//--- Log (B2)
enum ENUM_BF_NIVEL_LOG
{
   BF_LOG_NENHUM = 0,   // nada
   BF_LOG_ERRO   = 1,   // só erros
   BF_LOG_AVISO  = 2,   // erros e avisos
   BF_LOG_INFO   = 3,   // + decisões (padrão)
   BF_LOG_DEBUG  = 4    // + detalhes
};

//--- Direção
enum ENUM_BF_DIRECAO { BF_NENHUMA = 0, BF_COMPRA = 1, BF_VENDA = -1 };

//--- Modo da conta (TS-05: netting e hedging tratados explicitamente)
enum ENUM_BF_MODO_CONTA { BF_CONTA_NETTING = 0, BF_CONTA_HEDGING = 1 };

//--- Política diante de posição já existente (§7.3 passo 3)
enum ENUM_BF_POLITICA_POSICAO
{
   BF_POS_IGNORAR_SINAL      = 0,   // com posição oposta aberta, o sinal é descartado
   BF_POS_REVERTER_APOS_FECHAR = 1  // fecha, confirma o fechamento e só então abre a nova (TS-06)
};

//--- Sinal produzido pelo gatilho
struct SBfSinal
{
   ENUM_BF_DIRECAO direcao;
   datetime        tempo_barra;        // barra fechada que gerou o sinal (sem look-ahead, MQ-01)
   double          preco_referencia;   // ex.: fechamento da barra de sinal
   double          nivel_estrutural;   // ex.: linha do HiLo (CStopEstrutural); 0 = nenhum
};

//--- Especificação do símbolo (vem de CConta.InfoSimbolo)
struct SBfInfoSimbolo
{
   string simbolo;
   double tick_size;
   double tick_value;
   double point;
   int    digits;
   double vol_min;
   double vol_max;
   double vol_step;
   int    stops_level;     // pontos
   int    freeze_level;    // pontos
   double bid;
   double ask;
};

//--- Contexto do dimensionamento
struct SBfContextoDimensionamento
{
   ENUM_BF_DIRECAO direcao;
   double          capital_base;       // saldo × capital alocado (§7.7)
   double          preco_entrada;
   double          preco_stop;
   double          valor_tick;         // SYMBOL_TRADE_TICK_VALUE
   double          tamanho_tick;       // SYMBOL_TRADE_TICK_SIZE
   double          vol_min;            // SYMBOL_VOLUME_MIN
   double          vol_max;            // SYMBOL_VOLUME_MAX
   double          vol_step;           // SYMBOL_VOLUME_STEP
};

//--- Ordem planejada pela gestão de entrada
struct SBfOrdemEntrada
{
   double   volume;
   double   preco_planejado;   // preço em que a parcela entra (cálculo do risco); 0 = a mercado, usa o preço de entrada
   bool     a_mercado;         // true = enviar já
   int      expira_barras;     // parcela pendente: nº de barras até expirar (0 = sem limite)
};

//--- Tipos de ordem (BF-DEC-082). O manejo por perna usa só BF_ORDEM_MERCADO; STOP e LIMITE ficam registrados.
enum ENUM_BF_TIPO_ORDEM
{
   BF_ORDEM_MERCADO = 0,   // executa já, ao melhor preço atual
   BF_ORDEM_STOP    = 1,   // pendente: dispara quando o preço chega ao valor ROMPENDO (venda abaixo / compra acima do preço atual)
   BF_ORDEM_LIMITE  = 2    // pendente: executa quando o preço chega ao valor A FAVOR (venda acima / compra abaixo do preço atual)
};

//--- Manejo por perna (BF-DEC-081)
enum ENUM_BF_MODO_PERNA { BF_PERNA_FIXA = 0, BF_PERNA_MOVEL = 1 };
struct SBfPerna
{
   ENUM_BF_MODO_PERNA modo;
   double             volume_pct;       // % do volume total (a soma das pernas = 100)
   double             guard_rail_pct;   // perda máxima da entrada, % do preço de execução (> 0)
   double             stop_pct;         // perna fixa: stop em % do preço de execução
   double             take_pct;         // perna fixa: take em % do preço de execução
};

//--- Posição do robô (agregada por símbolo + magic)
struct SBfPosicao
{
   bool            existe;
   ENUM_BF_DIRECAO direcao;
   double          volume;
   double          preco_abertura;
   double          stop;              // 0 = sem stop
   double          alvo;              // 0 = sem alvo
   double          lucro_flutuante;   // lucro + swap da posição aberta
   double          preco_atual;       // preço de saída (Bid para compra, Ask para venda)
   datetime        tempo_abertura;
   bool            mista;             // hedging com posições nos dois sentidos
};

//--- Ações propostas pelos manejos
enum ENUM_BF_ACAO { BF_ACAO_NADA, BF_ACAO_MOVER_STOP, BF_ACAO_SAIDA_PARCIAL, BF_ACAO_SAIDA_TOTAL };
struct SBfAcaoManejo
{
   ENUM_BF_ACAO tipo;
   double       novo_stop;
   double       volume;
   string       motivo;
   string       origem;    // Nome() da peça que propôs (preenchido pelo orquestrador)
};

//--- Operação encerrada = uma posição (entradas e saídas parciais formam UMA operação, §7.6.2)
struct SBfOperacao
{
   ulong           id_posicao;
   datetime        tempo_fechamento;
   double          resultado;       // lucro + swap + comissão líquida
   double          volume;
   ENUM_BF_DIRECAO direcao;
};

//--- Estatística de uma janela de operações (Kelly)
struct SBfEstatisticaJanela
{
   int    n;            // operações na janela
   int    ganhos;
   int    perdas;       // inclui zero a zero
   double taxa_acerto;  // W
   double payoff;       // R (0 se indefinido)
   double kelly;        // f
   bool   valida;       // false se n = 0
};

//--- Serviços do núcleo entregues às peças (as peças só conhecem isto, §7.4 item 1)
struct SBfServicos
{
   CLogger                *log;
   CConta                 *conta;
   CEstatisticasOperacoes *estatisticas;
};

#endif // BF_TIPOS_MQH
