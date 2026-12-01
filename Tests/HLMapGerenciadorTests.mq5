//+------------------------------------------------------------------+
//| HLMapGerenciadorTests.mq5 — ciclo de vida com barras montadas à  |
//| mão (SPEC: F-2, F-3, E-2). Objetos reais no gráfico do script.   |
//+------------------------------------------------------------------+
#property strict
#property script_show_confirm false
#include "..\Include\Bifrost\Teste\BfTest.mqh"
#include "..\Include\HL_Map\CGerenciadorNiveis.mqh"
#include "Falsos\CHlmDadosFalso.mqh"

#define PRE "HLMTST_"

datetime g_t[];
double   g_h[], g_l[], g_c[];

void Config(SHlmConfig &c)
{
   c.modo = ROMP_TICK;
   c.lookbackMeses = 12; c.lookbackSemanas = 12; c.lookbackDias = 20;
   const color cores[HLM_TIPOS] = { clrRed, clrLime, clrOrange, clrDodgerBlue, clrSilver, clrSilver };
   const int esp[HLM_TIPOS] = { 3, 3, 2, 2, 1, 1 };
   for(int i = 0; i < HLM_TIPOS; i++) { c.exibir[i] = true; c.cor[i] = cores[i]; c.estilo[i] = STYLE_SOLID; c.espessura[i] = esp[i]; }
   c.estilo[HLM_DH] = STYLE_DOT;
   c.prioridade = true; c.mostrarRotulo = true; c.rotuloComPreco = true; c.tamanhoFonte = 8; c.linhasAoFundo = true;
   c.tfGrafico = PERIOD_H1; c.tick = 0.01; c.digitos = 2; c.prefixo = PRE; c.grafico = 0;
}

// candle do gráfico; sem 'c', o Close é a mínima (irrelevante no modo Tick)
void Candle(const datetime t, const double h, const double l, const double c = 0.0)
{
   const int n = ArraySize(g_t);
   ArrayResize(g_t, n + 1); ArrayResize(g_h, n + 1); ArrayResize(g_l, n + 1); ArrayResize(g_c, n + 1);
   g_t[n] = t; g_h[n] = h; g_l[n] = l; g_c[n] = (c > 0.0) ? c : l;
}

void LimparCandles()
{
   ArrayResize(g_t, 0); ArrayResize(g_h, 0); ArrayResize(g_l, 0); ArrayResize(g_c, 0);
}

void Dia(CHlmDadosFalso &d, const datetime dia, const double h, const double l, const double c,
         const double h10, const double l10, const double h15, const double l15)
{
   d.Barra(PERIOD_D1, dia, h, l, c);
   Candle(dia + 10 * 3600, h10, l10);
   Candle(dia + 15 * 3600, h15, l15);
}

// tabela E-2 da SPEC. comSetembro: mês anterior com candle no gráfico mas sem nenhum D1
void CenarioE2(CHlmDadosFalso &d, const bool comSetembro = false)
{
   d.Limpar();
   LimparCandles();
   if(comSetembro)
   {
      Candle(D'2026.09.15 10:00', 120.00, 90.00);
      d.Barra(PERIOD_MN1, D'2026.09.01', 120.00, 90.00, 100.00);
   }
   Dia(d, D'2026.10.28', 110.00, 100.00, 105.00, 110.00, 104.00, 106.00, 100.00);
   Dia(d, D'2026.10.29', 108.00, 101.00, 102.00, 108.00, 103.00, 104.00, 101.00);
   Dia(d, D'2026.10.30', 107.00,  99.00, 103.00, 107.00, 101.00, 105.00,  99.00);
   Dia(d, D'2026.11.02', 106.00, 100.50, 104.00, 103.00, 100.50, 106.00, 102.00);
   Dia(d, D'2026.11.03', 109.00, 101.00, 108.00, 105.00, 101.00, 109.00, 104.00);
   Dia(d, D'2026.11.04', 108.50, 102.00, 103.00, 108.50, 104.00, 108.50, 102.00);
   Dia(d, D'2026.11.09', 107.00, 101.50, 106.00, 104.00, 101.50, 107.00, 103.00);
   Dia(d, D'2026.11.10', 106.50, 102.50, 105.00, 106.50, 104.00, 105.50, 102.50);
   Dia(d, D'2026.11.11', 106.00, 103.00, 104.50, 106.00, 103.00, 105.00, 104.00);
   d.Barra(PERIOD_W1, D'2026.10.25', 110.00,  99.00, 103.00);
   d.Barra(PERIOD_W1, D'2026.11.01', 109.00, 100.50, 103.00);
   d.Barra(PERIOD_W1, D'2026.11.08', 107.00, 101.50, 104.50);
   d.Barra(PERIOD_MN1, D'2026.10.01', 110.00,  99.00, 103.00);
   d.Barra(PERIOD_MN1, D'2026.11.01', 109.00, 100.50, 104.50);
}

