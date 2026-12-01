//+------------------------------------------------------------------+
//| CGerenciadorNiveis.mqh — cria, testa, estende e apaga os níveis  |
//+------------------------------------------------------------------+
#ifndef HLM_GERENCIADOR_MQH
#define HLM_GERENCIADOR_MQH

#property strict

#include "HLM_Regras.mqh"
#include "CNivel.mqh"
#include "CHlmDados.mqh"

#define HLM_PERIODOS         3

enum ENUM_HLM_STATUS
{
   HLM_OK       = 0,
   HLM_PENDENTE = 1    // histórico ainda não carregado: tentar de novo
};

class CGerenciadorNiveis
{
private:
   SHlmConfig       m_cfg;
   CHlmDados       *m_dados;                         // não é dono
   CNivel          *m_niveis[];
   datetime         m_marca[HLM_PERIODOS];           // barra em formação de MN1/W1/D1 no último recálculo
   datetime         m_tempoAtual;                    // candle atual do gráfico (ponta direita das linhas)
   bool             m_alterado;
   bool             m_avisouHistorico;
   string           m_motivo;                        // por que o último recálculo ficou pendente

   ENUM_HLM_STATUS  Pendente(const string motivo) { m_motivo = motivo; return HLM_PENDENTE; }

   ENUM_TIMEFRAMES  TfPeriodo(const int p) const
   {
      if(p == 0) return PERIOD_MN1;
      if(p == 1) return PERIOD_W1;
      return PERIOD_D1;
   }

   int              Lookback(const int p) const
   {
      if(p == 0) return m_cfg.lookbackMeses;
      if(p == 1) return m_cfg.lookbackSemanas;
      return m_cfg.lookbackDias;
   }

   bool             TipoLigado(const ENUM_HLM_TIPO tipo) const
   {
      return m_cfg.exibir[(int)tipo] && HlmTipoVisivel(tipo, m_cfg.tfGrafico);
   }

   // máxima do período p = tipo 2p; mínima = 2p+1
   bool             PeriodoNecessario(const int p) const
   {
      return TipoLigado((ENUM_HLM_TIPO)(2 * p)) || TipoLigado((ENUM_HLM_TIPO)(2 * p + 1));
   }

   static void      Descartar(CNivel *&lista[])
   {
      for(int i = 0; i < ArraySize(lista); i++)
         if(CheckPointer(lista[i]) == POINTER_DYNAMIC) delete lista[i];
      ArrayResize(lista, 0);
   }

   // ROMP_TICK: varre o D1 do fim do período até agora (mesmos High/Low dos candles menores)
   bool             RompidoPorTick(const bool maxima, const double preco, const datetime fim,
                                   const MqlRates &d1[], const datetime &dias[], const int totalDias) const
   {
      for(int k = HlmPrimeiroDesde(dias, totalDias, fim); k < totalDias; k++)
         if(HlmRompeu(maxima, preco, d1[k].high, d1[k].low, d1[k].close, ROMP_TICK, m_cfg.tick, m_cfg.digitos))
            return true;
      return false;
   }

   void             AplicarSupressao()
   {
      const int n = ArraySize(m_niveis);
      for(int i = 0; i < n; i++)
      {
         bool coberto = false;
         if(m_cfg.prioridade && m_niveis[i].Ativo())
            for(int j = 0; j < n && !coberto; j++)
               coberto = m_niveis[j].Ativo()
                         && m_niveis[j].Maxima() == m_niveis[i].Maxima()
                         && HlmHierarquia(m_niveis[j].Tipo()) > HlmHierarquia(m_niveis[i].Tipo())
                         && m_niveis[j].Origem() == m_niveis[i].Origem()
                         && HlmMesmoPreco(m_niveis[j].Preco(), m_niveis[i].Preco(), m_cfg.digitos);
         m_niveis[i].Suprimir(coberto);
      }
   }

