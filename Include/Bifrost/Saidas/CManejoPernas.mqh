//+------------------------------------------------------------------+
//| CManejoPernas — manejo padrão por perna (BF-DEC-081, BF-DEC-082) |
//|                                                                  |
//| Toda regra de entrada, stop e take por perna é DESTE módulo: o   |
//| robô só informa os parâmetros. Até duas pernas (entradas); cada  |
//| uma FIXA (stop e take fixos, em % do preço de execução da perna) |
//| ou MÓVEL (sem take; guard-rail até N barras, depois o stop vem   |
//| da referência do robô). Toda ordem sai com SL nativo (guard-     |
//| rail). Com duas pernas, o stop e o take da perna fixa são        |
//| monitorados a cada tick e a perna é fechada a mercado (sem       |
//| ordens pendentes). Só PROPÕE (OO-05).                            |
//|                                                                  |
//| O orquestrador liga este objeto aos três papéis (entrada, stop   |
//| inicial e manejo) por COrquestrador.DefinirManejoPadrao.         |
//| Spec: library/specs/CManejoPernas.md                             |
//+------------------------------------------------------------------+
#ifndef BF_CMANEJOPERNAS_MQH
#define BF_CMANEJOPERNAS_MQH

#include "..\Contratos\CManejo.mqh"
#include "..\Contratos\CGestaoEntrada.mqh"
#include "..\Contratos\CStopInicial.mqh"
#include "..\Contratos\CReferenciaStopMovel.mqh"
#include "..\Nucleo\CLogger.mqh"
#include "..\Nucleo\CConta.mqh"
#include "..\Nucleo\CRisco.mqh"

enum ENUM_BF_ESTADO_PERNA2 { PERNA2_NENHUMA = 0, PERNA2_AGUARDANDO = 1, PERNA2_CONCLUIDA = 2, PERNA2_CANCELADA = 3 };

class CEntradaPernas;
class CStopPernas;

class CManejoPernas : public CManejo
{
private:
   SBfPerna              m_p[2];
   int                   m_n;               // pernas configuradas (0 = nada)
   double                m_recuo_pct;
   int                   m_max_barras;
   int                   m_barras_movel;
   CReferenciaStopMovel *m_ref;             // DONO
   string                m_simbolo;
   ENUM_TIMEFRAMES       m_tf;
   CLogger              *m_log;
   CConta               *m_conta;           // NÃO é dono

   // pernas observadas na posição (netting: uma posição, pernas = contabilidade)
   double                m_vol[2];
   double                m_preco[2];
   datetime              m_tempo[2];
   bool                  m_aberta[2];
   double                m_volume_visto;
   double                m_media_vista;
   ENUM_BF_DIRECAO       m_dir_vista;       // lado e hora de abertura da posição observada: mudança = posição substituída (reversão)
   datetime              m_abertura_vista;
   int                   m_saindo;          // perna cuja saída parcial foi proposta (-1 = nenhuma)
   int                   m_barra_avaliada;  // índice de barra do último stop móvel avaliado

   // espera da perna 2
   ENUM_BF_ESTADO_PERNA2 m_e2;
   ENUM_BF_DIRECAO       m_dir2;
   double                m_preco_recuo;
   double                m_vol2;
   datetime              m_desde;

   datetime          Agora() { return (m_conta != NULL) ? m_conta.HoraServidor() : TimeCurrent(); }
   void              Debug(const string msg) { if(m_log != NULL) m_log.Debug(Nome(), msg); }
   void              Info(const string msg)  { if(m_log != NULL) m_log.Info(Nome(), msg); }

   void              ZerarPernas()
   {
      for(int i = 0; i < 2; i++) { m_vol[i] = 0.0; m_preco[i] = 0.0; m_tempo[i] = 0; m_aberta[i] = false; }
      m_volume_visto = 0.0; m_media_vista = 0.0; m_saindo = -1; m_barra_avaliada = -1;
      m_dir_vista = BF_NENHUMA; m_abertura_vista = 0;
   }

   void              CancelarPerna2(const string motivo)
   {
      m_e2 = PERNA2_CANCELADA;
      Info("2a perna cancelada: " + motivo);
   }

