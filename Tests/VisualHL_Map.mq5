//+------------------------------------------------------------------+
//| VisualHL_Map.mq5 — o indicador em gráficos reais, comparado com  |
//| uma implementação ingênua, e capturas.                           |
//| Capturas em MQL5\Files\HL_Map_captura\                           |
//+------------------------------------------------------------------+
#property strict
#property script_show_confirm false
#include "..\Include\Bifrost\Teste\BfTest.mqh"

#define IND   "HL_Map\\HL_Map"
#define NOME  "HL Map"
#define PRE   "HLMAP_"
#define PASTA "HL_Map_captura"

struct SNivel
{
   string   nome;
   int      tipo;      // 0 MH, 1 ML, 2 WH, 3 WL, 4 DH, 5 DL
   double   preco;
   datetime origem;
};

string Sigla(const int t) { const string s[6] = { "MH", "ML", "WH", "WL", "DH", "DL" }; return s[t]; }

bool Conectar()
{
   for(int i = 0; i < 300 && !TerminalInfoInteger(TERMINAL_CONNECTED); i++) Sleep(100);
   return TerminalInfoInteger(TERMINAL_CONNECTED) != 0;
}

int Copiar(const string sim, const ENUM_TIMEFRAMES tf, const int quantidade, MqlRates &r[])
{
   int n = -1;
   for(int i = 0; i < 100; i++)
   {
      n = CopyRates(sim, tf, 0, quantidade, r);
      if(n > 0 && SeriesInfoInteger(sim, tf, SERIES_SYNCHRONIZED)) break;
      Sleep(100);
   }
   return n;
}

// Só o intervalo necessário: pedir mais histórico do que existe faz o terminal baixar em blocos
// e reconstruir as séries do símbolo enquanto o teste roda.
int CopiarDesde(const string sim, const ENUM_TIMEFRAMES tf, const datetime de, MqlRates &r[])
{
   int n = -1;
   for(int i = 0; i < 100; i++)
   {
      n = CopyRates(sim, tf, de, TimeCurrent() + 86400, r);
      if(n > 0) break;
      Sleep(100);
   }
   return n;
}

