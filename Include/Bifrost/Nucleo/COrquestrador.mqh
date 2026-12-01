//+------------------------------------------------------------------+
//| COrquestrador — monta e executa o robô a partir das PEÇAS (§7).  |
//|                                                                  |
//| Nova barra do timeframe efetivo (§7.3):                          |
//|  1 Gatilho.Avaliar      -> nenhum sinal? fim                     |
//|  2 Filtros (na ordem)   -> o primeiro que negar DESCARTA o sinal |
//|  3 Política de posição  -> mesma direção: ignora; oposta: ignora |
//|                            ou fecha e CONFIRMA o fechamento      |
//|  4 StopInicial          -> sem stop não há ordem (RK-01)         |
//|  5 Dimensionamento      -> volume sugerido ou "não operar"       |
//|  6 TravasRisco          -> volume final ou bloqueio (P10)        |
//|  7 GestaoEntrada        -> parcelas (risco da posição inteira)   |
//|  8 Execucao.Enviar      -> SL nativo junto, retcode verificado   |
//| Com posição aberta: os manejos PROPÕEM; o orquestrador consolida:|
//|  saída total prevalece; stop mais protetor vence; o stop NUNCA   |
//|  anda contra a posição; soma das parciais <= volume aberto.      |
//| Posse (§7.8): quem cria com `new` é dono. As peças e os serviços |
//| entregues ao orquestrador são destruídos por ele em Finalizar(). |
//+------------------------------------------------------------------+
#ifndef BF_CORQUESTRADOR_MQH
#define BF_CORQUESTRADOR_MQH

#include "Tipos.mqh"
#include "CRisco.mqh"
#include "CLogger.mqh"
#include "CConta.mqh"
#include "CContaMT5.mqh"
#include "CHistorico.mqh"
#include "CHistoricoMT5.mqh"
#include "CExecucao.mqh"
#include "CExecucaoMT5.mqh"
#include "CEstatisticasOperacoes.mqh"
#include "CTravasRisco.mqh"
#include "CNovaBarra.mqh"
#include "CRegistroMagic.mqh"
#include "CRegistroRisco.mqh"
#include "CPendentePersistente.mqh"
#include "..\Contratos\CGatilho.mqh"
#include "..\Contratos\CFiltro.mqh"
#include "..\Contratos\CGestaoEntrada.mqh"
#include "..\Contratos\CStopInicial.mqh"
#include "..\Contratos\CManejo.mqh"
#include "..\Contratos\CDimensionamento.mqh"
#include "..\Entradas\CEntradaUnica.mqh"
#include "..\Saidas\CManejoPernas.mqh"

class COrquestrador
{
private:
   enum ENUM_BF_RESULTADO_ENTRADA { ENTRADA_OK, ENTRADA_DESCARTA, ENTRADA_TENTAR_DEPOIS };

   // configuração
   long                        m_magic;
   double                      m_capital_pct;
   ENUM_BF_POLITICA_POSICAO    m_politica;
   double                      m_risco_max_pct;
   double                      m_perda_max_pct;
   int                         m_desvio;
   string                      m_comentario;
   ENUM_BF_NIVEL_LOG           m_nivel;
   bool                        m_usar_registro;
   bool                        m_usar_coord;           // B11: publica BF.RISCO/BF.ALOC (padrão ligado; precisa do registro de magic)
   bool                        m_primeira_barra;
   bool                        m_recalibrar_parcela;    // parcela liberada recalcula stop (o mais protetor) e alvo no preço dela (BF-DEC-080)
   bool                        m_persistir;             // L-03: sinal pendente sobrevive ao restart (padrão desligado; nunca no tester)
   int                         m_pend_validade;         // L-03: N barras de validade do pendente salvo (idade <= 1 + N)
   double                      m_risco_agregado_pct;    // B11: limite de risco agregado da conta, % do saldo (0 = desligado)
   bool                        m_recusar_aloc;          // B11: alocação somada > 100% recusa iniciar (padrão: só avisa)
   bool                        m_reverter_sem_filtro;   // filtro que nega sinal oposto ainda fecha a posição (BF-DEC-079, R-POS-09)
   string                      m_simbolo;
   ENUM_TIMEFRAMES             m_tf;

   // peças (donas)
   CGatilho                   *m_gatilho;
   CFiltro                    *m_filtros[];
   CGestaoEntrada             *m_entrada;
   CStopInicial               *m_stop;
   CManejo                    *m_manejos[];
   CDimensionamento           *m_dim;
   CManejoPernas              *m_padrao;               // manejo padrão por perna (BF-DEC-081); NÃO é dono: é um dos m_manejos

   // serviços (donos)
   CLogger                    *m_log;
   CConta                     *m_conta;
   CHistorico                 *m_hist;
   CExecucao                  *m_exec;
   CEstatisticasOperacoes     *m_est;
   CTravasRisco               *m_travas;
   CNovaBarra                 *m_barra;
   CRegistroMagic             *m_registro;
   CPendentePersistente       *m_pers;                 // L-03
   CRegistroRisco             *m_reg_risco;            // B11: BF.RISCO / BF.ALOC (só com o registro de magic ligado)
   double                      m_rk_vol, m_rk_stop, m_rk_ab;   // posição vista na última publicação (evita recalcular por tick)
   ENUM_BF_DIRECAO             m_rk_dir;

   bool                        m_iniciado;
   bool                        m_tem_pendente;
   SBfSinal                    m_pendente;
   int                         m_contador_barras;     // nº de novas barras processadas
   double                      m_stop_falho;          // última proposta de stop que falhou...
   int                         m_barra_stop_falho;    // ...e em que barra (não repete na mesma barra)
   string                      m_ultima_msg;          // última mensagem "uma vez por barra"
   int                         m_barra_ultima_msg;
   bool                        m_travabt_off;         // InpTravaRiscoBacktestOff (BF-DEC-088): só vale no tester
   int                         m_alertas_min;         // Alerts da mão mínima bloqueada por trava (BF-DEC-087)
   int                         m_barra_alerta_min;    // barra do último Alert (no máximo um por barra)

   static string               NomeDirecao(const ENUM_BF_DIRECAO d) { return d == BF_COMPRA ? "COMPRA" : (d == BF_VENDA ? "VENDA" : "NENHUMA"); }