ENUM_HLM_STATUS Recalcular(CGerenciadorNiveis &g, const bool disponivel = false)
{ return g.Recalcular(g_t, g_h, g_l, g_c, ArraySize(g_t), disponivel); }

datetime Agora() { return g_t[ArraySize(g_t) - 1]; }

int Contar(const ENUM_OBJECT tipo)
{
   int n = 0;
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
   {
      const string nome = ObjectName(0, i, -1, -1);
      if(StringFind(nome, PRE) == 0 && (ENUM_OBJECT)ObjectGetInteger(0, nome, OBJPROP_TYPE) == tipo) n++;
   }
   return n;
}
int Linhas()  { return Contar(OBJ_TREND); }
int Rotulos() { return Contar(OBJ_TEXT); }

int LinhasDe(const string sigla)
{
   int n = 0;
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
   {
      const string nome = ObjectName(0, i, -1, -1);
      if(StringFind(nome, PRE + sigla + "_") == 0 && (ENUM_OBJECT)ObjectGetInteger(0, nome, OBJPROP_TYPE) == OBJ_TREND) n++;
   }
   return n;
}

bool Existe(const string sufixo) { return ObjectFind(0, PRE + sufixo) >= 0; }

// linha com preço e origem esperados, ponta direita no candle atual
void Linha(const string id, const string sufixo, const double preco, const datetime origem)
{
   const string nome = PRE + sufixo;
   const bool existe = ObjectFind(0, nome) >= 0;
   const double p0 = existe ? ObjectGetDouble(0, nome, OBJPROP_PRICE, 0) : 0;
   const double p1 = existe ? ObjectGetDouble(0, nome, OBJPROP_PRICE, 1) : 0;
   const datetime t0 = existe ? (datetime)ObjectGetInteger(0, nome, OBJPROP_TIME, 0) : (datetime)0;
   const datetime t1 = existe ? (datetime)ObjectGetInteger(0, nome, OBJPROP_TIME, 1) : (datetime)0;
   BfCheck(id, existe && MathAbs(p0 - preco) < 1e-9 && MathAbs(p1 - preco) < 1e-9 && t0 == origem && t1 == Agora(),
           StringFormat("%s existe=%d p=%.2f/%.2f t0=%s t1=%s", sufixo, existe, p0, p1, TimeToString(t0), TimeToString(t1)));
}

void Buffers(const string id, CGerenciadorNiveis &g, const double preco, const double acima, const double abaixo)
{
   double a, b;
   g.MaisProximos(preco, a, b);
   BfCheck(id, a == acima && b == abaixo, StringFormat("acima=%g abaixo=%g", a, b));
}