// Oráculo ingênuo: tudo do zero, linha a linha, sem usar o código do indicador.
bool Oraculo(const string sim, const ENUM_TIMEFRAMES grafico, const bool fechamento, const int lbMes,
             const int lbSem, const int lbDia, SNivel &saida[])
{
   ArrayResize(saida, 0);
   const int digitos = (int)SymbolInfoInteger(sim, SYMBOL_DIGITS);
   const double tick = SymbolInfoDouble(sim, SYMBOL_TRADE_TICK_SIZE);
   MqlRates g[], varredura[], dias[];
   MqlRates meses[];
   if(Copiar(sim, PERIOD_MN1, lbMes + 1, meses) <= 0) return false;
   // início do período mais antigo que pode gerar nível neste gráfico
   datetime desde = meses[0].time;
   if(PeriodSeconds(PERIOD_MN1) <= PeriodSeconds(grafico)) return false;
   MqlRates semanas[], diasPer[];
   if(PeriodSeconds(PERIOD_W1) > PeriodSeconds(grafico) && Copiar(sim, PERIOD_W1, lbSem + 1, semanas) > 0)
      desde = MathMin(desde, semanas[0].time);
   if(PeriodSeconds(PERIOD_D1) > PeriodSeconds(grafico) && Copiar(sim, PERIOD_D1, lbDia + 1, diasPer) > 0)
      desde = MathMin(desde, diasPer[0].time);
   const int ng = Copiar(sim, grafico, Bars(sim, grafico), g);
   // Tick: varre o H1. Fechamento: os candles fechados do próprio gráfico.
   const ENUM_TIMEFRAMES tfV = fechamento ? grafico : PERIOD_H1;
   int nv = 0;
   if(fechamento) nv = (ng > 0) ? ArrayCopy(varredura, g) : 0;
   else nv = CopiarDesde(sim, tfV, desde, varredura);
   // no Fechamento conta o candle que fecha depois do fim do período
   const int duracao = fechamento ? PeriodSeconds(grafico) : 1;
   const int nd = CopiarDesde(sim, PERIOD_D1, desde - 14 * 86400, dias);
   if(ng <= 0 || nv <= 0 || nd <= 0) return false;

   SNivel todos[];
   const ENUM_TIMEFRAMES tfs[3] = { PERIOD_MN1, PERIOD_W1, PERIOD_D1 };
   const int lb[3] = { lbMes, lbSem, lbDia };
   for(int p = 0; p < 3; p++)
   {
      if(PeriodSeconds(tfs[p]) <= PeriodSeconds(grafico)) continue;
      MqlRates per[];
      const int np = Copiar(sim, tfs[p], lb[p] + 1, per);
      if(np <= 0) return false;
      for(int i = 0; i < np - 1; i++)
      {
         const datetime ini = per[i].time, fim = per[i + 1].time;
         for(int lado = 0; lado < 2; lado++)
         {
            const double nivel = NormalizeDouble(lado == 0 ? per[i].high : per[i].low, digitos);
            // a varredura precisa cobrir o fim do período, senão não dá para afirmar que está ativo
            if(!fechamento && varredura[0].time > fim) return false;
            bool rompido = false;
            for(int k = nv - 1; k >= 0 && varredura[k].time + duracao > fim && !rompido; k--)
            {
               if(fechamento)
               {
                  if(k == nv - 1) continue;
                  const double c = NormalizeDouble(varredura[k].close, digitos);
                  rompido = (lado == 0) ? (c > nivel) : (c < nivel);
               }
               else rompido = (lado == 0)
                              ? NormalizeDouble(varredura[k].high, digitos) >= NormalizeDouble(nivel + tick, digitos)
                              : NormalizeDouble(varredura[k].low, digitos) <= NormalizeDouble(nivel - tick, digitos);
            }
            if(rompido) continue;
            // candle de origem
            datetime origem = 0, primeiro = 0;
            if(grafico == PERIOD_W1)
            {
               datetime dia = 0;
               for(int k = 0; k < nd && dia == 0; k++)
                  if(dias[k].time >= ini && dias[k].time < fim
                     && NormalizeDouble(lado == 0 ? dias[k].high : dias[k].low, digitos) == nivel) dia = dias[k].time;
               for(int k = 0; k < ng; k++)
                  if(g[k].time <= dia && dia < g[k].time + 7 * 86400) origem = g[k].time;
            }
            else
               for(int k = 0; k < ng && origem == 0; k++)
               {
                  if(g[k].time < ini || g[k].time >= fim) continue;
                  if(primeiro == 0) primeiro = g[k].time;
                  if(NormalizeDouble(lado == 0 ? g[k].high : g[k].low, digitos) == nivel) origem = g[k].time;
               }
            if(origem == 0) origem = primeiro;
            if(origem == 0) continue;
            const int n = ArraySize(todos);
            ArrayResize(todos, n + 1, 256);
            todos[n].tipo = 2 * p + lado;
            todos[n].preco = nivel;
            todos[n].origem = origem;
            todos[n].nome = PRE + Sigla(2 * p + lado) + "_" + TimeToString(ini, TIME_DATE);
         }
      }
   }
   // sobreposição: mesmo lado, preço e origem; fica o de período maior
   for(int i = 0; i < ArraySize(todos); i++)
   {
      bool coberto = false;
      for(int j = 0; j < ArraySize(todos); j++)
         if(todos[j].tipo % 2 == todos[i].tipo % 2 && todos[j].tipo / 2 < todos[i].tipo / 2
            && todos[j].preco == todos[i].preco && todos[j].origem == todos[i].origem) coberto = true;
      if(coberto) continue;
      const int n = ArraySize(saida);
      ArrayResize(saida, n + 1, 256);
      saida[n] = todos[i];
   }
   return true;
}

int ContarLinhas(const long g, const string prefixoSigla = "")
{
   int n = 0;
   for(int i = ObjectsTotal(g, -1, -1) - 1; i >= 0; i--)
   {
      const string s = ObjectName(g, i, -1, -1);
      if(StringFind(s, PRE + prefixoSigla) == 0 && (ENUM_OBJECT)ObjectGetInteger(g, s, OBJPROP_TYPE) == OBJ_TREND) n++;
   }
   return n;
}