   void                        Info(const string origem, const string msg)  { if(m_log != NULL) m_log.Info(origem, msg); }
   void                        Aviso(const string origem, const string msg) { if(m_log != NULL) m_log.Aviso(origem, msg); }
   // MQ-07: mensagem repetida a cada tick (mesma peça, mesmo texto, mesma barra) é registrada só uma vez
   void                        InfoUmaVezPorBarra(const string origem, const string msg)
   {
      const string chave = origem + "|" + msg;
      if(chave == m_ultima_msg && m_contador_barras == m_barra_ultima_msg) return;
      m_ultima_msg = chave; m_barra_ultima_msg = m_contador_barras;
      Info(origem, msg);
   }
   void                        Erro(const string origem, const string msg)  { if(m_log != NULL) m_log.Erro(origem, msg); }

   bool                        LerPosicao(SBfPosicao &p)
   {
      if(m_conta == NULL || !m_conta.Posicao(m_magic, m_simbolo, p)) { p.existe = false; p.mista = false; p.volume = 0.0; return false; }
      return true;
   }

   // B11 (R-COORD-06): publica o risco aberto próprio em BF.RISCO. `forcar` ignora o cache da posição vista.
   void                        PublicarRisco(const SBfPosicao &pos, const bool forcar)
   {
      if(m_reg_risco == NULL) return;
      if(!pos.existe)
      {
         m_rk_vol = 0.0; m_rk_stop = 0.0; m_rk_ab = 0.0; m_rk_dir = BF_NENHUMA;
         if(m_reg_risco.RiscoPublicado() != 0.0) m_reg_risco.Publicar(0.0);
         return;
      }
      if(!forcar && pos.volume == m_rk_vol && pos.stop == m_rk_stop && pos.preco_abertura == m_rk_ab && pos.direcao == m_rk_dir) return;
      SBfInfoSimbolo info;
      if(!m_conta.InfoSimbolo(m_simbolo, info)) return;               // mantém o último valor publicado
      const double sem_stop = m_conta.Saldo() * m_capital_pct / 100.0 * m_risco_max_pct / 100.0;   // sem stop: risco máximo da operação
      const double risco = CRisco::RiscoDaPosicao(pos.direcao, pos.volume, pos.preco_abertura, pos.stop, info.tick_size, info.tick_value, sem_stop);
      m_rk_vol = pos.volume; m_rk_stop = pos.stop; m_rk_ab = pos.preco_abertura; m_rk_dir = pos.direcao;
      if(MathAbs(risco - m_reg_risco.RiscoPublicado()) > 1e-9) m_reg_risco.Publicar(risco);
   }
   void                        AtualizarRisco()
   {
      if(m_reg_risco == NULL) return;
      SBfPosicao pos;
      LerPosicao(pos);
      PublicarRisco(pos, true);
   }

   // L-03: todo caminho que cria ou descarta o sinal pendente passa por aqui (memória e disco juntos)
   void                        DefinirPendente(const SBfSinal &sinal)
   {
      m_pendente = sinal; m_tem_pendente = true;
      if(m_pers != NULL) m_pers.Salvar(sinal);
   }
   void                        LimparPendente()
   {
      m_tem_pendente = false;
      if(m_pers != NULL) m_pers.Apagar();
   }

   void                        LiberaPecas()
   {
      if(m_gatilho != NULL) { delete m_gatilho; m_gatilho = NULL; }
      for(int i = 0; i < ArraySize(m_filtros); i++) if(m_filtros[i] != NULL) { delete m_filtros[i]; m_filtros[i] = NULL; }
      ArrayFree(m_filtros);
      if(m_entrada != NULL) { delete m_entrada; m_entrada = NULL; }
      if(m_stop != NULL) { delete m_stop; m_stop = NULL; }
      m_padrao = NULL;
      for(int i = 0; i < ArraySize(m_manejos); i++) if(m_manejos[i] != NULL) { delete m_manejos[i]; m_manejos[i] = NULL; }
      ArrayFree(m_manejos);
      if(m_dim != NULL) { delete m_dim; m_dim = NULL; }
   }

   // BF-DEC-087: a mão mínima excedeu uma trava. Sem ordem; Alert (pop-up) com a trava e o parâmetro a ajustar, no máximo
   // um por barra; o motivo já foi ao log pela trava. O sinal não fica pendente (quem chama devolve ENTRADA_DESCARTA).
   void                        AlertaMaoMinima(const double volume, const string motivo)
   {
      string trava = m_travas.UltimaTrava(), param = m_travas.UltimoParametro();
      if(trava == "") { trava = "TRAVA_DE_RISCO"; param = "os parametros de risco"; }
      const string msg = StringFormat("ALERTA: mao minima %.4f bloqueada pela trava %s - ajuste %s (%s)", volume, trava, param, motivo);
      Aviso("Orquestrador", msg);
      if(m_contador_barras == m_barra_alerta_min) return;
      m_barra_alerta_min = m_contador_barras; m_alertas_min++;
      if(MQLInfoInteger(MQL_PROGRAM_TYPE) == PROGRAM_EXPERT) Alert("Bifrost: ", msg);
   }