void TestarMapa(CHlmDadosFalso &d)
{
   SHlmConfig c; Config(c);
   CGerenciadorNiveis g;
   CenarioE2(d);
   BfCheck("E2-iniciar", g.Iniciar(c, GetPointer(d)), "iniciar");
   BfCheck("E2-calculo", Recalcular(g) == HLM_OK, "recalcular");
   BfCheck("E2-10-linhas", Linhas() == 10 && Rotulos() == 10, StringFormat("linhas=%d rotulos=%d", Linhas(), Rotulos()));
   Linha("E2-MH", "MH_2026.10.01", 110.00, D'2026.10.28 10:00');
   Linha("E2-ML", "ML_2026.10.01",  99.00, D'2026.10.30 15:00');
   Linha("E2-WH", "WH_2026.11.01", 109.00, D'2026.11.03 15:00');
   Linha("E2-WL", "WL_2026.11.01", 100.50, D'2026.11.02 10:00');
   Linha("E2-DH-0411-empate", "DH_2026.11.04", 108.50, D'2026.11.04 10:00');
   Linha("E2-DH-0911", "DH_2026.11.09", 107.00, D'2026.11.09 15:00');
   Linha("E2-DH-1011", "DH_2026.11.10", 106.50, D'2026.11.10 10:00');
   Linha("E2-DL-0311", "DL_2026.11.03", 101.00, D'2026.11.03 10:00');
   Linha("E2-DL-0911", "DL_2026.11.09", 101.50, D'2026.11.09 10:00');
   Linha("E2-DL-1011", "DL_2026.11.10", 102.50, D'2026.11.10 15:00');
   BfCheck("F2-em-andamento", !Existe("DH_2026.11.11") && !Existe("WH_2026.11.08") && !Existe("MH_2026.11.01"), "período atual não gera linha");

   //--- propriedades dos objetos
   const string wh = PRE + "WH_2026.11.01";
   BfCheck("O-linha", ObjectGetInteger(0, wh, OBJPROP_RAY_RIGHT) == 0 && ObjectGetInteger(0, wh, OBJPROP_BACK) == 1
                      && (color)ObjectGetInteger(0, wh, OBJPROP_COLOR) == clrOrange && ObjectGetInteger(0, wh, OBJPROP_WIDTH) == 2,
           "sem raio, ao fundo, cor e espessura");
   BfCheck("O-estilo", ObjectGetInteger(0, PRE + "DH_2026.11.10", OBJPROP_STYLE) == STYLE_DOT, "estilo aplicado");
   const string r = wh + HLM_SUFIXO_ROTULO;
   BfCheck("O-rotulo", ObjectGetString(0, r, OBJPROP_TEXT) == "WH 109.00" && (datetime)ObjectGetInteger(0, r, OBJPROP_TIME, 0) == Agora()
                       && ObjectGetInteger(0, r, OBJPROP_FONTSIZE) == 8 && ObjectGetInteger(0, r, OBJPROP_ANCHOR) == ANCHOR_RIGHT_LOWER,
           ObjectGetString(0, r, OBJPROP_TEXT));
   Buffers("E2-buffers", g, 104.50, 106.50, 102.50);
   Buffers("B-estrito", g, 106.50, 107.00, 102.50);
   Buffers("B-nenhum-acima", g, 120.00, EMPTY_VALUE, 102.50);
   Buffers("B-nenhum-abaixo", g, 90.00, 106.50, EMPTY_VALUE);
   BfCheck("R-sem-recalculo", !g.PeriodoMudou(), "nada mudou");

   //--- barra nova: estende; linha apagada por outra instância volta
   Candle(D'2026.11.11 16:00', 105.00, 104.00);
   ObjectDelete(0, PRE + "ML_2026.10.01");
   g.ConsumirAlteracao();
   g.Estender(Agora());
   BfCheck("F2-alterado", g.ConsumirAlteracao() && !g.ConsumirAlteracao(), "um redesenho por mudança");
   Linha("F2-estende", "DH_2026.11.09", 107.00, D'2026.11.09 15:00');
   Linha("F2-recria", "ML_2026.10.01", 99.00, D'2026.10.30 15:00');
   BfCheck("F2-estende-rotulo", (datetime)ObjectGetInteger(0, r, OBJPROP_TIME, 0) == Agora(), "rótulo na ponta");
   g.Estender(Agora());
   BfCheck("F2-mesma-barra", !g.ConsumirAlteracao(), "mesma barra não redesenha");

   //--- tick: toque mantém, 1 tick além apaga na hora; nada novo aparece
   BfCheck("E2-toque", g.TestarPrecos(106.50, 103.00) == 0 && Existe("DH_2026.11.10"), "toque exato");
   BfCheck("E2-rompe", g.TestarPrecos(106.51, 103.00) == 1 && !Existe("DH_2026.11.10") && !Existe("DH_2026.11.10_R"), "apaga linha e rótulo");
   BfCheck("E2-nada-novo", Linhas() == 9, StringFormat("linhas=%d", Linhas()));
   Buffers("E2-buffer-seguinte", g, 106.51, 107.00, 102.50);
   BfCheck("F2-nao-volta", g.TestarPrecos(104.00, 103.00) == 0 && !Existe("DH_2026.11.10"), "rompido não volta");

   //--- virada de dia: 11.11 fecha em 106,60 / 103,00
   d.Barra(PERIOD_D1, D'2026.11.11', 106.60, 103.00, 105.00);
   d.Barra(PERIOD_D1, D'2026.11.12', 105.20, 104.80, 105.00);
   Candle(D'2026.11.12 10:00', 105.20, 104.80);
   g_h[16] = 106.60;   // candle 11.11 10:00 fez a nova máxima do dia
   BfCheck("V-mudou", g.PeriodoMudou(), "novo dia detectado");
   BfCheck("V-recalculo", Recalcular(g) == HLM_OK && !g.PeriodoMudou(), "recalcula");
   Linha("V-DH", "DH_2026.11.11", 106.60, D'2026.11.11 10:00');
   Linha("V-DL", "DL_2026.11.11", 103.00, D'2026.11.11 10:00');
   BfCheck("V-rompido-segue-fora", !Existe("DH_2026.11.10") && Linhas() == 11, StringFormat("linhas=%d", Linhas()));
   g.Liberar();
   BfCheck("L-limpo", Linhas() == 0 && Rotulos() == 0 && g.Total() == 0, "sem órfãos");
}

