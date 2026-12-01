//+------------------------------------------------------------------+
//| HLM_Regras.mqh — tipos e funções puras do HL Map                 |
//| Sem input, sem gráfico, sem leitura de mercado: testável isolado.|
//+------------------------------------------------------------------+
#ifndef HLM_REGRAS_MQH
#define HLM_REGRAS_MQH

#property strict

#define HLM_PREFIXO          "HLMAP_"
#define HLM_SUFIXO_ROTULO    "_R"
#define HLM_TIPOS            6

#define HLM_LOOKBACK_MESES_MAX    60
#define HLM_LOOKBACK_SEMANAS_MAX  104
#define HLM_LOOKBACK_DIAS_MAX     250
#define HLM_ESPESSURA_MAX         5

enum ENUM_HLM_MODO_ROMPIMENTO
{
   ROMP_TICK       = 0,   // Tick: 1 tick além do nível
   ROMP_FECHAMENTO = 1    // Fechamento do candle do gráfico além do nível
};

// A ordem importa: par = máxima, ímpar = mínima; mês, semana, dia.
enum ENUM_HLM_TIPO
{
   HLM_MH = 0,
   HLM_ML = 1,
   HLM_WH = 2,
   HLM_WL = 3,
   HLM_DH = 4,
   HLM_DL = 5
};

struct SHlmConfig
{
   ENUM_HLM_MODO_ROMPIMENTO modo;
   int               lookbackMeses;
   int               lookbackSemanas;
   int               lookbackDias;
   bool              exibir[HLM_TIPOS];
   color             cor[HLM_TIPOS];
   ENUM_LINE_STYLE   estilo[HLM_TIPOS];
   int               espessura[HLM_TIPOS];
   bool              prioridade;
   bool              mostrarRotulo;
   bool              rotuloComPreco;
   int               tamanhoFonte;
   bool              linhasAoFundo;
   // ambiente
   ENUM_TIMEFRAMES   tfGrafico;
   double            tick;
   int               digitos;
   string            prefixo;
   long              grafico;
};

//--- identidade dos tipos
bool HlmEhMaxima(const ENUM_HLM_TIPO tipo) { return (((int)tipo) % 2) == 0; }

ENUM_TIMEFRAMES HlmPeriodo(const ENUM_HLM_TIPO tipo)
{
   if(tipo == HLM_MH || tipo == HLM_ML) return PERIOD_MN1;
   if(tipo == HLM_WH || tipo == HLM_WL) return PERIOD_W1;
   return PERIOD_D1;
}

// Mês > Semana > Dia
int HlmHierarquia(const ENUM_HLM_TIPO tipo)
{
   if(tipo == HLM_MH || tipo == HLM_ML) return 3;
   if(tipo == HLM_WH || tipo == HLM_WL) return 2;
   return 1;
}

string HlmSigla(const ENUM_HLM_TIPO tipo)
{
   switch(tipo)
   {
      case HLM_MH: return "MH";
      case HLM_ML: return "ML";
      case HLM_WH: return "WH";
      case HLM_WL: return "WL";
      case HLM_DH: return "DH";
      case HLM_DL: return "DL";
   }
   return "??";
}

// Tipo cujo período é menor ou igual ao timeframe do gráfico fica oculto.
bool HlmTipoVisivel(const ENUM_HLM_TIPO tipo, const ENUM_TIMEFRAMES tfGrafico)
{
   return PeriodSeconds(HlmPeriodo(tipo)) > PeriodSeconds(tfGrafico);
}

//--- F-1: rompimento
bool HlmRompeu(const bool maxima, const double nivel, const double high, const double low, const double close,
               const ENUM_HLM_MODO_ROMPIMENTO modo, const double tick, const int digitos)
{
   if(modo == ROMP_FECHAMENTO)
   {
      const double c = NormalizeDouble(close, digitos);
      const double n = NormalizeDouble(nivel, digitos);
      return maxima ? (c > n) : (c < n);
   }
   if(maxima) return NormalizeDouble(high, digitos) >= NormalizeDouble(nivel + tick, digitos);
   return NormalizeDouble(low, digitos) <= NormalizeDouble(nivel - tick, digitos);
}