   //--- passos 4..8 ----------------------------------------------------
   ENUM_BF_RESULTADO_ENTRADA      ExecutarEntrada(const SBfSinal &sinal)
   {
      SBfInfoSimbolo info;
      if(!m_conta.InfoSimbolo(m_simbolo, info)) { Erro("Orquestrador", "dados do simbolo indisponiveis (tick value/volume): entrada adiada"); return ENTRADA_TENTAR_DEPOIS; }
      const double preco_entrada = (sinal.direcao == BF_COMPRA) ? info.ask : info.bid;

      // 4. stop inicial (obrigatório antes do dimensionamento)
      double preco_stop = 0.0;
      if(!m_stop.Calcular(sinal, preco_entrada, preco_stop))
      { Erro(m_stop.Nome(), "stop inicial indisponivel: nenhuma ordem sera enviada (RK-01)"); return ENTRADA_DESCARTA; }
      const bool stop_no_lado_certo = (sinal.direcao == BF_COMPRA) ? (preco_stop < preco_entrada) : (preco_stop > preco_entrada);
      if(preco_stop <= 0.0 || !stop_no_lado_certo)
      { Erro(m_stop.Nome(), StringFormat("stop %.5f invalido para %s com entrada %.5f: nenhuma ordem (RK-01)", preco_stop, NomeDirecao(sinal.direcao), preco_entrada)); return ENTRADA_DESCARTA; }
      Info(m_stop.Nome(), StringFormat("stop inicial %.5f (entrada %.5f)", preco_stop, preco_entrada));

      // alvo inicial (TP nativo): o 1º manejo que propuser vale; só no lado certo do preço
      double preco_alvo = 0.0;
      for(int i = 0; i < ArraySize(m_manejos); i++)
      {
         double a = 0.0;
         if(!m_manejos[i].AlvoInicial(sinal, preco_entrada, a)) continue;
         const bool lado_certo = (sinal.direcao == BF_COMPRA) ? (a > preco_entrada) : (a < preco_entrada);
         if(a > 0.0 && lado_certo) { preco_alvo = a; Info(m_manejos[i].Nome(), StringFormat("alvo inicial %.5f na ordem", a)); break; }
         Erro(m_manejos[i].Nome(), StringFormat("alvo inicial %.5f invalido: ordem sem alvo", a));
      }

      SBfContextoDimensionamento ctx;
      ctx.direcao = sinal.direcao;
      ctx.capital_base = m_conta.Saldo() * m_capital_pct / 100.0;
      ctx.preco_entrada = preco_entrada; ctx.preco_stop = preco_stop;
      ctx.valor_tick = info.tick_value; ctx.tamanho_tick = info.tick_size;
      ctx.vol_min = info.vol_min; ctx.vol_max = info.vol_max; ctx.vol_step = info.vol_step;

      // 5. dimensionamento
      double volume = 0.0; string detalhe = "";
      if(!m_dim.Calcular(ctx, volume, detalhe)) { Info(m_dim.Nome(), "NAO OPERAR: " + detalhe); return ENTRADA_DESCARTA; }
      Info(m_dim.Nome(), detalhe);
      const bool mao_minima = m_dim.UsouMaoMinima();      // BF-DEC-087: a mão mínima respeita todas as travas (não é reduzida)

      // 6. travas (palavra final)
      double volume_final = 0.0; string motivo = "";
      if(!m_travas.Aplicar(ctx, volume, volume_final, motivo)) { Info(m_travas.Nome(), motivo); if(mao_minima) AlertaMaoMinima(volume, motivo); return ENTRADA_DESCARTA; }
      if(motivo != "") Info(m_travas.Nome(), motivo);
      if(mao_minima && volume_final < volume - 1e-12)
      { Info(m_travas.Nome(), StringFormat("BLOQUEIO:mao minima %.4f excede a trava (caberia %.4f): a mao minima nao e reduzida", volume, volume_final)); AlertaMaoMinima(volume, motivo); return ENTRADA_DESCARTA; }
      // 6b. risco agregado da conta (B11): reduz ou bloqueia conforme o risco aberto dos outros robôs vivos
      if(m_risco_agregado_pct > 0.0 && m_reg_risco != NULL)
      {
         AtualizarRisco();
         double v = volume_final;
         const double outros = m_reg_risco.RiscoDosOutros(m_conta.HoraServidor());
         if(!m_travas.AplicarAgregado(ctx, m_conta.Saldo(), outros, m_reg_risco.RiscoPublicado(), v, motivo)) { Info(m_travas.Nome(), motivo); if(mao_minima) AlertaMaoMinima(volume, motivo); return ENTRADA_DESCARTA; }
         if(motivo != "") Info(m_travas.Nome(), motivo);
         if(mao_minima && v < volume_final - 1e-12)
         { Info(m_travas.Nome(), StringFormat("BLOQUEIO:mao minima %.4f excede o risco agregado (caberia %.4f): a mao minima nao e reduzida", volume_final, v)); AlertaMaoMinima(volume, motivo); return ENTRADA_DESCARTA; }
         volume_final = v;
      }
      Info("Orquestrador", StringFormat("volume antes das travas=%.4f depois=%.4f", volume, volume_final));

      // 7. gestão de entrada (risco da posição inteira = volume final até o stop)
      SBfOrdemEntrada ordens[];
      if(!m_entrada.Planejar(sinal, volume_final, ordens) || ArraySize(ordens) == 0)
      { Erro(m_entrada.Nome(), "nao conseguiu planejar a entrada: sinal mantido para nova tentativa na proxima barra"); return ENTRADA_TENTAR_DEPOIS; }
      const double risco_permitido = volume_final * CRisco::PerdaPorLote(ctx);
      if(!m_travas.LimitarParcelas(ctx, risco_permitido, ordens, motivo)) { Info(m_travas.Nome(), motivo); if(mao_minima) AlertaMaoMinima(volume, motivo); return ENTRADA_DESCARTA; }
      if(motivo != "") Info(m_travas.Nome(), motivo);

      // 8. execução (SL nativo junto). As parcelas não a mercado ficam com a própria gestão de entrada.
      bool enviou_alguma = false;
      for(int i = 0; i < ArraySize(ordens); i++)
      {
         if(!ordens[i].a_mercado) continue;
         // manejo padrão: cada perna leva o guard-rail dela (R-PERNA-05); senão, o stop inicial da peça
         double sl_ordem = preco_stop;
         if(m_padrao != NULL) { const double s = m_padrao.StopDaPerna(i, sinal.direcao, preco_entrada); if(s > 0.0) sl_ordem = s; }
         if(!m_exec.Enviar(sinal.direcao, ordens[i].volume, sl_ordem, preco_alvo, m_comentario))
         {
            Erro(m_exec.Nome(), StringFormat("envio falhou (%s %.4f lote): %s", NomeDirecao(sinal.direcao), ordens[i].volume, enviou_alguma ? "entrada parcial incompleta" : "sinal mantido para nova tentativa na proxima barra"));
            return enviou_alguma ? ENTRADA_DESCARTA : ENTRADA_TENTAR_DEPOIS;
         }
         enviou_alguma = true;
         Info(m_exec.Nome(), StringFormat("ordem %s enviada: %.4f lote, SL %.5f", NomeDirecao(sinal.direcao), ordens[i].volume, sl_ordem));
      }
      AtualizarRisco();
      return ENTRADA_OK;
   }

