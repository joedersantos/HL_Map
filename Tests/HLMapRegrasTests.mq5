//+------------------------------------------------------------------+
//| HLMapRegrasTests.mq5 — funções puras (SPEC: F-1, E-1, E-3)      |
//+------------------------------------------------------------------+
#property strict
#property script_show_confirm false
#include "..\Include\Bifrost\Teste\BfTest.mqh"
#include "..\Include\HL_Map\HLM_Regras.mqh"

bool Max_(const double nivel, const double high, const ENUM_HLM_MODO_ROMPIMENTO modo, const double close)
{ return HlmRompeu(true, nivel, high, nivel - 1.0, close, modo, 0.01, 2); }

bool Min_(const double nivel, const double low, const ENUM_HLM_MODO_ROMPIMENTO modo, const double close)
{ return HlmRompeu(false, nivel, nivel + 1.0, low, close, modo, 0.01, 2); }

void ConfigValida(SHlmConfig &c)
{
   c.modo = ROMP_TICK;
   c.lookbackMeses = 12; c.lookbackSemanas = 12; c.lookbackDias = 20;
   for(int i = 0; i < HLM_TIPOS; i++) { c.exibir[i] = true; c.cor[i] = clrRed; c.estilo[i] = STYLE_SOLID; c.espessura[i] = 1; }
   c.prioridade = true; c.mostrarRotulo = true; c.rotuloComPreco = true; c.tamanhoFonte = 8; c.linhasAoFundo = true;
   c.tfGrafico = PERIOD_H1; c.tick = 0.01; c.digitos = 2; c.prefixo = "X_"; c.grafico = 0;
}

void TestarRompimento()
{
   //--- E-1, modo Tick
   BfCheck("F1-tick-max-toque",  !Max_(100.00, 100.00, ROMP_TICK, 100.00), "High 100,00 mantém");
   BfCheck("F1-tick-max-rompe",   Max_(100.00, 100.01, ROMP_TICK, 99.00), "High 100,01 rompe");
   BfCheck("F1-tick-min-toque",  !Min_(100.00, 100.00, ROMP_TICK, 100.00), "Low 100,00 mantém");
   BfCheck("F1-tick-min-rompe",   Min_(100.00, 99.99, ROMP_TICK, 101.00), "Low 99,99 rompe");
   //--- E-1, modo Fechamento
   BfCheck("F1-fech-max-pavio",  !Max_(100.00, 100.50, ROMP_FECHAMENTO, 99.90), "High 100,50 Close 99,90 mantém");
   BfCheck("F1-fech-max-toque",  !Max_(100.00, 100.50, ROMP_FECHAMENTO, 100.00), "Close 100,00 mantém");
   BfCheck("F1-fech-max-rompe",   Max_(100.00, 100.50, ROMP_FECHAMENTO, 100.01), "Close 100,01 rompe");
   BfCheck("F1-fech-min-pavio",  !Min_(100.00, 99.50, ROMP_FECHAMENTO, 100.10), "Low 99,50 Close 100,10 mantém");
   BfCheck("F1-fech-min-toque",  !Min_(100.00, 99.50, ROMP_FECHAMENTO, 100.00), "Close 100,00 mantém");
   BfCheck("F1-fech-min-rompe",   Min_(100.00, 99.50, ROMP_FECHAMENTO, 99.99), "Close 99,99 rompe");
   //--- WIN: tick 5, 0 dígitos
   BfCheck("F1-win-max-toque", !HlmRompeu(true, 128450, 128450, 128000, 128000, ROMP_TICK, 5.0, 0), "toque mantém");
   BfCheck("F1-win-max",        HlmRompeu(true, 128450, 128455, 128000, 128000, ROMP_TICK, 5.0, 0), "128455 rompe");
   BfCheck("F1-win-min-toque", !HlmRompeu(false, 127000, 127500, 127000, 127100, ROMP_TICK, 5.0, 0), "toque mantém");
   BfCheck("F1-win-min",        HlmRompeu(false, 127000, 127500, 126995, 127100, ROMP_TICK, 5.0, 0), "126995 rompe");
   // tick maior que o ponto: 1 ponto além não basta
   BfCheck("F1-win-tick-nao-ponto", !HlmRompeu(true, 128450, 128451, 128000, 128000, ROMP_TICK, 5.0, 0), "usa o tick, não o ponto");
   // erro de ponto flutuante: 1.10000 + 0.00001
   BfCheck("F1-float", HlmRompeu(true, 1.1, 1.10001, 1.0, 1.0, ROMP_TICK, 0.00001, 5)
                       && !HlmRompeu(true, 0.1 + 0.2, 0.3, 0.1, 0.3, ROMP_FECHAMENTO, 0.01, 2), "NormalizeDouble");
}