void TestarOpcoes(CHlmDadosFalso &d)
{
   SHlmConfig c;
   CGerenciadorNiveis g;
   CenarioE2(d);

   Config(c); c.prioridade = false;
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   BfCheck("F3-desligada", Linhas() == 16 && LinhasDe("MH") + LinhasDe("ML") == 2 && LinhasDe("WH") + LinhasDe("WL") == 4
                           && LinhasDe("DH") == 5 && LinhasDe("DL") == 5, StringFormat("linhas=%d", Linhas()));
   BfCheck("F3-tres-na-maxima", Existe("MH_2026.10.01") && Existe("WH_2026.10.25") && Existe("DH_2026.10.28"), "mês, semana e dia");
   g.Liberar();

   Config(c); c.exibir[HLM_MH] = false; c.exibir[HLM_ML] = false;
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   BfCheck("F3-sem-mes", Linhas() == 10 && !Existe("MH_2026.10.01") && !Existe("DH_2026.10.28") && !Existe("DL_2026.10.30"),
           StringFormat("linhas=%d", Linhas()));
   Linha("F3-semana-aparece-max", "WH_2026.10.25", 110.00, D'2026.10.28 10:00');
   Linha("F3-semana-aparece-min", "WL_2026.10.25",  99.00, D'2026.10.30 15:00');
   g.Liberar();

   Config(c); c.lookbackDias = 3; c.prioridade = false;
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   BfCheck("F2-lookback-3", LinhasDe("DH") == 3 && LinhasDe("DL") == 2, StringFormat("DH=%d DL=%d", LinhasDe("DH"), LinhasDe("DL")));
   g.Liberar();

   Config(c); c.lookbackDias = 5; c.prioridade = false;
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   BfCheck("F2-lookback-5", LinhasDe("DH") <= 5 && LinhasDe("DL") <= 5, "no máximo 5 de cada");
   g.Liberar();

   Config(c); c.lookbackSemanas = 1; c.prioridade = false;
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   BfCheck("F2-lookback-semana", LinhasDe("WH") == 1 && Existe("WH_2026.11.01"), "só a última semana fechada");
   g.Liberar();

   // preço igual com origem diferente não é sobreposição: semana 11.01 e dia 11.03, ambos 100,00
   CHlmDadosFalso d2;
   d2.Barra(PERIOD_W1, D'2026.11.01', 100.00, 90.00, 95.00);
   d2.Barra(PERIOD_W1, D'2026.11.08',  99.00, 91.00, 95.00);
   d2.Barra(PERIOD_D1, D'2026.11.02', 100.00, 90.00, 95.00);
   d2.Barra(PERIOD_D1, D'2026.11.03', 100.00, 92.00, 95.00);
   d2.Barra(PERIOD_D1, D'2026.11.09',  99.00, 91.00, 95.00);
   LimparCandles();
   Candle(D'2026.11.02 10:00', 100.00, 90.00);
   Candle(D'2026.11.03 10:00', 100.00, 92.00);
   Candle(D'2026.11.09 10:00',  99.00, 91.00);
   Config(c); c.exibir[HLM_MH] = false; c.exibir[HLM_ML] = false;
   g.Iniciar(c, GetPointer(d2)); Recalcular(g);
   BfCheck("F3-origens-diferentes", Existe("WH_2026.11.01") && !Existe("DH_2026.11.02") && Existe("DH_2026.11.03"),
           "suprime só o mesmo candle");
   g.Liberar();

   // timeframe do gráfico esconde os tipos
   CenarioE2(d);
   Config(c); c.tfGrafico = PERIOD_D1;
   LimparCandles();
   MqlRates dias[];
   const int n = d.Ultimas(PERIOD_D1, 20, dias);
   for(int i = 0; i < n; i++) Candle(dias[i].time, dias[i].high, dias[i].low);
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   BfCheck("V-grafico-D1", LinhasDe("DH") + LinhasDe("DL") == 0 && Linhas() == 4, StringFormat("linhas=%d", Linhas()));
   Linha("V-grafico-D1-origem", "WH_2026.11.01", 109.00, D'2026.11.03');
   g.Liberar();

   // sem rótulo; linhas à frente
   CenarioE2(d);
   Config(c); c.mostrarRotulo = false; c.linhasAoFundo = false;
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   BfCheck("O-sem-rotulo", Linhas() == 10 && Rotulos() == 0 && ObjectGetInteger(0, PRE + "MH_2026.10.01", OBJPROP_BACK) == 0, "sem rótulos");
   g.Liberar();

   Config(c); c.lookbackDias = 0;
   BfCheck("P-recusa", !g.Iniciar(c, GetPointer(d)), "Iniciar recusa parâmetro inválido");
}