   //--- passos 1..3 ----------------------------------------------------
   void                        ProcessarNovaBarra()
   {
      SBfSinal sinal;
      sinal.direcao = BF_NENHUMA; sinal.tempo_barra = 0; sinal.preco_referencia = 0.0; sinal.nivel_estrutural = 0.0;
      if(!m_gatilho.Avaliar(sinal))
         Erro(m_gatilho.Nome(), "erro de dados ao avaliar o sinal nesta barra");
      else if(sinal.direcao != BF_NENHUMA)
      {
         Info(m_gatilho.Nome(), StringFormat("sinal %s (ref %.5f)", NomeDirecao(sinal.direcao), sinal.preco_referencia));
         if(m_tem_pendente) { Info("Orquestrador", "sinal novo substitui o sinal pendente"); LimparPendente(); }
         bool negado = false;
         for(int i = 0; i < ArraySize(m_filtros); i++)
         {
            string motivo = "";
            if(!m_filtros[i].Permitir(sinal, motivo)) { Info(m_filtros[i].Nome(), "NEGOU: " + motivo + " - sinal descartado"); negado = true; break; }
         }
         if(!negado) DefinirPendente(sinal);
         else if(m_reverter_sem_filtro) FecharPorSinalOposto(sinal);
      }
      if(m_tem_pendente) TentarPendente();
   }

   // R-POS-09: filtro negou, mas o sinal é oposto à posição aberta: fecha e fica flat (nunca abre).
   void                        FecharPorSinalOposto(const SBfSinal &sinal)
   {
      SBfPosicao pos;
      LerPosicao(pos);
      if(!pos.existe || pos.mista || pos.direcao == sinal.direcao || m_politica == BF_POS_IGNORAR_SINAL) return;
      if(m_conta.PosicaoAlheia(m_magic, m_simbolo)) return;
      if(m_exec.FecharTudo()) Info("Orquestrador", "sinal oposto negado pelo filtro: posicao fechada, sem nova abertura");
      else Erro("Orquestrador", "fechamento por sinal oposto NAO confirmado (filtro negou a abertura)");
   }

   void                        TentarPendente()
   {
      SBfPosicao pos;
      LerPosicao(pos);
      if(pos.mista) { Aviso("Orquestrador", "posicoes nos dois sentidos (hedging): sem novas entradas; sinal mantido"); return; }
      if(m_conta.PosicaoAlheia(m_magic, m_simbolo)) { Aviso("Orquestrador", "posicao de outro magic no simbolo: sem entrada; sinal descartado (L-01)"); LimparPendente(); return; }
      if(pos.existe)
      {
         if(pos.direcao == m_pendente.direcao) { Info("Orquestrador", "ja posicionado na mesma direcao: sinal ignorado"); LimparPendente(); return; }
         if(m_politica == BF_POS_IGNORAR_SINAL) { Info("Orquestrador", "posicao oposta aberta e politica IGNORAR_SINAL: sinal descartado"); LimparPendente(); return; }
         // reversão: fecha e só então abre (TS-06). Sem confirmação o sinal fica pendente para a próxima barra.
         if(!m_exec.FecharTudo()) { Erro("Orquestrador", "fechamento da posicao oposta NAO confirmado: sinal mantido pendente para a proxima barra"); return; }
         LerPosicao(pos);
         if(pos.existe) { Erro("Orquestrador", "posicao ainda aberta apos o fechamento: sinal mantido pendente"); return; }
         Info("Orquestrador", "posicao oposta fechada e confirmada: abrindo a nova");
      }
      const ENUM_BF_RESULTADO_ENTRADA r = ExecutarEntrada(m_pendente);
      if(r != ENTRADA_TENTAR_DEPOIS) LimparPendente();
   }

   //--- manejo (posição aberta) ----------------------------------------
   void                        Manejar(const SBfPosicao &pos)
   {
      SBfAcaoManejo acoes[];
      for(int i = 0; i < ArraySize(m_manejos); i++)
      {
         const int antes = ArraySize(acoes);
         m_manejos[i].Avaliar(pos, acoes);
         for(int k = antes; k < ArraySize(acoes); k++) acoes[k].origem = m_manejos[i].Nome();
      }
      const int n = ArraySize(acoes);
      if(n == 0) return;

      // 1) saída total prevalece sobre qualquer outra proposta
      for(int i = 0; i < n; i++)
      {
         if(acoes[i].tipo != BF_ACAO_SAIDA_TOTAL) continue;
         Info(acoes[i].origem, "SAIDA_TOTAL: " + acoes[i].motivo + (n > 1 ? " (prevalece sobre as demais propostas)" : ""));
         if(!m_exec.FecharTudo()) Erro("Orquestrador", "saida total NAO confirmada; nova tentativa no proximo tick");
         return;
      }

      // 2) stops: vale o MAIS PROTETOR, e o stop NUNCA anda contra a posição.
      //    A comparação é feita em TICKS (meio tick de tolerância): propostas "melhores" por 1e-7 não são melhoras.
      double melhor = 0.0; string origem_melhor = "";
      SBfInfoSimbolo info_stop;
      bool tem_info = false;
      for(int i = 0; i < n; i++) if(acoes[i].tipo == BF_ACAO_MOVER_STOP) { tem_info = m_conta.InfoSimbolo(m_simbolo, info_stop); break; }
      for(int i = 0; i < n; i++)
      {
         if(acoes[i].tipo != BF_ACAO_MOVER_STOP) continue;
         double c = acoes[i].novo_stop;
         if(c <= 0.0) { Aviso(acoes[i].origem, "proposta de stop invalida (<= 0) ignorada"); continue; }
         const double tick = tem_info ? info_stop.tick_size : 0.0;
         if(tem_info) c = CRisco::NormalizarPreco(c, info_stop.tick_size, info_stop.digits);
         if(!CRisco::StopMelhora(pos.direcao, pos.stop, c, tick))
         { InfoUmaVezPorBarra(acoes[i].origem, StringFormat("proposta de stop %.5f ignorada: nao melhora o stop atual %.5f (o stop nunca piora)", c, pos.stop)); continue; }
         const bool mais_protetor = (melhor <= 0.0) ? true : ((pos.direcao == BF_COMPRA) ? (c > melhor) : (c < melhor));
         if(mais_protetor) { melhor = c; origem_melhor = acoes[i].origem; }
      }
      if(melhor > 0.0)
      {
         // mesma proposta que já falhou NESTA barra: não repete (sem spam de log nem de ordens); tenta de novo na próxima barra
         if(melhor == m_stop_falho && m_contador_barras == m_barra_stop_falho) { /* suprimido */ }
         else if(m_exec.ModificarStop(melhor)) { m_stop_falho = 0.0; Info(origem_melhor, StringFormat("stop movido para %.5f (mais protetor entre as propostas)", melhor)); }
         else
         {
            m_stop_falho = melhor; m_barra_stop_falho = m_contador_barras;
            Aviso("Orquestrador", StringFormat("stop %.5f proposto por %s nao foi aplicado (nova tentativa na proxima barra)", melhor, origem_melhor));
         }
      }

      // 3) parciais: a soma nunca excede o volume aberto
      double soma = 0.0; string origens = "";
      for(int i = 0; i < n; i++)
         if(acoes[i].tipo == BF_ACAO_SAIDA_PARCIAL && acoes[i].volume > 0.0) { soma += acoes[i].volume; origens += acoes[i].origem + " "; }
      if(soma <= 0.0) return;
      SBfInfoSimbolo info;
      if(!m_conta.InfoSimbolo(m_simbolo, info)) { Erro("Orquestrador", "dados do simbolo indisponiveis para a saida parcial"); return; }
      double vol = soma;
      if(vol >= pos.volume - 1e-12)
      {
         Aviso("Orquestrador", StringFormat("soma das parciais %.4f >= volume aberto %.4f: limitada ao volume aberto (saida total)", soma, pos.volume));
         if(!m_exec.FecharTudo()) Erro("Orquestrador", "saida total NAO confirmada");
         return;
      }
      vol = CRisco::ArredondarBaixo(vol, info.vol_step);
      if(vol < info.vol_min - 1e-12) { Info("Orquestrador", StringFormat("saida parcial %.4f abaixo do minimo do simbolo: ignorada", vol)); return; }
      if(m_exec.FecharParcial(vol)) Info(origens, StringFormat("saida parcial de %.4f lote", vol));
   }