   bool              HaMovelAberta(const int exceto)
   {
      for(int i = 0; i < m_n; i++)
         if(i != exceto && m_aberta[i] && m_vol[i] > 1e-8 && m_p[i].modo == BF_PERNA_MOVEL) return true;
      return false;
   }

   // Contabilidade das pernas a partir do que a posição mostra (volume e preço médio).
   void              Sincronizar(const SBfPosicao &pos)
   {
      const double eps = 1e-8;
      double soma = m_vol[0] + m_vol[1];
      // Posição substituída (reversão: fecha e reabre no mesmo tick, o manejo nunca a vê vazia): recomeça a contabilidade (R-PERNA-14)
      if(soma > eps && (pos.direcao != m_dir_vista || (pos.tempo_abertura > 0 && m_abertura_vista > 0 && pos.tempo_abertura != m_abertura_vista)))
      {
         ZerarPernas();
         soma = 0.0;
      }
      if(soma <= eps)
      {
         m_vol[0] = pos.volume; m_preco[0] = pos.preco_abertura; m_aberta[0] = true;
         m_tempo[0] = (pos.tempo_abertura > 0) ? pos.tempo_abertura : Agora();
         m_vol[1] = 0.0; m_aberta[1] = false; m_saindo = -1;
      }
      else if(pos.volume > soma + eps)
      {
         const double dv = pos.volume - soma;
         if(m_n == 2 && !m_aberta[1])
         {
            double p2 = (dv > 0.0) ? (pos.preco_abertura * pos.volume - m_media_vista * soma) / dv : pos.preco_abertura;
            if(p2 <= 0.0) p2 = pos.preco_abertura;
            m_vol[1] = dv; m_preco[1] = p2; m_tempo[1] = Agora(); m_aberta[1] = true;
         }
         else m_vol[0] += dv;
      }
      else if(pos.volume < soma - eps)
      {
         const double red = soma - pos.volume;
         int i = m_saindo;
         if(i < 0) i = (m_aberta[1] && m_vol[1] > eps) ? 1 : 0;
         m_vol[i] -= red;
         if(m_vol[i] <= eps) { m_vol[i] = 0.0; m_aberta[i] = false; }
         m_saindo = -1;
      }
      m_volume_visto = pos.volume; m_media_vista = pos.preco_abertura;
      m_dir_vista = pos.direcao; m_abertura_vista = pos.tempo_abertura;
   }

   double            PrecoDeSaida(const SBfPosicao &pos, const SBfInfoSimbolo &info)
   {
      if(pos.preco_atual > 0.0) return pos.preco_atual;
      return (pos.direcao == BF_COMPRA) ? info.bid : info.ask;
   }

   // Duas pernas configuradas: stop e take da perna fixa monitorados por tick; saída parcial do volume da perna.
   void              MonitorarFixas(const SBfPosicao &pos, const SBfInfoSimbolo &info, SBfAcaoManejo &acoes[])
   {
      const bool compra = (pos.direcao == BF_COMPRA);
      const double preco = PrecoDeSaida(pos, info);
      for(int i = 0; i < m_n; i++)
      {
         if(!m_aberta[i] || m_vol[i] <= 1e-8 || m_p[i].modo != BF_PERNA_FIXA) continue;
         const double nivel_stop = PrecoNivel(compra, m_preco[i], m_p[i].stop_pct, false);
         const double nivel_take = PrecoNivel(compra, m_preco[i], m_p[i].take_pct, true);
         const bool no_stop = compra ? (preco <= nivel_stop) : (preco >= nivel_stop);
         const bool no_take = !no_stop && (compra ? (preco >= nivel_take) : (preco <= nivel_take));
         if(!no_stop && !no_take) continue;
         const int n = ArraySize(acoes);
         ArrayResize(acoes, n + 1);
         acoes[n].tipo = BF_ACAO_SAIDA_PARCIAL; acoes[n].novo_stop = 0.0; acoes[n].volume = m_vol[i]; acoes[n].origem = "";
         acoes[n].motivo = StringFormat("perna %d fixa: %s atingido (%.5f)", i + 1, no_stop ? "stop" : "take", no_stop ? nivel_stop : nivel_take);
         m_saindo = i;
         return;                                    // uma perna por tick: a confirmação pelo volume atribui a redução à perna certa
      }
   }