void TestarTipos()
{
   BfCheck("T-siglas", HlmSigla(HLM_MH) == "MH" && HlmSigla(HLM_ML) == "ML" && HlmSigla(HLM_WH) == "WH"
                       && HlmSigla(HLM_WL) == "WL" && HlmSigla(HLM_DH) == "DH" && HlmSigla(HLM_DL) == "DL", "siglas");
   BfCheck("T-lados", HlmEhMaxima(HLM_MH) && HlmEhMaxima(HLM_WH) && HlmEhMaxima(HLM_DH)
                      && !HlmEhMaxima(HLM_ML) && !HlmEhMaxima(HLM_WL) && !HlmEhMaxima(HLM_DL), "máximas e mínimas");
   BfCheck("F3-hierarquia", HlmHierarquia(HLM_MH) > HlmHierarquia(HLM_WH) && HlmHierarquia(HLM_WH) > HlmHierarquia(HLM_DH), "Mês>Semana>Dia");
   BfCheck("V-H1", HlmTipoVisivel(HLM_MH, PERIOD_H1) && HlmTipoVisivel(HLM_WH, PERIOD_H1) && HlmTipoVisivel(HLM_DH, PERIOD_H1), "H1 vê tudo");
   BfCheck("V-H12", HlmTipoVisivel(HLM_DH, PERIOD_H12), "H12 ainda vê o dia");
   BfCheck("V-D1", HlmTipoVisivel(HLM_ML, PERIOD_D1) && HlmTipoVisivel(HLM_WL, PERIOD_D1) && !HlmTipoVisivel(HLM_DL, PERIOD_D1), "D1 esconde o dia");
   BfCheck("V-W1", HlmTipoVisivel(HLM_MH, PERIOD_W1) && !HlmTipoVisivel(HLM_WH, PERIOD_W1) && !HlmTipoVisivel(HLM_DH, PERIOD_W1), "W1 só o mês");
   BfCheck("V-MN1", !HlmTipoVisivel(HLM_MH, PERIOD_MN1) && !HlmTipoVisivel(HLM_ML, PERIOD_MN1), "MN1 esconde tudo");
}

void TestarOrigem()
{
   datetime t[] = { D'2026.11.03 23:00', D'2026.11.04 10:00', D'2026.11.04 15:00', D'2026.11.05 10:00' };
   double h[] = { 108.50, 108.50, 108.50, 108.50 };
   const datetime ini = D'2026.11.04', fim = D'2026.11.05';
   BfCheck("F2-empate", HlmIndiceOrigem(t, h, 4, ini, fim, 108.50, 2) == 1, "primeira ocorrência dentro do período");
   double h2[] = { 109.00, 107.00, 108.00, 109.00 };
   BfCheck("F2-segundo", HlmIndiceOrigem(t, h2, 4, ini, fim, 108.00, 2) == 2, "candle igual ao extremo");
   BfCheck("F2-sem-igual", HlmIndiceOrigem(t, h2, 4, ini, fim, 120.00, 2) == 1, "primeiro candle do período");
   BfCheck("F2-sem-candle", HlmIndiceOrigem(t, h2, 4, D'2026.10.01', D'2026.10.02', 109.00, 2) == -1, "período sem candle");
   BfCheck("F2-busca", HlmPrimeiroDesde(t, 4, D'2026.11.01') == 0 && HlmPrimeiroDesde(t, 4, D'2026.11.04 10:00') == 1
                       && HlmPrimeiroDesde(t, 4, D'2026.11.09') == 4 && HlmPrimeiroDesde(t, 0, ini) == 0, "limites da busca");

   //--- E-3: barra W1 de 09.27 atravessa a virada para outubro
   datetime w[] = { D'2026.09.20', D'2026.09.27', D'2026.10.04' };
   datetime d[] = { D'2026.09.28', D'2026.10.01', D'2026.10.02', D'2026.10.05' };
   double dh[] = { 120.00, 115.00, 112.00, 111.00 };
   const datetime o = D'2026.10.01', n = D'2026.11.01';
   BfCheck("E3-origem", HlmOrigemPorDia(w, 3, 7 * 86400, d, dh, 4, o, n, 115.00, 2) == 1, "barra W1 09.27");
   double dh2[] = { 120.00, 110.00, 112.00, 115.00 };
   BfCheck("E3-origem-depois", HlmOrigemPorDia(w, 3, 7 * 86400, d, dh2, 4, o, n, 115.00, 2) == 2, "barra W1 10.04");
   // gráfico começa depois do dia do extremo: primeiro candle do período
   datetime w2[] = { D'2026.10.04' };
   BfCheck("E3-sem-historico", HlmOrigemPorDia(w2, 1, 7 * 86400, d, dh, 4, o, n, 115.00, 2) == 0, "primeiro disponível");
   datetime w3[] = { D'2026.11.08' };
   BfCheck("E3-sem-candle", HlmOrigemPorDia(w3, 1, 7 * 86400, d, dh, 4, o, n, 115.00, 2) == -1, "nenhum candle no período");
}