   // R-PARC-03: stop recalculado no preço da parcela (o mais protetor com o vigente) e alvo medido do preço dela. Sem cálculo válido, mantém o vigente.
   void                        RecalibrarParcela(const SBfPosicao &pos, double &sl, double &tp)
   {
      SBfInfoSimbolo info;
      if(!m_conta.InfoSimbolo(m_simbolo, info)) return;
      const bool compra = (pos.direcao == BF_COMPRA);
      const double preco = compra ? info.ask : info.bid;
      SBfSinal s;
      s.direcao = pos.direcao; s.tempo_barra = 0; s.preco_referencia = preco; s.nivel_estrutural = 0.0;
      double novo = 0.0;
      if(m_stop.Calcular(s, preco, novo) && novo > 0.0)
      {
         const bool lado_certo = compra ? (novo < preco) : (novo > preco);
         const bool mais_protetor = (pos.stop <= 0.0) || (compra ? (novo > pos.stop) : (novo < pos.stop));
         if(lado_certo && mais_protetor) sl = novo;
      }
      for(int i = 0; i < ArraySize(m_manejos); i++)
      {
         double a = 0.0;
         if(!m_manejos[i].AlvoInicial(s, preco, a)) continue;
         if(a > 0.0 && (compra ? (a > preco) : (a < preco))) { tp = a; break; }
      }
   }

   void                        LiberarParcelasPendentes(const SBfPosicao &pos)
   {
      SBfOrdemEntrada liberadas[];
      m_entrada.Acompanhar(pos, liberadas);
      for(int i = 0; i < ArraySize(liberadas); i++)
      {
         if(!pos.existe || liberadas[i].volume <= 0.0) continue;
         double sl = pos.stop, tp = 0.0;
         if(m_padrao != NULL)
         {
            SBfInfoSimbolo inf;
            if(m_conta.InfoSimbolo(m_simbolo, inf))
            {
               const double s = m_padrao.StopParaParcela(pos, pos.direcao == BF_COMPRA ? inf.ask : inf.bid);   // R-PERNA-09
               if(s > 0.0) sl = s;
            }
            tp = 0.0;                                                                                       // R-PERNA-10: com duas pernas o take é monitorado
         }
         else if(m_recalibrar_parcela) RecalibrarParcela(pos, sl, tp);
         if(m_exec.Enviar(pos.direcao, liberadas[i].volume, sl, tp, m_comentario))
            Info(m_entrada.Nome(), StringFormat("parcela de %.4f lote liberada e enviada com stop %.5f e alvo %.5f", liberadas[i].volume, sl, tp));
         else Erro(m_entrada.Nome(), "parcela liberada NAO foi enviada");
      }
   }

public:
                     COrquestrador()
                     : m_magic(0), m_capital_pct(100.0), m_politica(BF_POS_REVERTER_APOS_FECHAR), m_risco_max_pct(2.0), m_perda_max_pct(5.0),
                       m_desvio(10), m_comentario(""), m_nivel(BF_LOG_INFO), m_usar_registro(true), m_usar_coord(true), m_primeira_barra(false), m_persistir(false), m_pend_validade(1), m_risco_agregado_pct(0.0), m_recusar_aloc(false), m_reverter_sem_filtro(false), m_recalibrar_parcela(false), m_simbolo(""), m_tf(PERIOD_CURRENT),
                       m_gatilho(NULL), m_entrada(NULL), m_stop(NULL), m_dim(NULL), m_padrao(NULL),
                       m_log(NULL), m_conta(NULL), m_hist(NULL), m_exec(NULL), m_est(NULL), m_travas(NULL), m_barra(NULL), m_registro(NULL), m_pers(NULL), m_reg_risco(NULL), m_rk_vol(0.0), m_rk_stop(0.0), m_rk_ab(0.0), m_rk_dir(BF_NENHUMA),
                       m_iniciado(false), m_tem_pendente(false), m_contador_barras(0), m_stop_falho(0.0), m_barra_stop_falho(-1), m_ultima_msg(""), m_barra_ultima_msg(-1),
                       m_travabt_off(false), m_alertas_min(0), m_barra_alerta_min(-1) {}
                    ~COrquestrador() { Finalizar(); }