int ContarObjetos(const long g)
{
   int n = 0;
   for(int i = ObjectsTotal(g, -1, -1) - 1; i >= 0; i--)
      if(StringFind(ObjectName(g, i, -1, -1), PRE) == 0) n++;
   return n;
}

// espera a quantidade de linhas parar de mudar por 2 s; devolve os milissegundos até a última mudança
int Esperar(const long g, const int segundos, const bool esperaAlgo = true)
{
   const ulong ini = GetTickCount64();
   ulong mudou = ini;
   int anterior = -1;
   while(GetTickCount64() - ini < (ulong)segundos * 1000)
   {
      const int n = ContarLinhas(g);
      if(n != anterior) { anterior = n; mudou = GetTickCount64(); }
      else if((n > 0 || !esperaAlgo) && GetTickCount64() - mudou >= 2000) break;
      Sleep(100);
   }
   return (int)(mudou - ini);
}

// diferenças entre o gráfico e o oráculo ("" = iguais)
string Diferencas(const long g, const SNivel &esperado[])
{
   string d = "";
   const datetime atual = iTime(ChartSymbol(g), ChartPeriod(g), 0);
   int erros = 0;
   for(int i = 0; i < ArraySize(esperado); i++)
   {
      const string s = esperado[i].nome;
      string e = "";
      if(ObjectFind(g, s) < 0) e = "falta " + s;
      else if(MathAbs(ObjectGetDouble(g, s, OBJPROP_PRICE, 0) - esperado[i].preco) > 1e-9) e = "preço " + s;
      else if((datetime)ObjectGetInteger(g, s, OBJPROP_TIME, 0) != esperado[i].origem)
         e = "origem " + s + " " + TimeToString((datetime)ObjectGetInteger(g, s, OBJPROP_TIME, 0)) + " x " + TimeToString(esperado[i].origem);
      else if((datetime)ObjectGetInteger(g, s, OBJPROP_TIME, 1) != atual) e = "ponta " + s;
      if(e != "" && erros++ < 6) d += e + "; ";
   }
   const int n = ContarLinhas(g);
   if(n != ArraySize(esperado)) d += StringFormat("gráfico %d x oráculo %d", n, ArraySize(esperado));
   return d;
}

void Comparar(const string id, const long g, const bool fechamento = false, const int lbMes = 12,
              const int lbSem = 12, const int lbDia = 20)
{
   string d = "";
   SNivel esperado[];
   // o preço anda entre as duas leituras: até 3 tentativas
   for(int t = 0; t < 3; t++)
   {
      if(!Oraculo(ChartSymbol(g), ChartPeriod(g), fechamento, lbMes, lbSem, lbDia, esperado))
      { BfSkip(id, "oráculo sem histórico suficiente neste ambiente"); return; }
      d = Diferencas(g, esperado);
      if(d == "") break;
      Sleep(2000);
   }
   BfCheck(id, d == "", StringFormat("%s %s: %d linhas esperadas. %s", ChartSymbol(g), EnumToString(ChartPeriod(g)), ArraySize(esperado), d));
   PrintFormat("%s: %d linhas conferidas", id, ArraySize(esperado));
}