   void             ApagarObjetos(const CNivel *nivel)
   {
      const string nome = HlmNomeObjeto(m_cfg.prefixo, nivel.Tipo(), nivel.Abertura());
      if(ObjectFind(m_cfg.grafico, nome) >= 0)
      {
         ObjectDelete(m_cfg.grafico, nome);
         m_alterado = true;
      }
      if(ObjectFind(m_cfg.grafico, nome + HLM_SUFIXO_ROTULO) >= 0)
      {
         ObjectDelete(m_cfg.grafico, nome + HLM_SUFIXO_ROTULO);
         m_alterado = true;
      }
   }

   void             PropriedadesComuns(const string nome, const color cor)
   {
      ObjectSetInteger(m_cfg.grafico, nome, OBJPROP_COLOR, cor);
      ObjectSetInteger(m_cfg.grafico, nome, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(m_cfg.grafico, nome, OBJPROP_HIDDEN, true);
   }

   // cria o que faltar e leva a ponta direita até o candle atual
   void             Desenhar(const CNivel *nivel)
   {
      const int t = (int)nivel.Tipo();
      const long g = m_cfg.grafico;
      const string nome = HlmNomeObjeto(m_cfg.prefixo, nivel.Tipo(), nivel.Abertura());
      if(ObjectFind(g, nome) < 0)
      {
         if(!ObjectCreate(g, nome, OBJ_TREND, 0, nivel.Origem(), nivel.Preco(), m_tempoAtual, nivel.Preco()))
         {
            PrintFormat("HL Map: não foi possível criar %s (erro %d)", nome, GetLastError());
            return;
         }
         PropriedadesComuns(nome, m_cfg.cor[t]);
         ObjectSetInteger(g, nome, OBJPROP_STYLE, m_cfg.estilo[t]);
         ObjectSetInteger(g, nome, OBJPROP_WIDTH, m_cfg.espessura[t]);
         ObjectSetInteger(g, nome, OBJPROP_BACK, m_cfg.linhasAoFundo);
         ObjectSetInteger(g, nome, OBJPROP_RAY_LEFT, false);
         ObjectSetInteger(g, nome, OBJPROP_RAY_RIGHT, false);
      }
      else ObjectMove(g, nome, 1, m_tempoAtual, nivel.Preco());
      m_alterado = true;

      if(!m_cfg.mostrarRotulo) return;
      const string rotulo = nome + HLM_SUFIXO_ROTULO;
      if(ObjectFind(g, rotulo) < 0)
      {
         if(!ObjectCreate(g, rotulo, OBJ_TEXT, 0, m_tempoAtual, nivel.Preco())) return;
         PropriedadesComuns(rotulo, m_cfg.cor[t]);
         ObjectSetString(g, rotulo, OBJPROP_TEXT,
                         HlmTextoRotulo(nivel.Tipo(), nivel.Preco(), m_cfg.rotuloComPreco, m_cfg.digitos));
         ObjectSetString(g, rotulo, OBJPROP_FONT, "Arial");
         ObjectSetInteger(g, rotulo, OBJPROP_FONTSIZE, m_cfg.tamanhoFonte);
         ObjectSetInteger(g, rotulo, OBJPROP_ANCHOR, ANCHOR_RIGHT_LOWER);
      }
      else ObjectMove(g, rotulo, 0, m_tempoAtual, nivel.Preco());
   }

   void             Sincronizar()
   {
      for(int i = 0; i < ArraySize(m_niveis); i++)
      {
         if(m_niveis[i].Desenhavel()) Desenhar(m_niveis[i]);
         else ApagarObjetos(m_niveis[i]);
      }
   }

   // depois de um ou mais rompimentos: apaga na hora e revela o que estava suprimido
   void             AposRompimentos()
   {
      for(int i = 0; i < ArraySize(m_niveis); i++)
         if(!m_niveis[i].Ativo()) ApagarObjetos(m_niveis[i]);
      AplicarSupressao();
      Sincronizar();
   }

public:
                    CGerenciadorNiveis() : m_dados(NULL), m_tempoAtual(0), m_alterado(false), m_avisouHistorico(false)
   {
      ArrayInitialize(m_marca, 0);
      m_cfg.prefixo = "";
      m_cfg.grafico = 0;
   }
                   ~CGerenciadorNiveis() { Descartar(m_niveis); }

   bool             Iniciar(const SHlmConfig &cfg, CHlmDados *dados)
   {
      Descartar(m_niveis);
      m_cfg = cfg;
      m_dados = dados;
      m_tempoAtual = 0;
      m_alterado = false;
      m_avisouHistorico = false;
      ArrayInitialize(m_marca, 0);
      const string motivo = HlmValidarConfig(m_cfg);
      if(motivo != "") { PrintFormat("HL Map: %s.", motivo); return false; }
      return CheckPointer(m_dados) != POINTER_INVALID;
   }

   // apaga os níveis e todos os objetos com o prefixo
   void             Liberar()
   {
      Descartar(m_niveis);
      // sem prefixo (nunca iniciado) apagaria os objetos do usuário
      if(StringLen(m_cfg.prefixo) > 0) ObjectsDeleteAll(m_cfg.grafico, m_cfg.prefixo);
   }

   // Recalcula tudo (inicialização e abertura de período). 'tempos/maximas/minimas/fechamentos' = candles
   // do gráfico em ordem cronológica, o último em formação. 'usarDisponivel' = desistir de esperar e usar o histórico que houver.
   // Em HLM_PENDENTE os níveis anteriores permanecem.
   ENUM_HLM_STATUS  Recalcular(const datetime &tempos[], const double &maximas[], const double &minimas[],
                               const double &fechamentos[], const int total, const bool usarDisponivel)
   {
      if(total <= 0) return Pendente("gráfico sem candles");

      //--- 1. períodos
      MqlRates mn[], wk[], dd[];
      int qtd[HLM_PERIODOS];
      datetime marca[HLM_PERIODOS];
      datetime maisAntigo = 0, fimMaisAntigo = 0;
      bool historicoCurto = false;
      for(int p = 0; p < HLM_PERIODOS; p++)
      {
         qtd[p] = 0;
         marca[p] = 0;
         if(!PeriodoNecessario(p)) continue;
         const ENUM_TIMEFRAMES tf = TfPeriodo(p);
         const int pedido = Lookback(p) + 1;          // fechados + o em andamento
         int n = 0;
         if(p == 0)      n = m_dados.Ultimas(tf, pedido, mn);
         else if(p == 1) n = m_dados.Ultimas(tf, pedido, wk);
         else            n = m_dados.Ultimas(tf, pedido, dd);
         if(n <= 0)
         {
            if(!usarDisponivel) return Pendente("sem barras em " + EnumToString(tf));
            historicoCurto = true;
            continue;
         }
         if(n < pedido)
         {
            if(!usarDisponivel && !m_dados.Sincronizado(tf)) return Pendente(EnumToString(tf) + " ainda sincronizando");
            historicoCurto = true;
         }
         qtd[p] = n;
         datetime ini = 0, fim = 0;
         if(p == 0)      { marca[p] = mn[n - 1].time; if(n > 1) { ini = mn[0].time; fim = mn[1].time; } }
         else if(p == 1) { marca[p] = wk[n - 1].time; if(n > 1) { ini = wk[0].time; fim = wk[1].time; } }
         else            { marca[p] = dd[n - 1].time; if(n > 1) { ini = dd[0].time; fim = dd[1].time; } }
         if(ini > 0 && (maisAntigo == 0 || ini < maisAntigo)) { maisAntigo = ini; fimMaisAntigo = fim; }
      }

      //--- 2. D1 do início do período mais antigo até agora
      MqlRates d1[];
      datetime dias[];
      double diaMax[], diaMin[];
      int totalDias = 0;
      bool graficoCurto = false;    // o gráfico começa depois do primeiro pregão do período mais antigo
      if(maisAntigo > 0)
      {
         const datetime diaAtual = m_dados.AberturaAtual(PERIOD_D1);
         if(diaAtual <= 0) return Pendente("sem a barra D1 atual");
         totalDias = m_dados.Intervalo(PERIOD_D1, maisAntigo, diaAtual, d1);
         if(totalDias <= 0 || d1[totalDias - 1].time < diaAtual) return Pendente("histórico D1 incompleto");
         if(d1[0].time >= fimMaisAntigo)
         {
            if(!usarDisponivel) return Pendente("histórico D1 não alcança o período mais antigo");
            historicoCurto = true;
         }
         graficoCurto = (tempos[0] >= d1[0].time + 86400);
         ArrayResize(dias, totalDias);
         ArrayResize(diaMax, totalDias);
         ArrayResize(diaMin, totalDias);
         for(int i = 0; i < totalDias; i++)
         {
            dias[i] = d1[i].time;
            diaMax[i] = d1[i].high;
            diaMin[i] = d1[i].low;
         }
      }

      //--- 3. níveis sobreviventes
      CNivel *novos[];
      int semCandle = 0;
      // modo Fechamento: só os candles já fechados (todos menos o último)
      double maioresFech[], menoresFech[];
      if(m_cfg.modo == ROMP_FECHAMENTO) HlmExtremosDeFechamento(fechamentos, total - 1, maioresFech, menoresFech);
      for(int p = 0; p < HLM_PERIODOS; p++)
      {
         for(int i = 0; i < qtd[p] - 1; i++)          // o último é o período em andamento
         {
            MqlRates barra, seguinte;
            if(p == 0)      { barra = mn[i]; seguinte = mn[i + 1]; }
            else if(p == 1) { barra = wk[i]; seguinte = wk[i + 1]; }
            else            { barra = dd[i]; seguinte = dd[i + 1]; }
            for(int lado = 0; lado < 2; lado++)
            {
               const ENUM_HLM_TIPO tipo = (ENUM_HLM_TIPO)(2 * p + lado);
               if(!TipoLigado(tipo)) continue;
               const bool maxima = HlmEhMaxima(tipo);
               const double preco = maxima ? barra.high : barra.low;

               int origem;
               if(m_cfg.tfGrafico == PERIOD_W1 && p == 0)   // a barra semanal atravessa a virada do mês
                  origem = maxima
                           ? HlmOrigemPorDia(tempos, total, PeriodSeconds(PERIOD_W1), dias, diaMax, totalDias,
                                             barra.time, seguinte.time, preco, m_cfg.digitos)
                           : HlmOrigemPorDia(tempos, total, PeriodSeconds(PERIOD_W1), dias, diaMin, totalDias,
                                             barra.time, seguinte.time, preco, m_cfg.digitos);
               else
                  origem = maxima
                           ? HlmIndiceOrigem(tempos, maximas, total, barra.time, seguinte.time, preco, m_cfg.digitos)
                           : HlmIndiceOrigem(tempos, minimas, total, barra.time, seguinte.time, preco, m_cfg.digitos);
               if(origem < 0) { semCandle++; continue; }

               if(m_cfg.modo == ROMP_TICK)
               {
                  // sem D1 desde o próprio período não há como afirmar que o nível está intacto
                  if(dias[0] >= seguinte.time) { semCandle++; continue; }
                  if(RompidoPorTick(maxima, preco, seguinte.time, d1, dias, totalDias)) continue;
                  // o candle atual do gráfico pode estar à frente do D1
                  if(HlmRompeu(maxima, preco, maximas[total - 1], minimas[total - 1], 0.0,
                               ROMP_TICK, m_cfg.tick, m_cfg.digitos)) continue;
               }
               else
               {
                  const int f = HlmPrimeiroAposPeriodo(tempos, total, seguinte.time, PeriodSeconds(m_cfg.tfGrafico));
                  if(f < total - 1 && HlmRompeu(maxima, preco, 0.0, 0.0, maxima ? maioresFech[f] : menoresFech[f],
                                                ROMP_FECHAMENTO, m_cfg.tick, m_cfg.digitos)) continue;
               }

               const int k = ArraySize(novos);
               ArrayResize(novos, k + 1, 256);
               novos[k] = new CNivel(tipo, preco, tempos[origem], barra.time, seguinte.time);
            }
         }
      }
      //--- 4. troca a lista e redesenha
      Descartar(m_niveis);
      if(ObjectsDeleteAll(m_cfg.grafico, m_cfg.prefixo) > 0) m_alterado = true;
      const int total_novos = ArraySize(novos);
      ArrayResize(m_niveis, total_novos);
      for(int i = 0; i < total_novos; i++) m_niveis[i] = novos[i];
      ArrayCopy(m_marca, marca);
      m_tempoAtual = tempos[total - 1];
      AplicarSupressao();
      Sincronizar();

      if((historicoCurto || graficoCurto || semCandle > 0) && !m_avisouHistorico)
      {
         m_avisouHistorico = true;
         PrintFormat("HL Map: o histórico não cobre o lookback inteiro (gráfico desde %s; %d extremo(s) fora desse histórico, não avaliado(s) nem desenhado(s)). Usando o que há.",
                     TimeToString(tempos[0], TIME_DATE), semCandle);
      }
      return HLM_OK;
   }

   // abriu um novo dia, semana ou mês desde o último recálculo?
   bool             PeriodoMudou()
   {
      for(int p = 0; p < HLM_PERIODOS; p++)
      {
         if(!PeriodoNecessario(p)) continue;
         const datetime atual = m_dados.AberturaAtual(TfPeriodo(p));
         if(atual > 0 && atual != m_marca[p]) return true;
      }
      return false;
   }

   // ROMP_TICK: testa os ativos contra a máxima e a mínima dos candles novos/em formação
   int              TestarPrecos(const double maxima, const double minima)
   {
      if(m_cfg.modo != ROMP_TICK) return 0;
      int rompidos = 0;
      for(int i = 0; i < ArraySize(m_niveis); i++)
         if(m_niveis[i].Testar(maxima, minima, 0.0, ROMP_TICK, m_cfg.tick, m_cfg.digitos)) rompidos++;
      if(rompidos > 0) AposRompimentos();
      return rompidos;
   }

   // ROMP_FECHAMENTO: testa os candles do gráfico que fecharam, do índice 'primeiro' ao penúltimo
   int              TestarFechamentos(const datetime &tempos[], const double &fechamentos[],
                                      const int primeiro, const int total)
   {
      if(m_cfg.modo != ROMP_FECHAMENTO) return 0;
      const int duracao = PeriodSeconds(m_cfg.tfGrafico);
      int rompidos = 0;
      for(int b = MathMax(primeiro, 0); b < total - 1; b++)
         for(int i = 0; i < ArraySize(m_niveis); i++)
         {
            if(tempos[b] + duracao <= m_niveis[i].Fim()) continue;   // candle de dentro do período
            if(m_niveis[i].Testar(0.0, 0.0, fechamentos[b], ROMP_FECHAMENTO,
                                  m_cfg.tick, m_cfg.digitos)) rompidos++;
         }
      if(rompidos > 0) AposRompimentos();
      return rompidos;
   }

   // nova barra: leva as linhas até o candle atual
   void             Estender(const datetime tempoAtual)
   {
      if(tempoAtual == m_tempoAtual) return;
      m_tempoAtual = tempoAtual;
      Sincronizar();
   }

   // máxima ativa mais próxima acima do preço e mínima ativa mais próxima abaixo
   void             MaisProximos(const double preco, double &acima, double &abaixo) const
   {
      acima = EMPTY_VALUE;
      abaixo = EMPTY_VALUE;
      const double ref = NormalizeDouble(preco, m_cfg.digitos);
      for(int i = 0; i < ArraySize(m_niveis); i++)
      {
         if(!m_niveis[i].Ativo()) continue;
         const double n = NormalizeDouble(m_niveis[i].Preco(), m_cfg.digitos);
         if(m_niveis[i].Maxima())
         {
            if(n > ref && (acima == EMPTY_VALUE || n < acima)) acima = n;
         }
         else if(n < ref && (abaixo == EMPTY_VALUE || n > abaixo)) abaixo = n;
      }
   }

   // houve mudança visual desde a última consulta? (um ChartRedraw por chamada)
   bool             ConsumirAlteracao()
   {
      const bool v = m_alterado;
      m_alterado = false;
      return v;
   }

   string           MotivoPendente() const { return m_motivo; }
   int              Total() const { return ArraySize(m_niveis); }
   const CNivel    *Nivel(const int i) const { return m_niveis[i]; }
};

#endif // HLM_GERENCIADOR_MQH