   //--- configuração (antes de Iniciar) --------------------------------
   void              Configurar(const long magic, const double capital_alocado_pct, const ENUM_BF_POLITICA_POSICAO politica = BF_POS_REVERTER_APOS_FECHAR)
   { m_magic = magic; m_capital_pct = capital_alocado_pct; m_politica = politica; }
   void              ConfigurarTravas(const double risco_max_operacao_pct, const double perda_max_diaria_pct)
   { m_risco_max_pct = risco_max_operacao_pct; m_perda_max_pct = perda_max_diaria_pct; }
   void              ConfigurarExecucao(const int desvio_pontos, const string comentario = "") { m_desvio = desvio_pontos; m_comentario = comentario; }
   void              ConfigurarLog(const ENUM_BF_NIVEL_LOG nivel) { m_nivel = nivel; }
   void              DesabilitarRegistroMagic() { m_usar_registro = false; }
   // Desliga só a coordenação entre robôs (B11, R-COORD-07): não publica BF.RISCO/BF.ALOC, não avisa alocação e não aplica o limite agregado.
   // O registro de magic (magic único com batimento) continua ligado. Padrão: coordenação ligada.
   void              DesabilitarCoordenacao() { m_usar_coord = false; }
   // A 1ª barra observada após iniciar também é processada (BF-DEC-076, D-02). Padrão: desligado.
   void              ProcessarPrimeiraBarra(const bool v) { m_primeira_barra = v; }
   // O sinal oposto fecha a posição mesmo se o filtro negar a abertura: o robô fica flat (o filtro bloqueia só a abertura). Padrão: desligado.
   void              ReverterIndependenteDoFiltro(const bool v) { m_reverter_sem_filtro = v; }
   // Parcela de entrada liberada (entrada parcial): recalcula o stop inicial no preço dela e usa o mais protetor entre ele e o vigente (nunca
   // afrouxa); o alvo inicial também é medido do preço da parcela e vai na ordem. Padrão: desligado (parcela sai com o stop vigente e sem alvo).
   void              RecalibrarNaParcela(const bool v) { m_recalibrar_parcela = v; }
   // InpTravaRiscoBacktestOff (BF-DEC-088): desliga as travas de risco SÓ no Strategy Tester (fora dele é ignorado, com aviso no log).
   // Cada entrada que a trava barraria vira TRAVA_IGNORADA no log. Padrão: false (a baseline oficial de qualquer robô usa false).
   void              TravaRiscoBacktestOff(const bool v) { m_travabt_off = v; }

   // B11 — coordenação (exige o registro de magic ligado). Limite de risco aberto somado de todos os robôs vivos, em % do SALDO da conta
   // (0 = desligado, padrão). Alocações somadas > 100% avisam; com `RecusarAlocacaoExcedida(true)` o robô recusa iniciar.
   void              RiscoAgregadoMaxPct(const double pct) { m_risco_agregado_pct = pct; }
   void              RecusarAlocacaoExcedida(const bool v) { m_recusar_aloc = v; }

   // L-03 (BF-DEC-085): persiste o sinal pendente em GlobalVariable (chave login+símbolo+timeframe+magic) e o restaura no Iniciar.
   // Padrão: desligado. No Strategy Tester e na otimização nunca persiste.
   void              Persistencia(const bool v) { m_persistir = v; }
   // Sinal salvo só é restaurado se idade em barras <= 1 + N (padrão N = 1); mais velho é descartado e logado.
   void              PendenteValidadeBarras(const int n) { m_pend_validade = n; }

   // As peças passam a pertencer ao orquestrador (ele as destrói em Finalizar)
   void              DefinirGatilho(CGatilho *g)            { if(m_gatilho != NULL && m_gatilho != g) delete m_gatilho; m_gatilho = g; }
   void              AdicionarFiltro(CFiltro *f)            { const int n = ArraySize(m_filtros); ArrayResize(m_filtros, n + 1); m_filtros[n] = f; }
   void              DefinirGestaoEntrada(CGestaoEntrada *e){ if(m_entrada != NULL && m_entrada != e) delete m_entrada; m_entrada = e; }
   void              DefinirStopInicial(CStopInicial *s)    { if(m_stop != NULL && m_stop != s) delete m_stop; m_stop = s; }
   void              AdicionarManejo(CManejo *m)            { const int n = ArraySize(m_manejos); ArrayResize(m_manejos, n + 1); m_manejos[n] = m; }
   // Manejo padrão por perna (BF-DEC-081): o mesmo objeto cumpre os papéis de gestão de entrada, stop inicial e manejo.
   void              DefinirManejoPadrao(CManejoPernas *m)
   {
      if(m == NULL) return;
      DefinirGestaoEntrada(m.CriarEntrada());
      DefinirStopInicial(m.CriarStop());
      AdicionarManejo(m);
      m_padrao = m;
   }
   void              DefinirDimensionamento(CDimensionamento *d) { if(m_dim != NULL && m_dim != d) delete m_dim; m_dim = d; }

   // Serviços injetáveis (testes com fakes). Também passam a pertencer ao orquestrador.
   void              DefinirConta(CConta *c)        { if(m_conta != NULL && m_conta != c) delete m_conta; m_conta = c; }
   void              DefinirHistorico(CHistorico *h){ if(m_hist != NULL && m_hist != h) delete m_hist; m_hist = h; }
   void              DefinirExecucao(CExecucao *e)  { if(m_exec != NULL && m_exec != e) delete m_exec; m_exec = e; }

   //--- acesso de leitura (testes/diagnóstico) -------------------------
   CLogger          *Log() { return m_log; }
   CEstatisticasOperacoes *Estatisticas() { return m_est; }
   bool              Iniciado() const { return m_iniciado; }
   bool              TemSinalPendente() const { return m_tem_pendente; }
   int               AlertasMaoMinima() const { return m_alertas_min; }
   int               TravasIgnoradas() const { return (m_travas != NULL) ? m_travas.Ignoradas() : 0; }
   double            RiscoMaxVistoPct() const { return (m_travas != NULL) ? m_travas.RiscoMaxVistoPct() : 0.0; }
   // Linha de resumo (estouros, risco máximo e perda diária máxima vistos); "" se a trava não está desligada
   string            ResumoTravaBacktest() const { return (m_travas != NULL && m_travas.BacktestOffAtivo()) ? m_travas.Resumo() : ""; }