bool HlmMesmoPreco(const double a, const double b, const int digitos)
{
   return NormalizeDouble(a, digitos) == NormalizeDouble(b, digitos);
}

//--- busca em séries cronológicas (índice 0 = mais antigo)
// primeiro índice com tempos[i] >= alvo; devolve 'total' se não houver
int HlmPrimeiroDesde(const datetime &tempos[], const int total, const datetime alvo)
{
   int ini = 0, fim = total;
   while(ini < fim)
   {
      const int meio = (ini + fim) / 2;
      if(tempos[meio] < alvo) ini = meio + 1;
      else fim = meio;
   }
   return ini;
}

// primeiro candle de [inicio, fim) com preço igual ao extremo; -1 se não houver
int HlmIndiceExtremo(const datetime &tempos[], const double &precos[], const int total,
                     const datetime inicio, const datetime fim, const double extremo, const int digitos)
{
   for(int i = HlmPrimeiroDesde(tempos, total, inicio); i < total && tempos[i] < fim; i++)
      if(HlmMesmoPreco(precos[i], extremo, digitos)) return i;
   return -1;
}

// Candle de origem: o primeiro igual ao extremo; sem ele, o primeiro candle disponível do período; -1 = período sem candle.
int HlmIndiceOrigem(const datetime &tempos[], const double &precos[], const int total,
                    const datetime inicio, const datetime fim, const double extremo, const int digitos)
{
   const int exato = HlmIndiceExtremo(tempos, precos, total, inicio, fim, extremo, digitos);
   if(exato >= 0) return exato;
   const int primeiro = HlmPrimeiroDesde(tempos, total, inicio);
   if(primeiro < total && tempos[primeiro] < fim) return primeiro;
   return -1;
}

// candle (de duração 'duracao' segundos) que contém o instante; -1 se nenhum
int HlmIndiceContendo(const datetime &tempos[], const int total, const datetime instante, const int duracao)
{
   const int i = HlmPrimeiroDesde(tempos, total, instante + 1) - 1;
   if(i < 0 || instante >= tempos[i] + duracao) return -1;
   return i;
}

// Gráfico cujas barras não respeitam a virada do período (W1 x mês): acha o dia do extremo no D1
// e devolve o candle do gráfico que contém esse dia.
int HlmOrigemPorDia(const datetime &grafico[], const int total, const int duracaoCandle,
                    const datetime &dias[], const double &precosDia[], const int totalDias,
                    const datetime inicio, const datetime fim, const double extremo, const int digitos)
{
   const int d = HlmIndiceExtremo(dias, precosDia, totalDias, inicio, fim, extremo, digitos);
   if(d >= 0)
   {
      const int c = HlmIndiceContendo(grafico, total, dias[d], duracaoCandle);
      if(c >= 0) return c;
   }
   const int noInicio = HlmIndiceContendo(grafico, total, inicio, duracaoCandle);
   if(noInicio >= 0) return noInicio;
   const int primeiro = HlmPrimeiroDesde(grafico, total, inicio);
   if(primeiro < total && grafico[primeiro] < fim) return primeiro;
   return -1;
}

// Primeiro candle do gráfico que fecha depois do fim do período (inclui o que atravessa a virada,
// como a barra W1 na virada do mês). Devolve 'total' se não houver.
int HlmPrimeiroAposPeriodo(const datetime &tempos[], const int total, const datetime fim, const int duracaoCandle)
{
   const int i = HlmPrimeiroDesde(tempos, total, fim);
   if(i > 0 && tempos[i - 1] + duracaoCandle > fim) return i - 1;
   return i;
}

