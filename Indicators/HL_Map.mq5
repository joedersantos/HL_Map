//+------------------------------------------------------------------+
//| HL_Map.mq5 — máximas e mínimas de Mês, Semana e Dia ainda não    |
//| superadas (HL Map). Regras em SPEC.md.                           |
//+------------------------------------------------------------------+
#property strict
#property version   "1.00"
#property description "HL Map: máximas e mínimas de mês, semana e dia não testadas"
#property indicator_chart_window
#property indicator_buffers 2
#property indicator_plots   2
#property indicator_label1  "Maxima acima"
#property indicator_type1   DRAW_NONE
#property indicator_label2  "Minima abaixo"
#property indicator_type2   DRAW_NONE

#include "..\Include\HL_Map\CGerenciadorNiveis.mqh"

// Ordem dos parâmetros = ordem do iCustom; cada "input group" ocupa um parâmetro ("").
input group "Geral"
input ENUM_HLM_MODO_ROMPIMENTO InpModoRompimento = ROMP_TICK; // Modo de rompimento
input int             InpLookbackMeses        = 12;           // Lookback: meses fechados (1-60)
input int             InpLookbackSemanas      = 12;           // Lookback: semanas fechadas (1-104)
input int             InpLookbackDias         = 20;           // Lookback: dias fechados (1-250)
input bool            InpPrioridadeHierarquica = true;        // Sobreposição: só o superior (Mês>Semana>Dia)
input bool            InpMostrarRotulo        = true;         // Mostrar rótulo
input bool            InpRotuloComPreco       = true;         // Rótulo com preço
input int             InpTamanhoFonte         = 8;            // Tamanho da fonte do rótulo
input bool            InpLinhasAoFundo        = true;         // Linhas atrás dos candles

input group "Máxima do Mês (MH)"
input bool            InpMH_Exibir    = true;           // MH: exibir
input color           InpMH_Cor       = clrRed;         // MH: cor
input ENUM_LINE_STYLE InpMH_Estilo    = STYLE_SOLID;    // MH: estilo (não sólido só com espessura 1)
input int             InpMH_Espessura = 3;              // MH: espessura (1-5)

input group "Mínima do Mês (ML)"
input bool            InpML_Exibir    = true;           // ML: exibir
input color           InpML_Cor       = clrLime;        // ML: cor
input ENUM_LINE_STYLE InpML_Estilo    = STYLE_SOLID;    // ML: estilo (não sólido só com espessura 1)
input int             InpML_Espessura = 3;              // ML: espessura (1-5)

input group "Máxima da Semana (WH)"
input bool            InpWH_Exibir    = true;           // WH: exibir
input color           InpWH_Cor       = clrOrange;      // WH: cor
input ENUM_LINE_STYLE InpWH_Estilo    = STYLE_DASH;     // WH: estilo (não sólido só com espessura 1)
input int             InpWH_Espessura = 2;              // WH: espessura (1-5)

input group "Mínima da Semana (WL)"
input bool            InpWL_Exibir    = true;           // WL: exibir
input color           InpWL_Cor       = clrDodgerBlue;  // WL: cor
input ENUM_LINE_STYLE InpWL_Estilo    = STYLE_DASH;     // WL: estilo (não sólido só com espessura 1)
input int             InpWL_Espessura = 2;              // WL: espessura (1-5)

input group "Máxima do Dia (DH)"
input bool            InpDH_Exibir    = true;           // DH: exibir
input color           InpDH_Cor       = clrSilver;      // DH: cor
input ENUM_LINE_STYLE InpDH_Estilo    = STYLE_DOT;      // DH: estilo (não sólido só com espessura 1)
input int             InpDH_Espessura = 1;              // DH: espessura (1-5)

input group "Mínima do Dia (DL)"
input bool            InpDL_Exibir    = true;           // DL: exibir
input color           InpDL_Cor       = clrSilver;      // DL: cor
input ENUM_LINE_STYLE InpDL_Estilo    = STYLE_DOT;      // DL: estilo (não sólido só com espessura 1)
input int             InpDL_Espessura = 1;              // DL: espessura (1-5)

// depois deste tempo sem os dados, usa o histórico que houver
#define HLM_ESPERA_MS 15000