   //--- ciclo de vida ---------------------------------------------------
   // INIT_SUCCEEDED | INIT_PARAMETERS_INCORRECT (peça/parâmetro inválido) | INIT_FAILED (magic em uso, serviço indisponível)
   int               Iniciar(const string simbolo, const ENUM_TIMEFRAMES tf)
   {
      if(m_iniciado) return INIT_FAILED;
      m_simbolo = simbolo; m_tf = tf;
      if(m_log == NULL) m_log = new CLogger(m_nivel, true, 500);
      else m_log.Nivel(m_nivel);

      // 1. validação do que o orquestrador exige
      if(m_magic == 0) { Erro("Orquestrador", "InpMagic = 0 e recusado: defina um magic number unico por robo"); return INIT_PARAMETERS_INCORRECT; }
      if(m_capital_pct <= 0.0 || m_capital_pct > 100.0) { Erro("Orquestrador", "InpCapitalAlocadoPct deve estar em (0, 100]"); return INIT_PARAMETERS_INCORRECT; }
      if(m_pend_validade < 0) { Erro("Orquestrador", "InpPendenteValidadeBarras deve ser >= 0"); return INIT_PARAMETERS_INCORRECT; }
      if(m_gatilho == NULL) { Erro("Orquestrador", "falta o Gatilho (exatamente 1 por robo)"); return INIT_PARAMETERS_INCORRECT; }
      if(m_stop == NULL)    { Erro("Orquestrador", "falta o StopInicial (exatamente 1 por robo)"); return INIT_PARAMETERS_INCORRECT; }
      if(m_dim == NULL)     { Erro("Orquestrador", "falta o Dimensionamento (exatamente 1 por robo)"); return INIT_PARAMETERS_INCORRECT; }
      if(m_entrada == NULL) m_entrada = new CEntradaUnica();       // padrão do §7.1
      for(int i = 0; i < ArraySize(m_filtros); i++) if(m_filtros[i] == NULL) { Erro("Orquestrador", "filtro nulo"); return INIT_PARAMETERS_INCORRECT; }
      for(int i = 0; i < ArraySize(m_manejos); i++) if(m_manejos[i] == NULL) { Erro("Orquestrador", "manejo nulo"); return INIT_PARAMETERS_INCORRECT; }

      // 2. serviços padrão (reais) quando não foram injetados
      if(m_conta == NULL) m_conta = new CContaMT5();
      if(m_hist == NULL)  m_hist = new CHistoricoMT5();
      if(m_exec == NULL)  m_exec = new CExecucaoMT5();

      m_est = new CEstatisticasOperacoes();
      if(!m_est.Iniciar(m_hist, m_magic, simbolo)) { Erro("Orquestrador", "nao foi possivel ler o historico de operacoes"); return INIT_FAILED; }
      m_travas = new CTravasRisco(m_risco_max_pct, m_perda_max_pct);
      m_travas.RiscoAgregadoMaxPct(m_risco_agregado_pct);
      m_travas.TravaBacktestOff(m_travabt_off);
      if(!m_travas.Iniciar(m_conta, m_est, m_log, m_magic, simbolo)) return INIT_PARAMETERS_INCORRECT;
      m_barra = new CNovaBarra();
      m_barra.ProcessarPrimeiraBarra(m_primeira_barra);
      if(!m_barra.Iniciar(simbolo, tf)) { Erro("Orquestrador", "simbolo invalido para a deteccao de nova barra"); return INIT_PARAMETERS_INCORRECT; }
      if(!m_exec.Iniciar(simbolo, m_magic, m_desvio, m_log)) { Erro("Orquestrador", "execucao nao iniciou"); return INIT_FAILED; }

      // 3. magic único com batimento (§7.7 item 1)
      if(m_usar_registro)
      {
         m_registro = new CRegistroMagic();
         if(!m_registro.Registrar(m_magic, m_conta.HoraServidor()))
         {
            Erro("Orquestrador", StringFormat("magic %I64d ja esta em uso por outro robo (batimento recente): recusando iniciar", m_magic));
            return INIT_FAILED;
         }
      }

      // 3b. coordenação entre robôs (B11): publica alocação e risco; alocações somadas > 100% avisam ou recusam
      if(m_registro != NULL && m_usar_coord)
      {
         m_reg_risco = new CRegistroRisco();
         if(!m_reg_risco.Iniciar(m_magic, m_capital_pct)) { Erro("Orquestrador", "nao foi possivel publicar BF.RISCO/BF.ALOC (variaveis globais indisponiveis)"); return INIT_FAILED; }
         const double total_aloc = m_reg_risco.AlocacaoDosOutros(m_conta.HoraServidor()) + m_capital_pct;
         if(total_aloc > 100.0 + 1e-9)
         {
            const string msg = StringFormat("alocacao de capital somada dos robos vivos = %.1f%% (> 100%%; este robo %.1f%%)", total_aloc, m_capital_pct);
            if(m_recusar_aloc) { Erro("Orquestrador", msg + ": recusando iniciar (InpRecusarAlocacaoExcedida)"); m_reg_risco.Liberar(); return INIT_FAILED; }
            Aviso("Orquestrador", msg);
            if(MQLInfoInteger(MQL_PROGRAM_TYPE) == PROGRAM_EXPERT) Alert("Bifrost: ", msg);
         }
      }
      else if(m_risco_agregado_pct > 0.0)
         Aviso("Orquestrador", "InpRiscoAgregadoMaxPct > 0 exige o registro de magic e a coordenacao ligados: coordenacao inativa");

      // 4. peças: parâmetros validados no Iniciar() de cada uma
      SBfServicos svc; svc.log = m_log; svc.conta = m_conta; svc.estatisticas = m_est;
      if(!m_gatilho.Iniciar(svc, simbolo, tf)) { Erro(m_gatilho.Nome(), "parametro invalido"); return INIT_PARAMETERS_INCORRECT; }
      for(int i = 0; i < ArraySize(m_filtros); i++)
         if(!m_filtros[i].Iniciar(svc, simbolo, tf)) { Erro(m_filtros[i].Nome(), "parametro invalido"); return INIT_PARAMETERS_INCORRECT; }
      if(!m_entrada.Iniciar(svc, simbolo, tf)) { Erro(m_entrada.Nome(), "parametro invalido"); return INIT_PARAMETERS_INCORRECT; }
      if(!m_stop.Iniciar(svc, simbolo, tf))    { Erro(m_stop.Nome(), "parametro invalido"); return INIT_PARAMETERS_INCORRECT; }
      for(int i = 0; i < ArraySize(m_manejos); i++)
         if(!m_manejos[i].Iniciar(svc, simbolo, tf)) { Erro(m_manejos[i].Nome(), "parametro invalido"); return INIT_PARAMETERS_INCORRECT; }
      if(!m_dim.Iniciar(svc, simbolo, tf)) { Erro(m_dim.Nome(), "parametro invalido"); return INIT_PARAMETERS_INCORRECT; }

      // 5. persistência do sinal pendente (L-03): restaura o que sobreviveu ao restart, se ainda válido
      if(m_persistir && !MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_OPTIMIZATION))
      {
         m_pers = new CPendentePersistente();
         const ENUM_TIMEFRAMES tf_ef = (tf == PERIOD_CURRENT) ? (ENUM_TIMEFRAMES)Period() : tf;
         if(!m_pers.Iniciar(m_conta.Login(), simbolo, tf_ef, m_magic)) { Erro("Orquestrador", "chave de persistencia do sinal pendente invalida (simbolo muito longo?)"); return INIT_PARAMETERS_INCORRECT; }
         if(m_conta.Login() == 0) Aviso("Orquestrador", "login 0 (terminal desconectado?): a chave do sinal pendente fica sem a conta");
         SBfSinal salvo;
         if(m_pers.Ler(salvo))
         {
            const datetime agora = m_conta.HoraServidor();
            const int idade = CPendentePersistente::IdadeEmBarras(salvo.tempo_barra, agora, tf_ef);
            if(CPendentePersistente::Valido(salvo.tempo_barra, agora, tf_ef, m_pend_validade))
            {
               m_pendente = salvo; m_tem_pendente = true;
               Info("Orquestrador", StringFormat("sinal pendente restaurado: %s da barra %s (idade %d barras, validade 1+%d); sera tentado na proxima nova barra", NomeDirecao(salvo.direcao), TimeToString(salvo.tempo_barra), idade, m_pend_validade));
            }
            else
            {
               Aviso("Orquestrador", StringFormat("sinal pendente salvo expirou (%s da barra %s, idade %d barras > 1+%d): descartado", NomeDirecao(salvo.direcao), TimeToString(salvo.tempo_barra), idade, m_pend_validade));
               m_pers.Apagar();
            }
         }
      }