   void              AvaliarStopMovel(const SBfPosicao &pos, const SBfInfoSimbolo &info, SBfAcaoManejo &acoes[])
   {
      if(m_ref == NULL || m_conta == NULL) return;
      bool tem = false; datetime t_ult = 0;
      for(int i = 0; i < m_n; i++)
         if(m_aberta[i] && m_vol[i] > 1e-8 && m_p[i].modo == BF_PERNA_MOVEL) { tem = true; if(m_tempo[i] > t_ult) t_ult = m_tempo[i]; }
      if(!tem) return;
      const int ps = PeriodSeconds(m_tf);
      const datetime agora = Agora();
      if(!BarrasSuficientes(BarrasEntre(t_ult, agora, ps), m_barras_movel)) return;
      if(m_barras_movel > 0)                       // com N > 0, uma avaliação por barra nova; com N = 0, a cada tick
      {
         const int idx = (ps > 0) ? (int)(agora / ps) : 0;
         if(idx == m_barra_avaliada) return;
         m_barra_avaliada = idx;
      }
      double nivel = 0.0;
      if(!m_ref.Nivel(pos.direcao, nivel)) return;                 // sem dado: mantém o stop
      const long minimo = (long)MathMax(info.stops_level, info.freeze_level);
      double novo = 0.0;
      if(!PropostaMovel(pos.direcao, nivel, pos.stop, PrecoDeSaida(pos, info), info.point, info.digits, minimo, novo))
      {
         Debug(StringFormat("stop movel %.5f nao proposto (SL vigente %.5f)", nivel, pos.stop));
         return;
      }
      const int n = ArraySize(acoes);
      ArrayResize(acoes, n + 1);
      acoes[n].tipo = BF_ACAO_MOVER_STOP; acoes[n].novo_stop = novo; acoes[n].volume = 0.0; acoes[n].origem = "";
      acoes[n].motivo = StringFormat("stop movel (%s): %.5f (SL vigente %.5f)", m_ref.Nome(), novo, pos.stop);
   }

   // Percentual do stop efetivo da perna: o guard-rail, ou o stop fixo quando mais curto.
   double            PctStopEfetivo(const int perna)
   {
      double pct = m_p[perna].guard_rail_pct;
      if(m_p[perna].modo == BF_PERNA_FIXA && m_p[perna].stop_pct > 0.0 && m_p[perna].stop_pct < pct) pct = m_p[perna].stop_pct;
      return pct;
   }

public:
                     CManejoPernas(const int barras_stop_movel, CReferenciaStopMovel *referencia = NULL)
                        : m_n(0), m_recuo_pct(0.0), m_max_barras(0), m_barras_movel(barras_stop_movel), m_ref(referencia),
                          m_simbolo(""), m_tf(PERIOD_CURRENT), m_log(NULL), m_conta(NULL),
                          m_e2(PERNA2_NENHUMA), m_dir2(BF_NENHUMA), m_preco_recuo(0.0), m_vol2(0.0), m_desde(0)
   {
      for(int i = 0; i < 2; i++) { m_p[i].modo = BF_PERNA_MOVEL; m_p[i].volume_pct = 0.0; m_p[i].guard_rail_pct = 0.0; m_p[i].stop_pct = 0.0; m_p[i].take_pct = 0.0; }
      ZerarPernas();
   }
                    ~CManejoPernas() { if(m_ref != NULL) { delete m_ref; m_ref = NULL; } }

   //--- configuração (antes de Iniciar) --------------------------------
   void              Perna1(const ENUM_BF_MODO_PERNA modo, const double volume_pct, const double guard_rail_pct, const double stop_pct = 0.0, const double take_pct = 0.0)
   {
      m_p[0].modo = modo; m_p[0].volume_pct = volume_pct; m_p[0].guard_rail_pct = guard_rail_pct; m_p[0].stop_pct = stop_pct; m_p[0].take_pct = take_pct;
      if(m_n < 1) m_n = 1;
   }
   void              Perna2(const ENUM_BF_MODO_PERNA modo, const double volume_pct, const double guard_rail_pct, const double stop_pct, const double take_pct,
                            const double recuo_pct, const int max_barras)
   {
      m_p[1].modo = modo; m_p[1].volume_pct = volume_pct; m_p[1].guard_rail_pct = guard_rail_pct; m_p[1].stop_pct = stop_pct; m_p[1].take_pct = take_pct;
      m_recuo_pct = recuo_pct; m_max_barras = max_barras;
      m_n = 2;
   }