// Para cada i, o maior e o menor Close dos candles [i, quantidade-1].
void HlmExtremosDeFechamento(const double &fechamentos[], const int quantidade, double &maiores[], double &menores[])
{
   ArrayResize(maiores, quantidade);
   ArrayResize(menores, quantidade);
   for(int i = quantidade - 1; i >= 0; i--)
   {
      const bool ultimo = (i == quantidade - 1);
      maiores[i] = ultimo ? fechamentos[i] : MathMax(fechamentos[i], maiores[i + 1]);
      menores[i] = ultimo ? fechamentos[i] : MathMin(fechamentos[i], menores[i + 1]);
   }
}

//--- textos
// Símbolo sem casas decimais usa separador de milhar (128.450); os demais, o formato do MT5.
string HlmFormatarPreco(const double preco, const int digitos)
{
   if(digitos > 0) return DoubleToString(preco, digitos);
   string s = DoubleToString(MathAbs(preco), 0);
   for(int i = StringLen(s) - 3; i > 0; i -= 3)
      s = StringSubstr(s, 0, i) + "." + StringSubstr(s, i);
   return (preco < 0 ? "-" : "") + s;
}

string HlmTextoRotulo(const ENUM_HLM_TIPO tipo, const double preco, const bool comPreco, const int digitos)
{
   if(!comPreco) return HlmSigla(tipo);
   return HlmSigla(tipo) + " " + HlmFormatarPreco(preco, digitos);
}

// prefixo + sigla + data de abertura do período (ex.: HLMAP_WH_2026.11.23)
string HlmNomeObjeto(const string prefixo, const ENUM_HLM_TIPO tipo, const datetime abertura)
{
   return prefixo + HlmSigla(tipo) + "_" + TimeToString(abertura, TIME_DATE);
}

//--- validação dos parâmetros: devolve "" se válidos, ou o motivo da recusa
string HlmValidarConfig(const SHlmConfig &c)
{
   if(c.modo != ROMP_TICK && c.modo != ROMP_FECHAMENTO)
      return "InpModoRompimento inválido";
   if(c.lookbackMeses < 1 || c.lookbackMeses > HLM_LOOKBACK_MESES_MAX)
      return StringFormat("InpLookbackMeses = %d fora da faixa 1-%d", c.lookbackMeses, HLM_LOOKBACK_MESES_MAX);
   if(c.lookbackSemanas < 1 || c.lookbackSemanas > HLM_LOOKBACK_SEMANAS_MAX)
      return StringFormat("InpLookbackSemanas = %d fora da faixa 1-%d", c.lookbackSemanas, HLM_LOOKBACK_SEMANAS_MAX);
   if(c.lookbackDias < 1 || c.lookbackDias > HLM_LOOKBACK_DIAS_MAX)
      return StringFormat("InpLookbackDias = %d fora da faixa 1-%d", c.lookbackDias, HLM_LOOKBACK_DIAS_MAX);
   for(int i = 0; i < HLM_TIPOS; i++)
   {
      const string sigla = HlmSigla((ENUM_HLM_TIPO)i);
      if(c.espessura[i] < 1 || c.espessura[i] > HLM_ESPESSURA_MAX)
         return StringFormat("Inp%s_Espessura = %d fora da faixa 1-%d", sigla, c.espessura[i], HLM_ESPESSURA_MAX);
      if((int)c.estilo[i] < (int)STYLE_SOLID || (int)c.estilo[i] > (int)STYLE_DASHDOTDOT)
         return StringFormat("Inp%s_Estilo inválido", sigla);
   }
   if(c.tamanhoFonte < 1)
      return StringFormat("InpTamanhoFonte = %d deve ser >= 1", c.tamanhoFonte);
   if(c.tick <= 0.0)
      return "tamanho do tick do símbolo (SYMBOL_TRADE_TICK_SIZE) indisponível";
   return "";
}

#endif // HLM_REGRAS_MQH
