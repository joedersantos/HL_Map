//+------------------------------------------------------------------+
//| TempoRealHL_Map.mq5 — o indicador recebendo preços ao vivo num   |
//| ativo sintético (símbolo personalizado): rompimento nos dois     |
//| modos, linha que não volta e virada de dia sem recarregar.       |
//+------------------------------------------------------------------+
#property strict
#property script_show_confirm false
#include "..\Include\Bifrost\Teste\BfTest.mqh"

#define IND   "HL_Map\\HL_Map"
#define NOME  "HL Map"
#define PRE   "HLMAP_"

// 2026.11.25 faz máxima 100,00 e mínima 90,00; 2026.11.26 é o dia em andamento
#define DH25  "HLMAP_DH_2026.11.25"
#define DL25  "HLMAP_DL_2026.11.25"
#define DH26  "HLMAP_DH_2026.11.26"

void Barra(MqlRates &r[], const datetime t, const double o, const double h, const double l, const double c)
{
   const int n = ArraySize(r);
   ArrayResize(r, n + 1);
   ZeroMemory(r[n]);
   r[n].time = t; r[n].open = o; r[n].high = h; r[n].low = l; r[n].close = c;
   r[n].tick_volume = 1; r[n].spread = 1;
}

bool CriarAtivo(const string sim)
{
   SymbolSelect(sim, false);
   CustomSymbolDelete(sim);
   if(!CustomSymbolCreate(sim, "HLM")) return false;
   CustomSymbolSetInteger(sim, SYMBOL_DIGITS, 2);
   CustomSymbolSetDouble(sim, SYMBOL_POINT, 0.01);
   CustomSymbolSetDouble(sim, SYMBOL_TRADE_TICK_SIZE, 0.01);
   CustomSymbolSetInteger(sim, SYMBOL_CHART_MODE, SYMBOL_CHART_MODE_BID);
   MqlRates r[];
   Barra(r, D'2026.11.24 10:00', 95.00,  99.00, 91.00, 95.00);
   Barra(r, D'2026.11.25 10:00', 95.00, 100.00, 90.00, 95.00);
   Barra(r, D'2026.11.26 09:55', 95.00,  96.00, 94.00, 95.00);
   if(CustomRatesReplace(sim, D'2026.11.01', D'2026.11.30', r) != ArraySize(r)) return false;
   return SymbolSelect(sim, true);
}

bool Preco(const string sim, const datetime t, const double preco)
{
   MqlTick tk[1];
   ZeroMemory(tk[0]);
   tk[0].time = t;
   tk[0].time_msc = (long)t * 1000;
   tk[0].bid = preco;
   tk[0].ask = preco + 0.01;
   tk[0].flags = TICK_FLAG_BID | TICK_FLAG_ASK;
   return CustomTicksAdd(sim, tk) == 1;
}

// espera a linha existir (ou sumir)
bool Esperar(const long g, const string nome, const bool existe, const int seg = 15)
{
   const ulong ini = GetTickCount64();
   while(GetTickCount64() - ini < (ulong)seg * 1000)
   {
      if((ObjectFind(g, nome) >= 0) == existe) return true;
      Sleep(100);
   }
   return false;
}

// espera o indicador processar o candle (a ponta de uma linha sempre ativa chega nele)
bool Processou(const long g, const datetime candle)
{
   for(int i = 0; i < 150; i++)
   {
      if(ObjectFind(g, DL25) >= 0 && (datetime)ObjectGetInteger(g, DL25, OBJPROP_TIME, 1) == candle) return true;
      Sleep(100);
   }
   return false;
}

// instância nativa do gráfico, via template (iCustom puro desenharia no gráfico deste script)
long AbrirComIndicador(const string sim, const int modo)
{
   const long aux = ChartOpen(sim, PERIOD_M5);
   if(aux == 0) return 0;
   Sleep(1000);
   const int h = iCustom(sim, PERIOD_M5, IND, "", modo);
   bool ok = h != INVALID_HANDLE && ChartIndicatorAdd(aux, 0, h);
   Sleep(1500);
   const string tpl = "\\Files\\hlm_sim_" + IntegerToString(modo) + ".tpl";
   ok = ok && ChartSaveTemplate(aux, tpl);
   ChartIndicatorDelete(aux, 0, NOME);
   ChartClose(aux);
   if(h != INVALID_HANDLE) IndicatorRelease(h);
   Sleep(1000);
   if(!ok) return 0;
   const long g = ChartOpen(sim, PERIOD_M5);
   if(g == 0) return 0;
   Sleep(500);
   if(!ChartApplyTemplate(g, tpl)) { ChartClose(g); return 0; }
   return g;
}