double              g_acima[];
double              g_abaixo[];
CGerenciadorNiveis  g_gerenciador;
CHlmDados          *g_dados = NULL;
bool                g_precisaRecalcular = true;
ulong               g_inicioEspera = 0;
bool                g_timerLigado = false;
bool                g_avisouEspera = false;
datetime            g_ultimaBarra = 0;

void DefinirTipo(SHlmConfig &c, const ENUM_HLM_TIPO tipo, const bool exibir, const color cor,
                 const ENUM_LINE_STYLE estilo, const int espessura)
{
   c.exibir[(int)tipo] = exibir;
   c.cor[(int)tipo] = cor;
   c.estilo[(int)tipo] = estilo;
   c.espessura[(int)tipo] = espessura;
}

void MontarConfig(SHlmConfig &c)
{
   c.modo = InpModoRompimento;
   c.lookbackMeses = InpLookbackMeses;
   c.lookbackSemanas = InpLookbackSemanas;
   c.lookbackDias = InpLookbackDias;
   DefinirTipo(c, HLM_MH, InpMH_Exibir, InpMH_Cor, InpMH_Estilo, InpMH_Espessura);
   DefinirTipo(c, HLM_ML, InpML_Exibir, InpML_Cor, InpML_Estilo, InpML_Espessura);
   DefinirTipo(c, HLM_WH, InpWH_Exibir, InpWH_Cor, InpWH_Estilo, InpWH_Espessura);
   DefinirTipo(c, HLM_WL, InpWL_Exibir, InpWL_Cor, InpWL_Estilo, InpWL_Espessura);
   DefinirTipo(c, HLM_DH, InpDH_Exibir, InpDH_Cor, InpDH_Estilo, InpDH_Espessura);
   DefinirTipo(c, HLM_DL, InpDL_Exibir, InpDL_Cor, InpDL_Estilo, InpDL_Espessura);
   c.prioridade = InpPrioridadeHierarquica;
   c.mostrarRotulo = InpMostrarRotulo;
   c.rotuloComPreco = InpRotuloComPreco;
   c.tamanhoFonte = InpTamanhoFonte;
   c.linhasAoFundo = InpLinhasAoFundo;
   c.tfGrafico = (ENUM_TIMEFRAMES)_Period;
   c.tick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   c.digitos = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   c.prefixo = HLM_PREFIXO;
   c.grafico = 0;
}