void TestarFechamentos()
{
   datetime t[] = { D'2026.09.20', D'2026.09.27', D'2026.10.04' };
   BfCheck("A-virada", HlmPrimeiroAposPeriodo(t, 3, D'2026.10.01', 7 * 86400) == 1, "barra que atravessa a virada entra");
   BfCheck("A-alinhado", HlmPrimeiroAposPeriodo(t, 3, D'2026.10.04', 7 * 86400) == 2, "barra anterior terminou na virada");
   BfCheck("A-nenhum", HlmPrimeiroAposPeriodo(t, 3, D'2026.11.01', 7 * 86400) == 3, "nada depois");
   BfCheck("A-antes", HlmPrimeiroAposPeriodo(t, 3, D'2026.09.01', 7 * 86400) == 0, "tudo depois");

   double f[] = { 100.0, 103.0, 98.0, 101.0, 999.0 };
   double maiores[], menores[];
   HlmExtremosDeFechamento(f, 4, maiores, menores);            // o 999 (em formação) fica de fora
   BfCheck("A-maiores", ArraySize(maiores) == 4 && maiores[0] == 103.0 && maiores[1] == 103.0 && maiores[2] == 101.0
                        && maiores[3] == 101.0, "maior Close daqui em diante");
   BfCheck("A-menores", menores[0] == 98.0 && menores[2] == 98.0 && menores[3] == 101.0, "menor Close daqui em diante");
   HlmExtremosDeFechamento(f, 0, maiores, menores);
   BfCheck("A-vazio", ArraySize(maiores) == 0 && ArraySize(menores) == 0, "sem candle fechado");
}

void TestarTextos()
{
   BfCheck("R-milhar", HlmTextoRotulo(HLM_WH, 128450, true, 0) == "WH 128.450", HlmTextoRotulo(HLM_WH, 128450, true, 0));
   BfCheck("R-milhar-curto", HlmFormatarPreco(950, 0) == "950" && HlmFormatarPreco(1000, 0) == "1.000"
                             && HlmFormatarPreco(1234567, 0) == "1.234.567", "separador de milhar");
   BfCheck("R-decimal", HlmTextoRotulo(HLM_DL, 1.08543, true, 5) == "DL 1.08543", HlmTextoRotulo(HLM_DL, 1.08543, true, 5));
   BfCheck("R-sem-preco", HlmTextoRotulo(HLM_MH, 128450, false, 0) == "MH", "só a sigla");
   const string nome = HlmNomeObjeto(HLM_PREFIXO, HLM_WH, D'2026.11.23');
   BfCheck("N-nome", nome == "HLMAP_WH_2026.11.23", nome);
}

void Recusa(const string id, SHlmConfig &c, const string trecho)
{
   const string m = HlmValidarConfig(c);
   BfCheck(id, StringFind(m, trecho) >= 0, "motivo: '" + m + "'");
}

void TestarValidacao()
{
   SHlmConfig c;
   ConfigValida(c);
   BfCheck("P-valida", HlmValidarConfig(c) == "", HlmValidarConfig(c));
   c.lookbackMeses = 60; c.lookbackSemanas = 104; c.lookbackDias = 250;
   BfCheck("P-maximos", HlmValidarConfig(c) == "", "limites superiores aceitos");
   c.lookbackMeses = 1; c.lookbackSemanas = 1; c.lookbackDias = 1;
   BfCheck("P-minimos", HlmValidarConfig(c) == "", "limites inferiores aceitos");

   ConfigValida(c); c.lookbackMeses = 0;     Recusa("P-meses-0", c, "InpLookbackMeses");
   ConfigValida(c); c.lookbackMeses = 61;    Recusa("P-meses-61", c, "InpLookbackMeses");
   ConfigValida(c); c.lookbackSemanas = 0;   Recusa("P-semanas-0", c, "InpLookbackSemanas");
   ConfigValida(c); c.lookbackSemanas = 105; Recusa("P-semanas-105", c, "InpLookbackSemanas");
   ConfigValida(c); c.lookbackDias = 0;      Recusa("P-dias-0", c, "InpLookbackDias");
   ConfigValida(c); c.lookbackDias = 251;    Recusa("P-dias-251", c, "InpLookbackDias");
   ConfigValida(c); c.espessura[HLM_WL] = 0; Recusa("P-espessura-0", c, "InpWL_Espessura");
   ConfigValida(c); c.espessura[HLM_DH] = 6; Recusa("P-espessura-6", c, "InpDH_Espessura");
   ConfigValida(c); c.estilo[HLM_MH] = (ENUM_LINE_STYLE)7; Recusa("P-estilo", c, "InpMH_Estilo");
   ConfigValida(c); c.modo = (ENUM_HLM_MODO_ROMPIMENTO)5;  Recusa("P-modo", c, "InpModoRompimento");
   ConfigValida(c); c.tamanhoFonte = 0;      Recusa("P-fonte", c, "InpTamanhoFonte");
   ConfigValida(c); c.tick = 0.0;            Recusa("P-tick", c, "tick");
}

void OnStart()
{
   TestarRompimento();
   TestarTipos();
   TestarOrigem();
   TestarFechamentos();
   TestarTextos();
   TestarValidacao();
   BfFinalizar();
}
