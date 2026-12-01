//+------------------------------------------------------------------+
//| BfTest.mqh — harness de testes do Bifrost (scripts de teste MQL5)|
//| Resultado vai para um JSON em FILE_COMMON (não se faz parsing de |
//| Print): bifrost_tests\<script>.json                              |
//| Uso:                                                             |
//|   #include "..\Include\Bifrost\Teste\BfTest.mqh"                 |
//|   void OnStart() { BfCheck("T-001", x == 1, "detalhe", "R-001"); |
//|                    BfFinalizar(); }                              |
//+------------------------------------------------------------------+
#ifndef BF_TEST_MQH
#define BF_TEST_MQH

#property strict

class CBfTeste
{
private:
   int      m_total;
   int      m_aprovados;
   int      m_falhas;
   int      m_puladas;
   string   m_linhas[];
   string   m_grupos[];       // ids de teste (T-xxx) já vistos, na ordem
   bool     m_grupo_falhou[];

   string   Escapar(const string s) const
   {
      string r = "";
      const int n = StringLen(s);
      for(int i = 0; i < n; i++)
      {
         const ushort c = StringGetCharacter(s, i);
         if(c == '"')       r += "\\\"";
         else if(c == '\\') r += "\\\\";
         else if(c == '\n') r += "\\n";
         else if(c == '\r') r += "\\r";
         else if(c == '\t') r += "\\t";
         else if(c < 32)    r += " ";
         else               r += ShortToString(c);
      }
      return r;
   }

   void     MarcarGrupo(const string id, const bool ok)
   {
      const int n = ArraySize(m_grupos);
      for(int i = 0; i < n; i++)
         if(m_grupos[i] == id) { if(!ok) m_grupo_falhou[i] = true; return; }
      ArrayResize(m_grupos, n + 1);
      ArrayResize(m_grupo_falhou, n + 1);
      m_grupos[n] = id;
      m_grupo_falhou[n] = !ok;
   }

public:
            CBfTeste() : m_total(0), m_aprovados(0), m_falhas(0), m_puladas(0) {}

   void     Reiniciar()
   {
      m_total = 0; m_aprovados = 0; m_falhas = 0; m_puladas = 0;
      ArrayFree(m_linhas); ArrayFree(m_grupos); ArrayFree(m_grupo_falhou);
   }

   int      Total() const     { return m_total; }
   int      Aprovados() const { return m_aprovados; }
   int      Falhas() const    { return m_falhas; }
   int      Puladas() const   { return m_puladas; }

   // Teste NÃO verificável neste ambiente (ex.: terminal sem conexão com o servidor).
   // Conta à parte: nunca é PASS nem FAIL, e o motivo fica no JSON.
   void     Pular(const string id, const string motivo, const string req = "")
   {
      m_puladas++;
      PrintFormat("[SKIP] %s - %s", id, motivo);
      const int n = ArraySize(m_linhas);
      ArrayResize(m_linhas, n + 1);
      m_linhas[n] = StringFormat("{\"id\":\"%s\",\"req\":\"%s\",\"pass\":false,\"skipped\":true,\"detail\":\"%s\"}",
                                 Escapar(id), Escapar(req), Escapar(motivo));
   }

   // id = "T-xxx"; req = regras que o teste cobre ("R-001 R-002"), liga teste → regra (§10.2)
   bool     Check(const string id, const bool condicao, const string detalhe = "", const string req = "")
   {
      m_total++;
      if(condicao) { m_aprovados++; PrintFormat("[PASS] %s", id); }
      else         { m_falhas++;    PrintFormat("[FAIL] %s - %s", id, detalhe); }
      MarcarGrupo(id, condicao);
      const int n = ArraySize(m_linhas);
      ArrayResize(m_linhas, n + 1);
      m_linhas[n] = StringFormat("{\"id\":\"%s\",\"req\":\"%s\",\"pass\":%s,\"detail\":\"%s\"}",
                                 Escapar(id), Escapar(req), condicao ? "true" : "false", Escapar(detalhe));
      return condicao;
   }

   bool     CheckNear(const string id, const double obtido, const double esperado, const double tol,
                      const string detalhe = "", const string req = "")
   {
      const bool ok = (MathAbs(obtido - esperado) <= tol);
      return Check(id, ok, ok ? detalhe : StringFormat("obtido=%.10g esperado=%.10g tol=%.3g %s", obtido, esperado, tol, detalhe), req);
   }

   // Grava bifrost_tests\<script>.json em FILE_COMMON. Devolve false se não conseguiu gravar.
   bool     Finalizar()
   {
      const string script = MQLInfoString(MQL_PROGRAM_NAME);
      string json = StringFormat("{\"script\":\"%s\",\"total\":%d,\"pass\":%d,\"fail\":%d,\"skipped\":%d,\"groups\":[", Escapar(script), m_total, m_aprovados, m_falhas, m_puladas);
      for(int i = 0; i < ArraySize(m_grupos); i++)
         json += StringFormat("%s{\"id\":\"%s\",\"pass\":%s}", (i > 0 ? "," : ""), Escapar(m_grupos[i]), m_grupo_falhou[i] ? "false" : "true");
      json += "],\"tests\":[";
      for(int i = 0; i < ArraySize(m_linhas); i++)
         json += (i > 0 ? "," : "") + m_linhas[i];
      json += "]}";

      FolderCreate("bifrost_tests", FILE_COMMON);
      const string arq = "bifrost_tests\\" + script + ".json";
      const int h = FileOpen(arq, FILE_WRITE | FILE_BIN | FILE_COMMON);
      if(h == INVALID_HANDLE)
      {
         PrintFormat("BfTest: não foi possível gravar %s (erro %d)", arq, GetLastError());
         return false;
      }
      uchar bytes[];
      const int n = StringToCharArray(json, bytes, 0, WHOLE_ARRAY, CP_UTF8);
      FileWriteArray(h, bytes, 0, n > 0 ? n - 1 : 0);   // sem o NUL final
      FileClose(h);
      PrintFormat("BfTest: %d testes, %d PASS, %d FAIL, %d SKIP -> %s", m_total, m_aprovados, m_falhas, m_puladas, arq);
      return true;
   }
};

CBfTeste g_bf_teste;

bool BfCheck(const string id, const bool condicao, const string detalhe = "", const string req = "")
{ return g_bf_teste.Check(id, condicao, detalhe, req); }

bool BfCheckNear(const string id, const double obtido, const double esperado, const double tol,
                 const string detalhe = "", const string req = "")
{ return g_bf_teste.CheckNear(id, obtido, esperado, tol, detalhe, req); }

void BfSkip(const string id, const string motivo, const string req = "")
{ g_bf_teste.Pular(id, motivo, req); }

bool BfFinalizar() { return g_bf_teste.Finalizar(); }

#endif // BF_TEST_MQH