void Fechar(const long g, const string sim)
{
   if(g != 0) { ChartIndicatorDelete(g, 0, NOME); Sleep(500); ChartClose(g); }
   Sleep(1500);
   SymbolSelect(sim, false);
   CustomSymbolDelete(sim);
}

void Fechamento()
{
   const string sim = "HLM_SIM_F";
   if(!CriarAtivo(sim)) { BfCheck("TF-ativo", false, StringFormat("ativo sintético, erro %d", GetLastError())); return; }
   Preco(sim, D'2026.11.26 10:00:10', 95.00);
   const long g = AbrirComIndicador(sim, 1);
   BfCheck("TF-inicial", g != 0 && Esperar(g, DH25, true) && Esperar(g, DL25, true), "linhas de 11.25");
   if(g == 0) { Fechar(g, sim); return; }

   // pavio a 100,50 e fechamento 99,90
   Preco(sim, D'2026.11.26 10:01:00', 100.50);
   Preco(sim, D'2026.11.26 10:02:00', 99.90);
   Preco(sim, D'2026.11.26 10:05:10', 99.50);
   BfCheck("TF-pavio", Processou(g, D'2026.11.26 10:05') && ObjectFind(g, DH25) >= 0, "High 100,50 Close 99,90 mantém");

   // candle 10:05 passa por 100,01 e ainda está aberto
   Preco(sim, D'2026.11.26 10:07:00', 100.01);
   Sleep(2000);
   BfCheck("TF-aberto", ObjectFind(g, DH25) >= 0, "candle aberto não apaga");
   Preco(sim, D'2026.11.26 10:10:10', 99.50);                 // 10:05 fecha em 100,01
   BfCheck("TF-fechou", Esperar(g, DH25, false) && ObjectFind(g, DH25 + "_R") < 0 && ObjectFind(g, DL25) >= 0,
           "apaga linha e rótulo quando fecha");

   // M15: o candle 10:00-10:15 ainda não fechou além do nível, então a linha existe nele
   ChartSetSymbolPeriod(g, sim, PERIOD_M15);
   BfCheck("TF-M15", Processou(g, D'2026.11.26 10:00') && Esperar(g, DH25, true), "cada timeframe usa os próprios candles");
   ChartSetSymbolPeriod(g, sim, PERIOD_M5);
   BfCheck("TF-nao-volta", Processou(g, D'2026.11.26 10:10') && ObjectFind(g, DH25) < 0, "recálculo no M5 não traz de volta");

   // virada de dia sem recarregar: surge a máxima de 11.26 (100,50)
   Preco(sim, D'2026.11.27 10:00:10', 99.00);
   BfCheck("TF-virada", Esperar(g, DH26, true) && MathAbs(ObjectGetDouble(g, DH26, OBJPROP_PRICE, 0) - 100.50) < 1e-9
                        && (datetime)ObjectGetInteger(g, DH26, OBJPROP_TIME, 0) == D'2026.11.26 10:00'
                        && ObjectFind(g, DH25) < 0, "nível novo no candle de origem; o rompido segue fora");
   Fechar(g, sim);
}

void Tick()
{
   const string sim = "HLM_SIM_T";
   if(!CriarAtivo(sim)) { BfCheck("TT-ativo", false, StringFormat("ativo sintético, erro %d", GetLastError())); return; }
   Preco(sim, D'2026.11.26 10:00:10', 95.00);
   const long g = AbrirComIndicador(sim, 0);
   BfCheck("TT-inicial", g != 0 && Esperar(g, DH25, true) && Esperar(g, DL25, true), "linhas de 11.25");
   if(g == 0) { Fechar(g, sim); return; }

   Preco(sim, D'2026.11.26 10:01:00', 100.00);
   Sleep(2000);
   BfCheck("TT-toque", ObjectFind(g, DH25) >= 0, "toque exato mantém");
   Preco(sim, D'2026.11.26 10:02:00', 100.01);
   BfCheck("TT-rompe", Esperar(g, DH25, false) && ObjectFind(g, DL25) >= 0, "1 tick além apaga no mesmo candle");
   Preco(sim, D'2026.11.27 10:00:10', 99.00);
   BfCheck("TT-virada", Esperar(g, DH26, true) && MathAbs(ObjectGetDouble(g, DH26, OBJPROP_PRICE, 0) - 100.01) < 1e-9
                        && ObjectFind(g, DH25) < 0, "nível novo sem recarregar");
   Fechar(g, sim);
}

void OnStart()
{
   Fechamento();
   Tick();
   BfFinalizar();
}