   int               Pernas() const { return m_n; }
   ENUM_BF_ESTADO_PERNA2 EstadoPerna2() const { return m_e2; }
   bool              PernaAberta(const int i) const { return i >= 0 && i < 2 && m_aberta[i]; }
   double            VolumePerna(const int i) const { return (i >= 0 && i < 2) ? m_vol[i] : 0.0; }
   double            PrecoPerna(const int i) const { return (i >= 0 && i < 2) ? m_preco[i] : 0.0; }

   // Entrada e stop inicial do mesmo manejo, para o orquestrador (que passa a ser dono dos dois adaptadores).
   CGestaoEntrada   *CriarEntrada();
   CStopInicial     *CriarStop();

   //--- regras puras (oráculos testáveis) -----------------------------
   // Preço a `pct`% do preço de execução: contra a posição (stop) ou a favor (take).
   // @req R-PERNA-05 R-PERNA-06
   static double     PrecoNivel(const bool compra, const double preco, const double pct, const bool a_favor)
   {
      const bool acima = (compra == a_favor);      // compra a favor / venda contra: acima
      return acima ? preco * (1.0 + pct / 100.0) : preco * (1.0 - pct / 100.0);
   }

   // Volumes das pernas: 1ª = % do total para baixo ao passo; a 2ª leva o resíduo. false = 1ª abaixo do mínimo.
   // @req R-PERNA-04
   static bool       Volumes(const double total, const double pct1, const double passo, const double minimo, double &v1, double &v2)
   {
      v1 = 0.0; v2 = 0.0;
      if(passo <= 0.0 || total <= 0.0) return false;
      v1 = MathFloor((total * pct1 / 100.0) / passo + 1e-9) * passo;
      v2 = MathFloor((total - v1) / passo + 1e-9) * passo;
      return v1 >= minimo && v1 > 0.0;
   }

   // @req R-PERNA-03
   static double     PrecoRecuo(const bool compra, const double preco1, const double recuo_pct)
   {
      return compra ? preco1 * (1.0 - recuo_pct / 100.0) : preco1 * (1.0 + recuo_pct / 100.0);
   }
   // @req R-PERNA-03
   static bool       RecuoAtingido(const bool compra, const double bid, const double ask, const double preco_recuo)
   {
      return compra ? (bid <= preco_recuo) : (ask >= preco_recuo);
   }
   // @req R-PERNA-03
   static bool       Expirou(const int barras_desde, const int max_barras) { return max_barras > 0 && barras_desde >= max_barras; }

   // Barras (do timeframe) entre dois instantes, pelo relógio do servidor.
   // @req R-PERNA-07
   static int        BarrasEntre(const datetime t0, const datetime t1, const int segundos_barra)
   {
      if(segundos_barra <= 0 || t0 <= 0 || t1 < t0) return 0;
      return (int)(t1 / segundos_barra) - (int)(t0 / segundos_barra);
   }
   // N = 0: vale já; N > 0: depois de N barras desde a entrada.
   // @req R-PERNA-07
   static bool       BarrasSuficientes(const int desde, const int n) { return n <= 0 || desde >= n; }

   // Candidato de stop móvel: do lado certo do preço de saída, a no mínimo `nivel_min` pontos dele e mais protetor que o stop vigente.
   // @req R-PERNA-08
   static bool       PropostaMovel(const ENUM_BF_DIRECAO direcao, const double nivel, const double stop, const double ref,
                                   const double point, const int digits, const long nivel_min, double &novo)
   {
      novo = 0.0;
      if(direcao != BF_COMPRA && direcao != BF_VENDA) return false;
      if(nivel <= 0.0 || ref <= 0.0 || point <= 0.0) return false;
      const bool compra = (direcao == BF_COMPRA);
      if(compra ? (nivel >= ref) : (nivel <= ref)) return false;
      if(MathAbs(ref - nivel) / point < (double)nivel_min) return false;
      if(stop > 0.0 && (compra ? (nivel <= stop) : (nivel >= stop))) return false;
      novo = NormalizeDouble(nivel, digits);
      return true;
   }