      m_iniciado = true;
      string filtros = "";
      for(int i = 0; i < ArraySize(m_filtros); i++) filtros += (i > 0 ? "," : "") + m_filtros[i].Nome();
      string manejos = "";
      for(int i = 0; i < ArraySize(m_manejos); i++) manejos += (i > 0 ? "," : "") + m_manejos[i].Nome();
      Info("Orquestrador", StringFormat("iniciado: %s %s magic=%I64d capital=%.1f%% | gatilho=%s filtros=[%s] entrada=%s stop=%s manejos=[%s] dim=%s | historico=%d operacoes",
           simbolo, EnumToString(tf), m_magic, m_capital_pct, m_gatilho.Nome(), filtros, m_entrada.Nome(), m_stop.Nome(), manejos, m_dim.Nome(), m_est.Total()));
      return INIT_SUCCEEDED;
   }

   void              AoTick()
   {
      if(!m_iniciado) return;
      if(m_barra.Verificar()) AoNovaBarra();
      AoManejo();
   }

   // Passos 1..8 do §7.3 (uma vez por nova barra do timeframe efetivo). Público para o teste dirigir o fluxo sem relógio.
   void              AoNovaBarra()
   {
      if(!m_iniciado) return;
      m_contador_barras++;
      ProcessarNovaBarra();
   }

   // Com posição aberta: manejos propõem, o orquestrador consolida e executa; parcelas de entrada pendentes são liberadas.
   void              AoManejo()
   {
      if(!m_iniciado) return;
      SBfPosicao pos;
      LerPosicao(pos);
      PublicarRisco(pos, false);
      if(!pos.existe) return;
      Manejar(pos);
      LiberarParcelasPendentes(pos);
   }

   // OnTradeTransaction: registra nas estatísticas a operação que acabou de encerrar (sem varrer o histórico inteiro)
   void              AoTransacao(const MqlTradeTransaction &t)
   {
      if(!m_iniciado) return;
      SBfOperacao op;
      if(m_hist.ProcessarTransacao(t, m_magic, m_simbolo, op) && m_est.Registrar(op))
         Info("Orquestrador", StringFormat("operacao encerrada: resultado=%.2f (total de operacoes: %d)", op.resultado, m_est.Total()));
      AtualizarRisco();
   }

   // OnTimer (~60 s): batimento do registro de magic
   void              AoTimer()
   {
      if(m_iniciado && m_registro != NULL) m_registro.Batimento(m_conta.HoraServidor());
      if(m_iniciado) AtualizarRisco();
   }

   // Destrói TODAS as peças e serviços; libera o registro de magic. Idempotente.
   void              Finalizar()
   {
      if(m_travas != NULL && m_travas.BacktestOffAtivo()) Info("Orquestrador", m_travas.Resumo());
      if(m_reg_risco != NULL) { m_reg_risco.Liberar(); delete m_reg_risco; m_reg_risco = NULL; }
      if(m_registro != NULL) { m_registro.Liberar(); delete m_registro; m_registro = NULL; }
      if(m_pers != NULL)     { delete m_pers; m_pers = NULL; }          // NÃO apaga o sinal salvo: é o que sobrevive ao restart (L-03)
      LiberaPecas();
      if(m_barra != NULL)   { delete m_barra; m_barra = NULL; }
      if(m_travas != NULL)  { delete m_travas; m_travas = NULL; }
      if(m_est != NULL)     { delete m_est; m_est = NULL; }
      if(m_exec != NULL)    { delete m_exec; m_exec = NULL; }
      if(m_hist != NULL)    { delete m_hist; m_hist = NULL; }
      if(m_conta != NULL)   { delete m_conta; m_conta = NULL; }
      if(m_log != NULL)     { delete m_log; m_log = NULL; }
      m_iniciado = false; m_tem_pendente = false;
   }
};

#endif