// buffers x linhas do gráfico; sem handle, usa o da instância do próprio gráfico
void CompararBuffers(const string id, const long g, const int handle = INVALID_HANDLE)
{
   const int h = (handle != INVALID_HANDLE) ? handle : ChartIndicatorGet(g, 0, NOME);
   if(h == INVALID_HANDLE) { BfCheck(id, false, "sem handle"); return; }
   const string sim = ChartSymbol(g);
   const int digitos = (int)SymbolInfoInteger(sim, SYMBOL_DIGITS);
   bool ok = false;
   string det = "";
   for(int t = 0; t < 30 && !ok; t++)
   {
      double a[1], b[1];
      if(CopyBuffer(h, 0, 0, 1, a) == 1 && CopyBuffer(h, 1, 0, 1, b) == 1)
      {
         const double preco = NormalizeDouble(iClose(sim, ChartPeriod(g), 0), digitos);
         double acima = EMPTY_VALUE, abaixo = EMPTY_VALUE;
         for(int i = ObjectsTotal(g, -1, -1) - 1; i >= 0; i--)
         {
            const string s = ObjectName(g, i, -1, -1);
            if(StringFind(s, PRE) != 0 || (ENUM_OBJECT)ObjectGetInteger(g, s, OBJPROP_TYPE) != OBJ_TREND) continue;
            const double n = NormalizeDouble(ObjectGetDouble(g, s, OBJPROP_PRICE, 0), digitos);
            const bool maxima = StringSubstr(s, StringLen(PRE) + 1, 1) == "H";
            if(maxima && n > preco && n < acima) acima = n;
            if(!maxima && n < preco && (abaixo == EMPTY_VALUE || n > abaixo)) abaixo = n;
         }
         const bool okA = (a[0] == EMPTY_VALUE || acima == EMPTY_VALUE) ? a[0] == acima : MathAbs(a[0] - acima) < 1e-9;
         const bool okB = (b[0] == EMPTY_VALUE || abaixo == EMPTY_VALUE) ? b[0] == abaixo : MathAbs(b[0] - abaixo) < 1e-9;
         ok = okA && okB;
         det = StringFormat("preço %g; buffer %g/%g; linhas %g/%g", preco, a[0], b[0], acima, abaixo);
      }
      if(!ok) Sleep(200);
   }
   IndicatorRelease(h);
   BfCheck(id, ok, det);
}

// Uma instância criada por iCustom desenha no gráfico de quem chamou. Para o indicador ser nativo do
// gráfico (como quando o usuário o arrasta), vai por template: anexa num gráfico auxiliar, salva e aplica.
bool SalvarTemplate(const string arquivo, const ENUM_TIMEFRAMES tf, const int h)
{
   if(h == INVALID_HANDLE) return false;
   const long aux = ChartOpen("EURUSD", tf);
   if(aux == 0) return false;
   Sleep(500);
   bool ok = ChartIndicatorAdd(aux, 0, h);
   Sleep(1500);
   ok = ok && ChartIndicatorsTotal(aux, 0) > 0 && ChartSaveTemplate(aux, "\\Files\\" + arquivo);
   ChartIndicatorDelete(aux, 0, NOME);
   ChartClose(aux);
   IndicatorRelease(h);
   // a instância auxiliar desenhou no gráfico deste script: espera ela sair
   for(int i = 0; i < 100 && ContarObjetos(ChartID()) > 0; i++) Sleep(100);
   return ok;
}

bool Aplicar(const long g, const string arquivo)
{
   if(!ChartApplyTemplate(g, "\\Files\\" + arquivo)) return false;
   for(int i = 0; i < 100 && ChartIndicatorsTotal(g, 0) == 0; i++) Sleep(100);
   return ChartIndicatorsTotal(g, 0) == 1;
}

void Remover(const long g)
{
   ChartIndicatorDelete(g, 0, NOME);
   for(int i = 0; i < 100 && ContarObjetos(g) > 0; i++) Sleep(100);
}

void Capturar(const long g, const string nome)
{
   ChartSetInteger(g, CHART_IS_MAXIMIZED, true);
   ChartSetInteger(g, CHART_AUTOSCROLL, true);
   ChartSetInteger(g, CHART_SHIFT, true);
   ChartSetInteger(g, CHART_SCALE, 1);
   ChartNavigate(g, CHART_END, 0);
   ChartRedraw(g);
   Sleep(1500);
   FolderCreate(PASTA);
   const string arq = PASTA + "\\" + nome + ".png";
   FileDelete(arq);
   BfCheck("captura-" + nome, ChartScreenShot(g, arq, 1600, 800, ALIGN_RIGHT) && FileIsExist(arq), arq);
}