   // Valida os parâmetros (R-PERNA-02). `erro` = o 1º problema.
   // @req R-PERNA-02
   bool              Validar(string &erro)
   {
      erro = "";
      if(m_n < 1 || m_n > 2) { erro = "o manejo precisa de 1 ou 2 pernas"; return false; }
      double soma = 0.0; bool tem_movel = false;
      for(int i = 0; i < m_n; i++)
      {
         if(m_p[i].volume_pct <= 0.0) { erro = StringFormat("perna %d: volume_pct deve ser > 0", i + 1); return false; }
         soma += m_p[i].volume_pct;
         if(m_p[i].guard_rail_pct <= 0.0 || m_p[i].guard_rail_pct >= 100.0) { erro = StringFormat("perna %d: guard-rail deve estar em (0, 100)", i + 1); return false; }
         if(m_p[i].modo == BF_PERNA_FIXA)
         {
            if(m_p[i].stop_pct <= 0.0 || m_p[i].take_pct <= 0.0) { erro = StringFormat("perna %d fixa: stop_pct e take_pct devem ser > 0", i + 1); return false; }
         }
         else tem_movel = true;
      }
      if(MathAbs(soma - 100.0) > 0.01) { erro = StringFormat("a soma dos volumes das pernas (%.4f) deve ser 100 (tolerancia 0,01)", soma); return false; }
      if(m_n == 2 && (m_recuo_pct <= 0.0 || m_max_barras < 0)) { erro = "perna 2: recuo_pct deve ser > 0 e max_barras >= 0"; return false; }
      if(m_barras_movel < 0) { erro = "barras_stop_movel deve ser >= 0"; return false; }
      if(tem_movel && m_ref == NULL) { erro = "perna movel sem referencia de stop movel"; return false; }
      return true;
   }

   //--- risco e stop ------------------------------------------------------
   // Distância de risco da posição inteira: média dos stops efetivos das pernas ponderada pelo volume.
   // @req R-PERNA-12
   double            DistanciaRiscoPct()
   {
      double d = 0.0;
      for(int i = 0; i < m_n; i++) d += m_p[i].volume_pct / 100.0 * PctStopEfetivo(i);
      return d;
   }

   // SL nativo da ordem de uma perna, a partir do preço de execução dela: o guard-rail (perna fixa: o stop quando mais curto).
   // @req R-PERNA-05
   double            StopDaPerna(const int perna, const ENUM_BF_DIRECAO direcao, const double preco_exec)
   {
      if(perna < 0 || perna >= m_n || preco_exec <= 0.0) return 0.0;
      double s = PrecoNivel(direcao == BF_COMPRA, preco_exec, PctStopEfetivo(perna), false);
      SBfInfoSimbolo info;
      if(m_conta != NULL && m_conta.InfoSimbolo(m_simbolo, info)) s = CRisco::NormalizarPreco(s, info.tick_size, info.digits);
      return s;
   }

   // SL nativo da ordem da perna 2 (netting: um só SL na posição). Com perna móvel aberta o SL é o da móvel;
   // só com pernas fixas, o mais protetor. 0 = sem opinião (usar o vigente).
   // @req R-PERNA-09
   double            StopParaParcela(const SBfPosicao &pos, const double preco_exec)
   {
      if(m_n < 2) return 0.0;
      const double novo = StopDaPerna(1, pos.direcao, preco_exec);
      if(novo <= 0.0) return 0.0;
      const bool compra = (pos.direcao == BF_COMPRA);
      const bool mais_protetor_que_vigente = (pos.stop <= 0.0) || (compra ? (novo > pos.stop) : (novo < pos.stop));
      if(m_p[1].modo == BF_PERNA_MOVEL)
      {
         if(HaMovelAberta(1)) return mais_protetor_que_vigente ? novo : pos.stop;   // móvel + móvel: o mais protetor
         return novo;                                                                // fixa + móvel: o SL é o da móvel
      }
      if(HaMovelAberta(1)) return pos.stop;                                         // o SL continua o da móvel
      return mais_protetor_que_vigente ? novo : pos.stop;                           // só fixas: o mais protetor
   }