void TestarHistorico(CHlmDadosFalso &d)
{
   SHlmConfig c; Config(c);
   CGerenciadorNiveis g;
   CenarioE2(d);

   // sem dados: pendente; chegam os dados: calcula
   CHlmDadosFalso vazio;
   g.Iniciar(c, GetPointer(vazio));
   BfCheck("H-pendente", Recalcular(g) == HLM_PENDENTE && g.Total() == 0 && Linhas() == 0, "sem histórico não trava");

   // histórico curto ainda sincronizando: espera; depois de desistir, usa o que há
   d.sincronizado = false;
   g.Iniciar(c, GetPointer(d));
   BfCheck("H-sincronizando", Recalcular(g) == HLM_PENDENTE, "aguarda");
   BfCheck("H-disponivel", Recalcular(g, true) == HLM_OK && Linhas() == 10, "usa o que houver");
   d.sincronizado = true;

   // recálculo pendente mantém os níveis anteriores
   d.sincronizado = false;
   BfCheck("H-mantem", Recalcular(g) == HLM_PENDENTE && Linhas() == 10 && g.Total() > 0, "linhas permanecem");
   d.sincronizado = true;
   g.Liberar();

   // gráfico começa em 10.30: extremos anteriores sem candle não são desenhados
   ArrayRemove(g_t, 0, 4); ArrayRemove(g_h, 0, 4); ArrayRemove(g_l, 0, 4); ArrayRemove(g_c, 0, 4);
   g.Iniciar(c, GetPointer(d));
   BfCheck("H-grafico-curto", Recalcular(g) == HLM_OK && !Existe("DH_2026.10.28"), "sem candle, sem linha");
   Linha("H-primeiro-disponivel", "MH_2026.10.01", 110.00, D'2026.10.30 10:00');
   g.Liberar();

   // D1 não alcança setembro: não há como afirmar que o nível está intacto
   CenarioE2(d, true);
   g.Iniciar(c, GetPointer(d));
   BfCheck("H-sem-D1-espera", Recalcular(g) == HLM_PENDENTE, "aguarda o D1");
   BfCheck("H-sem-D1", Recalcular(g, true) == HLM_OK && !Existe("MH_2026.09.01") && !Existe("ML_2026.09.01")
                       && Existe("MH_2026.10.01"), "não desenha o que não pôde verificar");
   g.Liberar();

   // gerenciador nunca iniciado não apaga objetos do usuário
   ObjectCreate(0, "USUARIO_linha", OBJ_HLINE, 0, 0, 100.0);
   CGerenciadorNiveis novo;
   novo.Liberar();
   BfCheck("L-usuario", ObjectFind(0, "USUARIO_linha") >= 0, "objeto do usuário preservado");
   ObjectDelete(0, "USUARIO_linha");
}