long Abrir(const string sim, const ENUM_TIMEFRAMES tf)
{
   const long g = ChartOpen(sim, tf);
   if(g == 0) return 0;
   Sleep(500);
   while(ChartIndicatorsTotal(g, 0) > 0) ChartIndicatorDelete(g, 0, ChartIndicatorName(g, 0, 0));
   ObjectsDeleteAll(g, PRE);
   return g;
}

void Trocar(const long g, const string sim, const ENUM_TIMEFRAMES tf)
{
   ChartSetSymbolPeriod(g, sim, tf);
   Sleep(1500);
   Esperar(g, 30, ChartIndicatorsTotal(g, 0) > 0);
}

void OnStart()
{
   if(!Conectar())
   {
      BfSkip("V-conexao", "terminal sem conexão com a corretora");
      BfCheck("V-script", true, "script executado");
      BfFinalizar();
      return;
   }
   const string SIM = "EURUSD";
   SymbolSelect(SIM, true);
   const long g = Abrir(SIM, PERIOD_H1);
   if(g == 0) { BfCheck("V-grafico", false, "ChartOpen falhou"); BfFinalizar(); return; }

   //--- H1, padrões
   BfCheck("V-anexar", SalvarTemplate("hlm_padrao.tpl", PERIOD_H1, iCustom(SIM, PERIOD_H1, IND))
                       && Aplicar(g, "hlm_padrao.tpl"), "indicador anexado");
   PrintFormat("H1: pronto em %d ms", Esperar(g, 40));
   // criado depois: aplicar template apaga os objetos do gráfico
   ObjectCreate(g, "USUARIO_linha", OBJ_HLINE, 0, 0, iClose(SIM, PERIOD_H1, 0));
   ObjectSetInteger(g, "USUARIO_linha", OBJPROP_COLOR, clrNONE);
   Comparar("V-H1", g);
   CompararBuffers("V-buffers-H1", g);
   // instância própria do script, via iCustom, contra as linhas do gráfico
   CompararBuffers("V-buffers-iCustom", g, iCustom(SIM, PERIOD_H1, IND));
   for(int i = 0; i < 100 && ContarObjetos(ChartID()) > 0; i++) Sleep(100);
   Capturar(g, "EURUSD_H1");

   //--- troca de timeframe: sem órfãos, tipos ocultos
   Trocar(g, SIM, PERIOD_M5);
   Comparar("V-M5", g);
   Capturar(g, "EURUSD_M5");
   Trocar(g, SIM, PERIOD_H4);
   Comparar("V-H4", g);
   Trocar(g, SIM, PERIOD_D1);
   Comparar("V-D1", g);
   BfCheck("V-D1-sem-dia", ContarLinhas(g, "D") == 0 && ContarLinhas(g) > 0, "níveis diários ocultos no D1");
   Capturar(g, "EURUSD_D1");
   Trocar(g, SIM, PERIOD_W1);
   Comparar("V-W1", g);
   BfCheck("V-W1-so-mes", ContarLinhas(g, "D") + ContarLinhas(g, "W") == 0, "no W1 só o mês");
   ChartSetSymbolPeriod(g, SIM, PERIOD_MN1);
   Sleep(1500);
   Esperar(g, 10, false);
   BfCheck("V-MN1", ContarObjetos(g) == 0, StringFormat("%d objetos", ContarObjetos(g)));

   //--- troca de símbolo
   const string outros[3] = { "GBPUSD", "XAUUSD", "GOLD" };
   bool ouro = false;
   for(int i = 0; i < 3; i++)
   {
      if(i == 2 && ouro) break;
      if(!SymbolSelect(outros[i], true)) { if(i != 1) BfSkip("V-" + outros[i], "símbolo não existe nesta corretora"); continue; }
      if(i > 0) ouro = true;
      Trocar(g, outros[i], PERIOD_H1);
      Comparar("V-" + outros[i], g);
      CompararBuffers("V-buffers-" + outros[i], g);
      if(i > 0) Capturar(g, outros[i] + "_H1");
   }
   if(!ouro) BfSkip("V-ouro", "sem XAUUSD/GOLD nesta corretora");
   BfSkip("V-B3", "WIN, WDO e ações da B3 não existem na corretora do terminal portable");

   //--- remover apaga tudo, e só o que é do indicador
   Trocar(g, SIM, PERIOD_H1);
   BfCheck("V-antes-remover", ContarObjetos(g) > 0, "há objetos");
   Remover(g);
   BfCheck("V-remover", ContarObjetos(g) == 0, StringFormat("%d objetos restantes", ContarObjetos(g)));
   BfCheck("V-usuario", ObjectFind(g, "USUARIO_linha") >= 0, "objeto do usuário preservado");

   //--- modo Fechamento ("" = título de cada input group no iCustom)
   BfCheck("V-anexar-fech", SalvarTemplate("hlm_fech.tpl", PERIOD_H1, iCustom(SIM, PERIOD_H1, IND, "", 1))
                            && Aplicar(g, "hlm_fech.tpl"), "modo fechamento");
   Esperar(g, 40);
   Comparar("V-fechamento-H1", g, true);
   CompararBuffers("V-buffers-fech", g);
   const ENUM_TIMEFRAMES tfsFech[4] = { PERIOD_M5, PERIOD_H4, PERIOD_D1, PERIOD_W1 };
   for(int i = 0; i < 4; i++)
   {
      Trocar(g, SIM, tfsFech[i]);
      Comparar("V-fechamento-" + StringSubstr(EnumToString(tfsFech[i]), 7), g, true);
   }
   Trocar(g, SIM, PERIOD_H1);
   Remover(g);

   //--- parâmetro inválido: o indicador não carrega e não desenha nada
   ObjectCreate(ChartID(), "USUARIO_script", OBJ_HLINE, 0, 0, 1.0);
   const int ruim = iCustom(SIM, PERIOD_H1, IND, "", 0, 12, 12, 0);
   Sleep(3000);
   const int calculadas = (ruim == INVALID_HANDLE) ? -1 : BarsCalculated(ruim);
   BfCheck("V-invalido", calculadas <= 0 && ContarObjetos(ChartID()) == 0 && ObjectFind(ChartID(), "USUARIO_script") >= 0,
           StringFormat("lookback 0: %d barras calculadas, %d objetos", calculadas, ContarObjetos(ChartID())));
   if(ruim != INVALID_HANDLE) IndicatorRelease(ruim);
   ObjectDelete(ChartID(), "USUARIO_script");

   //--- lookback máximo no M1
   Trocar(g, SIM, PERIOD_M1);
   BfCheck("V-anexar-max", SalvarTemplate("hlm_max.tpl", PERIOD_M1, iCustom(SIM, PERIOD_M1, IND, "", 0, 60, 104, 250)), "template");
   // do template aplicado até a primeira linha na tela (histórico já carregado pelo gráfico auxiliar)
   const ulong t0 = GetTickCount64();
   Aplicar(g, "hlm_max.tpl");
   while(ContarLinhas(g) == 0 && GetTickCount64() - t0 < 45000) Sleep(20);
   const int ms = (int)(GetTickCount64() - t0);
   Esperar(g, 10);
   PrintFormat("M1 lookback máximo: %d linhas em %d ms", ContarLinhas(g), ms);
   BfCheck("V-M1-maximo", ContarLinhas(g) > 0 && ms < 30000, StringFormat("%d linhas em %d ms", ContarLinhas(g), ms));
   Comparar("V-M1-linhas", g, false, 60, 104, 250);
   // tempo de resposta do gráfico com o indicador carregado
   ulong pior = 0;
   for(int i = 0; i < 20; i++)
   {
      const ulong a = GetMicrosecondCount();
      ChartGetInteger(g, CHART_FIRST_VISIBLE_BAR);
      ObjectsTotal(g);
      pior = MathMax(pior, GetMicrosecondCount() - a);
      Sleep(250);
   }
   BfCheck("V-M1-resposta", pior < 200000, StringFormat("pior consulta ao gráfico: %I64u us", pior));
   Capturar(g, "EURUSD_M1_max");

   ChartIndicatorDelete(g, 0, NOME);
   Sleep(1000);
   ChartClose(g);
   BfFinalizar();
}