   //--- entrada (o adaptador CEntradaPernas delega aqui) ------------------
   // @req R-PERNA-03 R-PERNA-04
   bool              PlanejarEntrada(const SBfSinal &sinal, const double volume_total, SBfOrdemEntrada &ordens[])
   {
      if(m_conta == NULL || (sinal.direcao != BF_COMPRA && sinal.direcao != BF_VENDA)) return false;
      SBfInfoSimbolo info;
      if(!m_conta.InfoSimbolo(m_simbolo, info)) return false;
      m_e2 = PERNA2_NENHUMA;
      double v1 = 0.0, v2 = 0.0;
      const double pct1 = (m_n == 1) ? 100.0 : m_p[0].volume_pct;
      if(!Volumes(volume_total, pct1, info.vol_step, info.vol_min, v1, v2))
      {
         if(m_log != NULL) m_log.Aviso(Nome(), StringFormat("volume da 1a perna (%.4f) abaixo do minimo (%.4f): entrada nao enviada, sinal pendente", v1, info.vol_min));
         return false;
      }
      const bool tem2 = (m_n == 2) && (v2 >= info.vol_min) && (v2 > 0.0);
      if(m_n == 1) v1 = MathFloor(volume_total / info.vol_step + 1e-9) * info.vol_step;
      ArrayResize(ordens, tem2 ? 2 : 1);
      ordens[0].volume = v1; ordens[0].preco_planejado = 0.0; ordens[0].a_mercado = true; ordens[0].expira_barras = 0;
      if(m_n == 2 && !tem2)
         Info(StringFormat("volume residual da 2a perna (%.4f) abaixo do minimo: a 1a perna fica como posicao unica", v2));
      if(!tem2) return true;
      const bool compra = (sinal.direcao == BF_COMPRA);
      m_dir2 = sinal.direcao;
      m_preco_recuo = PrecoRecuo(compra, compra ? info.ask : info.bid, m_recuo_pct);
      m_vol2 = v2; m_desde = Agora(); m_e2 = PERNA2_AGUARDANDO;
      ordens[1].volume = v2; ordens[1].preco_planejado = m_preco_recuo; ordens[1].a_mercado = false; ordens[1].expira_barras = m_max_barras;
      Info(StringFormat("1a perna %.4f lote; 2a perna %.4f lote aguardando recuo de %.4f%% (preco %.5f)", v1, v2, m_recuo_pct, m_preco_recuo));
      return true;
   }

   // A cada tick: libera a 2ª perna no recuo ou cancela a espera.
   // @req R-PERNA-03
   void              AcompanharEntrada(const SBfPosicao &pos, SBfOrdemEntrada &liberadas[])
   {
      ArrayResize(liberadas, 0);
      if(m_e2 != PERNA2_AGUARDANDO || m_conta == NULL) return;
      if(!pos.existe) { CancelarPerna2("sem posicao aberta da 1a perna"); return; }
      if(pos.direcao != m_dir2) { CancelarPerna2("a posicao mudou de direcao antes do recuo"); return; }
      SBfInfoSimbolo info;
      if(!m_conta.InfoSimbolo(m_simbolo, info)) return;
      if(RecuoAtingido(m_dir2 == BF_COMPRA, info.bid, info.ask, m_preco_recuo))
      {
         ArrayResize(liberadas, 1);
         liberadas[0].volume = m_vol2; liberadas[0].preco_planejado = m_preco_recuo; liberadas[0].a_mercado = true; liberadas[0].expira_barras = 0;
         m_e2 = PERNA2_CONCLUIDA;
         Info(StringFormat("recuo atingido (%.5f): 2a perna de %.4f lote liberada", m_preco_recuo, m_vol2));
         return;
      }
      if(Expirou(BarrasEntre(m_desde, Agora(), PeriodSeconds(m_tf)), m_max_barras))
         CancelarPerna2(StringFormat("limite de %d barras aguardando o recuo", m_max_barras));
   }

   //--- CManejo ---------------------------------------------------------
   // Perna única fixa: o take vai nativo na ordem. Com duas pernas o take é monitorado (R-PERNA-10).
   // @req R-PERNA-10
   virtual bool      AlvoInicial(const SBfSinal &sinal, const double preco_entrada, double &alvo)
   {
      if(m_n != 1 || m_p[0].modo != BF_PERNA_FIXA || preco_entrada <= 0.0) return false;
      alvo = PrecoNivel(sinal.direcao == BF_COMPRA, preco_entrada, m_p[0].take_pct, true);
      return true;
   }