// Um dia fechado (11.09: 100,00 / 90,00) e o dia 11.10 em andamento. O gráfico começa com o candle de 11.09.
void CenarioFechamento(CHlmDadosFalso &d)
{
   d.Limpar();
   d.Barra(PERIOD_D1, D'2026.11.09', 100.00, 90.00, 95.00);
   d.Barra(PERIOD_D1, D'2026.11.10', 101.00, 89.00, 95.00);
   LimparCandles();
   Candle(D'2026.11.09 10:00', 100.00, 90.00, 95.00);
}

void ConfigFechamento(SHlmConfig &c)
{
   Config(c);
   c.modo = ROMP_FECHAMENTO;
   c.exibir[HLM_MH] = false; c.exibir[HLM_ML] = false; c.exibir[HLM_WH] = false; c.exibir[HLM_WL] = false;
}

// candles fechados desde o índice 'primeiro' (o último do gráfico está em formação)
int Fechou(CGerenciadorNiveis &g, const int primeiro)
{ return g.TestarFechamentos(g_t, g_c, primeiro, ArraySize(g_t)); }

void TestarFechamento(CHlmDadosFalso &d)
{
   SHlmConfig c; ConfigFechamento(c);
   CGerenciadorNiveis g;

   //--- tempo real: pavio acima e close abaixo mantém; o candle seguinte que fechar em 100,01 apaga quando fecha
   CenarioFechamento(d);
   Candle(D'2026.11.10 10:00', 100.50, 92.00, 100.01);          // em formação
   g.Iniciar(c, GetPointer(d));
   BfCheck("C-em-formacao", Recalcular(g) == HLM_OK && Existe("DH_2026.11.09"), "candle aberto não conta no histórico");
   BfCheck("C-tick-ignorado", g.TestarPrecos(101.00, 80.00) == 0 && Existe("DH_2026.11.09"), "preço intrabar não rompe");
   g_c[1] = 99.90;
   Candle(D'2026.11.10 11:00', 99.95, 99.80, 99.95);
   BfCheck("C-pavio", Fechou(g, 1) == 0 && Existe("DH_2026.11.09"), "High 100,50 Close 99,90 mantém");
   g_c[2] = 100.01; g_h[2] = 100.20;
   BfCheck("C-aberto", Fechou(g, 2) == 0 && Existe("DH_2026.11.09"), "só vale quando fecha");
   Candle(D'2026.11.10 12:00', 100.10, 99.90, 99.90);
   BfCheck("C-fechou", Fechou(g, 2) == 1 && !Existe("DH_2026.11.09") && Existe("DL_2026.11.09"), "apaga quando fecha");
   //--- o recálculo e um reinício usam os mesmos candles: a linha não volta
   BfCheck("C-nao-volta", Recalcular(g) == HLM_OK && !Existe("DH_2026.11.09") && Existe("DL_2026.11.09"), "recálculo");
   g.Liberar();
   CGerenciadorNiveis outro;
   outro.Iniciar(c, GetPointer(d));
   BfCheck("C-reinicio", Recalcular(outro) == HLM_OK && !Existe("DH_2026.11.09") && Existe("DL_2026.11.09"), "reinício");
   outro.Liberar();

   //--- toque exato no close mantém, no histórico e em tempo real
   CenarioFechamento(d);
   Candle(D'2026.11.10 10:00', 100.50, 89.00, 100.00);
   Candle(D'2026.11.10 11:00', 100.00, 89.50, 90.00);
   Candle(D'2026.11.10 12:00', 95.00, 94.00, 95.00);
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   BfCheck("C-toque", Existe("DH_2026.11.09") && Existe("DL_2026.11.09"), "close 100,00 e 90,00 mantêm");
   BfCheck("C-toque-tempo-real", Fechou(g, 0) == 0, "toque não rompe");
   g.Liberar();

   //--- candle de dentro do período não rompe o próprio nível
   CenarioFechamento(d);
   Candle(D'2026.11.10 10:00', 95.00, 94.00, 95.00);
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   g_c[0] = 200.00;
   BfCheck("C-dentro-do-periodo", Fechou(g, 0) == 0 && Recalcular(g) == HLM_OK && Existe("DH_2026.11.09"), "só candles posteriores");
   g.Liberar();

   //--- mínima rompida no histórico
   CenarioFechamento(d);
   Candle(D'2026.11.10 10:00', 95.00, 89.00, 89.99);
   Candle(D'2026.11.10 11:00', 95.00, 94.00, 95.00);
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   BfCheck("C-minima", !Existe("DL_2026.11.09") && Existe("DH_2026.11.09"), "close 89,99 rompe");
   g.Liberar();

   //--- E-4: cada timeframe decide pelos próprios candles
   CenarioFechamento(d);
   Candle(D'2026.11.10 10:00', 100.50, 99.00, 100.01);
   Candle(D'2026.11.10 11:00', 100.10, 99.00, 99.50);
   Candle(D'2026.11.10 12:00', 99.60, 99.40, 99.50);
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   BfCheck("E4-H1", !Existe("DH_2026.11.09"), "no H1 houve close 100,01");
   g.Liberar();
   CenarioFechamento(d);
   Candle(D'2026.11.10 08:00', 100.50, 99.00, 99.50);
   Candle(D'2026.11.10 12:00', 99.60, 99.40, 99.50);
   c.tfGrafico = PERIOD_H4;
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   BfCheck("E4-H4", Existe("DH_2026.11.09"), "no H4 o candle fechou em 99,50");
   g.Liberar();
}