int OnInit()
{
   SHlmConfig cfg;
   MontarConfig(cfg);

   SetIndexBuffer(0, g_acima, INDICATOR_DATA);
   SetIndexBuffer(1, g_abaixo, INDICATOR_DATA);
   ArraySetAsSeries(g_acima, false);
   ArraySetAsSeries(g_abaixo, false);
   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(1, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   IndicatorSetInteger(INDICATOR_DIGITS, cfg.digitos);
   IndicatorSetString(INDICATOR_SHORTNAME, "HL Map");

   const string motivo = HlmValidarConfig(cfg);
   if(motivo != "")
   {
      PrintFormat("HL Map: %s.", motivo);
      return INIT_PARAMETERS_INCORRECT;
   }

   g_dados = new CHlmDadosMT5(_Symbol);
   if(!g_gerenciador.Iniciar(cfg, g_dados)) return INIT_FAILED;

   g_precisaRecalcular = true;
   g_inicioEspera = 0;
   g_timerLigado = false;
   g_avisouEspera = false;
   g_ultimaBarra = 0;
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   g_timerLigado = false;
   g_gerenciador.Liberar();
   ObjectsDeleteAll(0, HLM_PREFIXO);
   if(CheckPointer(g_dados) == POINTER_DYNAMIC) delete g_dados;
   g_dados = NULL;
   ChartRedraw();
}

// Recálculo completo; se o histórico não chegou, tenta de novo no próximo OnCalculate/OnTimer.
void TentarRecalcular(const datetime &tempos[], const double &maximas[], const double &minimas[],
                      const double &fechamentos[], const int total)
{
   const bool usarDisponivel = (g_inicioEspera > 0 && GetTickCount64() - g_inicioEspera >= HLM_ESPERA_MS);
   if(g_gerenciador.Recalcular(tempos, maximas, minimas, fechamentos, total, usarDisponivel) == HLM_OK)
   {
      g_precisaRecalcular = false;
      g_inicioEspera = 0;
      if(g_timerLigado) { EventKillTimer(); g_timerLigado = false; }
      return;
   }
   g_precisaRecalcular = true;
   if(g_inicioEspera == 0) g_inicioEspera = GetTickCount64();
   if(!g_avisouEspera)
   {
      g_avisouEspera = true;
      PrintFormat("HL Map: aguardando histórico (%s).", g_gerenciador.MotivoPendente());
   }
   if(!g_timerLigado) g_timerLigado = EventSetTimer(1);   // sem tick (mercado fechado) também há nova tentativa
}

void AtualizarBuffers(const double preco)
{
   const int n = ArraySize(g_acima);
   if(n < 1 || ArraySize(g_abaixo) != n) return;
   double acima, abaixo;
   g_gerenciador.MaisProximos(preco, acima, abaixo);
   g_acima[n - 1] = acima;
   g_abaixo[n - 1] = abaixo;
}

int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   if(rates_total < 1) return 0;
   ArraySetAsSeries(time, false);
   ArraySetAsSeries(high, false);
   ArraySetAsSeries(low, false);
   ArraySetAsSeries(close, false);

   const int ultimo = rates_total - 1;
   const bool recarga = (prev_calculated <= 0);

   // primeiro candle ainda não testado por completo: a antiga barra em formação
   int primeiroNovo = ultimo;
   if(!recarga)
      while(primeiroNovo > 0 && time[primeiroNovo] > g_ultimaBarra) primeiroNovo--;

   if(recarga)
   {
      ArrayInitialize(g_acima, EMPTY_VALUE);
      ArrayInitialize(g_abaixo, EMPTY_VALUE);
      g_precisaRecalcular = true;
   }
   else
      for(int i = primeiroNovo + 1; i < rates_total; i++)
      {
         g_acima[i] = EMPTY_VALUE;
         g_abaixo[i] = EMPTY_VALUE;
      }

   if(g_gerenciador.PeriodoMudou()) g_precisaRecalcular = true;
   if(g_precisaRecalcular) TentarRecalcular(time, high, low, close, rates_total);

   if(!recarga)
   {
      if(InpModoRompimento == ROMP_TICK)
      {
         double maxima = high[primeiroNovo], minima = low[primeiroNovo];
         for(int i = primeiroNovo + 1; i < rates_total; i++)
         {
            maxima = MathMax(maxima, high[i]);
            minima = MathMin(minima, low[i]);
         }
         g_gerenciador.TestarPrecos(maxima, minima);
      }
      else g_gerenciador.TestarFechamentos(time, close, primeiroNovo, rates_total);
   }

   g_gerenciador.Estender(time[ultimo]);               // só age em barra nova
   AtualizarBuffers(close[ultimo]);
   g_ultimaBarra = time[ultimo];

   if(g_gerenciador.ConsumirAlteracao()) ChartRedraw();
   return rates_total;
}

// Só fica ligado enquanto há recálculo pendente.
void OnTimer()
{
   if(!g_precisaRecalcular)
   {
      EventKillTimer();
      g_timerLigado = false;
      return;
   }
   const int barras = Bars(_Symbol, (ENUM_TIMEFRAMES)_Period);
   if(barras < 1) return;
   datetime tempos[];
   double maximas[], minimas[], fechamentos[];
   const int n = CopyTime(_Symbol, (ENUM_TIMEFRAMES)_Period, 0, barras, tempos);
   if(n < 1
      || CopyHigh(_Symbol, (ENUM_TIMEFRAMES)_Period, 0, n, maximas) != n
      || CopyLow(_Symbol, (ENUM_TIMEFRAMES)_Period, 0, n, minimas) != n
      || CopyClose(_Symbol, (ENUM_TIMEFRAMES)_Period, 0, n, fechamentos) != n)
      return;
   TentarRecalcular(tempos, maximas, minimas, fechamentos, n);
   if(g_precisaRecalcular) return;
   g_ultimaBarra = tempos[n - 1];
   AtualizarBuffers(fechamentos[n - 1]);
   if(g_gerenciador.ConsumirAlteracao()) ChartRedraw();
}
