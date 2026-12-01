//+------------------------------------------------------------------+
//| BfTesterExport.mqh — exporta TesterStatistics em JSON            |
//| Ativado só com #define BF_TESTER_EXPORT ANTES do #include.       |
//| Implementa OnTester(): o EA NÃO pode ter o próprio OnTester().   |
//| Saída: FILE_COMMON\bifrost_tester\<expert>.json                  |
//+------------------------------------------------------------------+
#ifndef BF_TESTER_EXPORT_MQH
#define BF_TESTER_EXPORT_MQH

#ifdef BF_TESTER_EXPORT

#property strict

string BfNumeroJson(const double v)
{
   if(!MathIsValidNumber(v)) return "null";
   return DoubleToString(v, 8);
}

// Lista de negociações (BF-DEC-076): hora;ticket;tipo;entrada;volume;preco;lucro;motivo;magic.
// Alimenta tools/bf-deals-diff.js (primeira negociação que diverge entre dois backtests).
void BfExportarNegociacoes(const string expert)
{
   if(!HistorySelect(0, TimeCurrent())) return;
   const int h = FileOpen("bifrost_tester\\" + expert + ".deals.csv", FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON);
   if(h == INVALID_HANDLE) return;
   FileWriteString(h, "hora;ticket;tipo;entrada;volume;preco;lucro;motivo;magic\n");
   const int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
   {
      const ulong t = HistoryDealGetTicket(i);
      if(t == 0) continue;
      const ENUM_DEAL_TYPE tp = (ENUM_DEAL_TYPE)HistoryDealGetInteger(t, DEAL_TYPE);
      if(tp != DEAL_TYPE_BUY && tp != DEAL_TYPE_SELL) continue;
      const ENUM_DEAL_ENTRY en = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(t, DEAL_ENTRY);
      FileWriteString(h, StringFormat("%s;%I64u;%s;%s;%.2f;%.5f;%.2f;%s;%I64d\n",
         TimeToString((datetime)HistoryDealGetInteger(t, DEAL_TIME), TIME_DATE | TIME_SECONDS), t,
         tp == DEAL_TYPE_BUY ? "BUY" : "SELL",
         en == DEAL_ENTRY_IN ? "IN" : (en == DEAL_ENTRY_OUT ? "OUT" : (en == DEAL_ENTRY_INOUT ? "INOUT" : "OUT_BY")),
         HistoryDealGetDouble(t, DEAL_VOLUME), HistoryDealGetDouble(t, DEAL_PRICE), HistoryDealGetDouble(t, DEAL_PROFIT),
         EnumToString((ENUM_DEAL_REASON)HistoryDealGetInteger(t, DEAL_REASON)), HistoryDealGetInteger(t, DEAL_MAGIC)));
   }
   FileClose(h);
}

double OnTester()
{
   const string expert = MQLInfoString(MQL_PROGRAM_NAME);
   string j = "{";
   j += StringFormat("\"expert\":\"%s\",", expert);
   j += StringFormat("\"symbol\":\"%s\",\"period\":\"%s\",", _Symbol, EnumToString((ENUM_TIMEFRAMES)_Period));
   j += StringFormat("\"trades\":%d,", (int)TesterStatistics(STAT_TRADES));
   j += StringFormat("\"deals\":%d,", (int)TesterStatistics(STAT_DEALS));
   j += StringFormat("\"profitTrades\":%d,\"lossTrades\":%d,", (int)TesterStatistics(STAT_PROFIT_TRADES), (int)TesterStatistics(STAT_LOSS_TRADES));
   j += StringFormat("\"longTrades\":%d,\"shortTrades\":%d,", (int)TesterStatistics(STAT_LONG_TRADES), (int)TesterStatistics(STAT_SHORT_TRADES));
   j += StringFormat("\"initialDeposit\":%s,", BfNumeroJson(TesterStatistics(STAT_INITIAL_DEPOSIT)));
   j += StringFormat("\"netProfit\":%s,", BfNumeroJson(TesterStatistics(STAT_PROFIT)));
   j += StringFormat("\"grossProfit\":%s,\"grossLoss\":%s,", BfNumeroJson(TesterStatistics(STAT_GROSS_PROFIT)), BfNumeroJson(TesterStatistics(STAT_GROSS_LOSS)));
   j += StringFormat("\"profitFactor\":%s,", BfNumeroJson(TesterStatistics(STAT_PROFIT_FACTOR)));
   j += StringFormat("\"expectedPayoff\":%s,", BfNumeroJson(TesterStatistics(STAT_EXPECTED_PAYOFF)));
   j += StringFormat("\"recoveryFactor\":%s,\"sharpe\":%s,", BfNumeroJson(TesterStatistics(STAT_RECOVERY_FACTOR)), BfNumeroJson(TesterStatistics(STAT_SHARPE_RATIO)));
   j += StringFormat("\"balanceDD\":%s,\"balanceDDPct\":%s,", BfNumeroJson(TesterStatistics(STAT_BALANCE_DD)), BfNumeroJson(TesterStatistics(STAT_BALANCE_DDREL_PERCENT)));
   j += StringFormat("\"equityDD\":%s,\"equityDDPct\":%s", BfNumeroJson(TesterStatistics(STAT_EQUITY_DD)), BfNumeroJson(TesterStatistics(STAT_EQUITY_DDREL_PERCENT)));
   j += "}";

   FolderCreate("bifrost_tester", FILE_COMMON);
   const int h = FileOpen("bifrost_tester\\" + expert + ".json", FILE_WRITE | FILE_BIN | FILE_COMMON);
   if(h != INVALID_HANDLE)
   {
      uchar b[];
      const int n = StringToCharArray(j, b, 0, WHOLE_ARRAY, CP_UTF8);
      FileWriteArray(h, b, 0, n > 0 ? n - 1 : 0);
      FileClose(h);
   }
   else
      PrintFormat("BfTesterExport: não foi possível gravar o JSON (erro %d)", GetLastError());
   BfExportarNegociacoes(expert);
   return TesterStatistics(STAT_PROFIT);
}

#endif // BF_TESTER_EXPORT
#endif // BF_TESTER_EXPORT_MQH