// Gráfico W1: setembro (110,00 / 90,00) acaba no meio da barra semanal de 09.27
void CenarioViradaW1(CHlmDadosFalso &d, const double closeVirada)
{
   d.Limpar();
   d.Barra(PERIOD_MN1, D'2026.09.01', 110.00,  90.00, 100.00);
   d.Barra(PERIOD_MN1, D'2026.10.01', 111.00,  98.00, 104.00);
   d.Barra(PERIOD_D1, D'2026.09.15', 110.00, 100.00, 105.00);
   d.Barra(PERIOD_D1, D'2026.09.16', 105.00,  90.00, 100.00);
   d.Barra(PERIOD_D1, D'2026.10.01', 111.00, 100.00, 105.00);
   d.Barra(PERIOD_D1, D'2026.10.05', 104.00, 100.00, 104.00);
   LimparCandles();
   Candle(D'2026.09.13', 110.00, 90.00, 100.00);
   Candle(D'2026.09.20', 108.00, 95.00, 100.00);
   Candle(D'2026.09.27', 111.00, 98.00, closeVirada);
}

void TestarViradaW1(CHlmDadosFalso &d)
{
   SHlmConfig c; Config(c);
   c.modo = ROMP_FECHAMENTO;
   c.tfGrafico = PERIOD_W1;
   CGerenciadorNiveis g;

   CenarioViradaW1(d, 110.01);                                  // 09.27 ainda em formação
   g.Iniciar(c, GetPointer(d));
   BfCheck("C-W1-formando", Recalcular(g) == HLM_OK && Existe("MH_2026.09.01"), "barra aberta não conta");
   Candle(D'2026.10.04', 104.00, 100.00, 104.00);
   BfCheck("C-W1-virada", Fechou(g, 2) == 1 && !Existe("MH_2026.09.01"), "a barra da virada conta ao fechar");
   BfCheck("C-W1-historico", Recalcular(g) == HLM_OK && !Existe("MH_2026.09.01") && Existe("ML_2026.09.01"), "e no recálculo");
   g.Liberar();

   CenarioViradaW1(d, 110.00);
   Candle(D'2026.10.04', 104.00, 100.00, 104.00);
   g.Iniciar(c, GetPointer(d)); Recalcular(g);
   BfCheck("C-W1-toque", Existe("MH_2026.09.01"), "close 110,00 mantém");
   g.Liberar();
}

void OnStart()
{
   ObjectsDeleteAll(0, PRE);
   CHlmDadosFalso dados;
   TestarMapa(dados);
   TestarOpcoes(dados);
   TestarHistorico(dados);
   TestarFechamento(dados);
   TestarViradaW1(dados);
   ObjectsDeleteAll(0, PRE);
   BfFinalizar();
}