   // @req R-PERNA-02
   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf)
   {
      m_log = svc.log; m_conta = svc.conta; m_simbolo = simbolo; m_tf = tf;
      m_e2 = PERNA2_NENHUMA; ZerarPernas();
      string erro;
      if(!Validar(erro)) { if(m_log != NULL) m_log.Erro(Nome(), erro); return false; }
      if(m_conta == NULL) { if(m_log != NULL) m_log.Erro(Nome(), "precisa da conta (preco, relogio e especificacao do simbolo)"); return false; }
      if(m_ref != NULL && !m_ref.Iniciar(svc, simbolo, tf)) { if(m_log != NULL) m_log.Erro(Nome(), "referencia do stop movel nao iniciou"); return false; }
      return true;
   }

   // @req R-PERNA-06 R-PERNA-07 R-PERNA-10 R-PERNA-11 R-PERNA-13
   virtual void      Avaliar(const SBfPosicao &posicao, SBfAcaoManejo &acoes[])
   {
      if(!posicao.existe) { ZerarPernas(); return; }
      if(posicao.direcao != BF_COMPRA && posicao.direcao != BF_VENDA) return;
      if(m_conta == NULL) return;
      Sincronizar(posicao);
      SBfInfoSimbolo info;
      if(!m_conta.InfoSimbolo(m_simbolo, info)) return;
      if(m_n == 2) MonitorarFixas(posicao, info, acoes);
      AvaliarStopMovel(posicao, info, acoes);
   }

   virtual string    Nome() { return "ManejoPernas"; }
};

//+------------------------------------------------------------------+
//| Adaptadores: a entrada e o stop inicial do mesmo manejo. Não são |
//| donos do manejo (o orquestrador o destrói como manejo).          |
//+------------------------------------------------------------------+
class CEntradaPernas : public CGestaoEntrada
{
private:
   CManejoPernas    *m_m;
public:
                     CEntradaPernas(CManejoPernas *m) : m_m(m) {}
   virtual bool      Planejar(const SBfSinal &sinal, const double volume_total, SBfOrdemEntrada &ordens[]) { return m_m.PlanejarEntrada(sinal, volume_total, ordens); }
   virtual void      Acompanhar(const SBfPosicao &posicao, SBfOrdemEntrada &liberadas[]) { m_m.AcompanharEntrada(posicao, liberadas); }
   virtual string    Nome() { return "EntradaPernas"; }
};

class CStopPernas : public CStopInicial
{
private:
   CManejoPernas    *m_m;
   CConta           *m_conta;
   string            m_simbolo;
public:
                     CStopPernas(CManejoPernas *m) : m_m(m), m_conta(NULL), m_simbolo("") {}
   virtual bool      Iniciar(const SBfServicos &svc, const string simbolo, ENUM_TIMEFRAMES tf) { m_conta = svc.conta; m_simbolo = simbolo; return m_conta != NULL; }
   // Stop na distância de risco ponderada das pernas (base do dimensionamento). A ordem de cada perna leva o guard-rail dela.
   // @req R-PERNA-12
   virtual bool      Calcular(const SBfSinal &sinal, const double preco_entrada, double &preco_stop)
   {
      if((sinal.direcao != BF_COMPRA && sinal.direcao != BF_VENDA) || preco_entrada <= 0.0) return false;
      SBfInfoSimbolo info;
      if(m_conta == NULL || !m_conta.InfoSimbolo(m_simbolo, info)) return false;
      preco_stop = CRisco::NormalizarPreco(CManejoPernas::PrecoNivel(sinal.direcao == BF_COMPRA, preco_entrada, m_m.DistanciaRiscoPct(), false), info.tick_size, info.digits);
      return preco_stop > 0.0 && preco_stop != preco_entrada;
   }
   virtual string    Nome() { return "StopPernas"; }
};

CGestaoEntrada *CManejoPernas::CriarEntrada() { return new CEntradaPernas(GetPointer(this)); }
CStopInicial   *CManejoPernas::CriarStop()    { return new CStopPernas(GetPointer(this)); }

#endif
