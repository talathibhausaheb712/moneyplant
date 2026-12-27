//+------------------------------------------------------------------+
//| पैशाचं झाड (मनी प्लांट) : शिकण्यासाठी डेमो अल्गो                 |
//| हा अल्गो फक्त DEMO खात्यावर चालतो. खऱ्या खात्यावर सुरूच होत नाही. |
//+------------------------------------------------------------------+
#property version     "1.00"
#property description "Paishacha Zad (Money Plant) - learning EA, DEMO accounts only"
#include <Trade\Trade.mqh>

input string StrategyName = "WMA EMA StochRSI";                      // Strategy name
input string LongRules    = "C gt SMA:200 0;WMA:14 xa EMA:14 0;STK:14 lt N:20 4";  // Buy rules
input string ShortRules   = "C lt SMA:200 0;WMA:14 xb EMA:14 0;STK:14 gt N:80 4";  // Sell rules
input double StopATR      = 1.5;      // Stop loss (x ATR 14)
input double TargetR      = 2.0;      // Target (x risk, 0 = none)
input int    MaxBars      = 96;       // Close after this many candles
input double RiskPercent  = 0.5;      // Risk per trade (% of balance)
input double DailyLoss    = 2.0;      // Daily loss limit (%)
input int    MaxTrades    = 5;        // Max trades per day
input double MaxSpreadPct = 0.03;     // Skip if spread is above this % of price
input bool   Paused       = false;    // true = no new trades
input long   Magic        = 270126;   // Different number for every chart

#define BARS_NEEDED 1000
CTrade   trade;
datetime lastBar = 0;
double   gO[], gH[], gL[], gC[];
string   note = "";

//--- फक्त डेमो खाते (किंवा MT5 मधील जुन्या भावांची चाचणी)
bool DemoOnly()
  {
   if(MQLInfoInteger(MQL_TESTER) != 0)
      return(true);
   return(AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO);
  }

//--- इंडिकेटर : जुनी मेणबत्ती 0, नवीन शेवटी
void Blank(double &r[], int n)
  {
   ArrayResize(r, n);
   ArrayInitialize(r, EMPTY_VALUE);
  }

void Sma(const double &c[], int n, double &r[])
  {
   int t = ArraySize(c);
   Blank(r, t);
   double s = 0;
   for(int i = 0; i < t; i++)
     {
      s += c[i];
      if(i >= n) s -= c[i - n];
      if(i >= n - 1) r[i] = s / n;
     }
  }

void Ema(const double &c[], int n, double &r[])
  {
   int t = ArraySize(c);
   Blank(r, t);
   double k = 2.0 / (n + 1), e = c[0];
   for(int i = 0; i < t; i++)
     {
      e += k * (c[i] - e);
      if(i >= n - 1) r[i] = e;
     }
  }

void Wma(const double &c[], int n, double &r[])
  {
   int t = ArraySize(c);
   Blank(r, t);
   double d = n * (n + 1) / 2.0;
   for(int i = n - 1; i < t; i++)
     {
      double s = 0;
      for(int j = 0; j < n; j++) s += c[i - j] * (n - j);
      r[i] = s / d;
     }
  }

void Rsi(const double &c[], int n, double &r[])
  {
   int t = ArraySize(c);
   Blank(r, t);
   double u = 0, d = 0;
   for(int i = 1; i < t; i++)
     {
      double x = c[i] - c[i - 1];
      double a = (x > 0) ? x : 0.0;
      double b = (x < 0) ? -x : 0.0;
      if(i <= n) { u += a / n; d += b / n; }
      else       { u += (a - u) / n; d += (b - d) / n; }
      if(i >= n) r[i] = (u + d > 0) ? 100.0 * u / (u + d) : 50.0;
     }
  }

void StochRsi(const double &c[], int n, double &r[])
  {
   int t = ArraySize(c);
   double q[], k[];
   Rsi(c, n, q);
   Blank(k, t);
   Blank(r, t);
   for(int i = 2 * n - 1; i < t; i++)
     {
      double h = q[i], l = q[i];
      for(int j = 1; j < n; j++) { h = MathMax(h, q[i - j]); l = MathMin(l, q[i - j]); }
      k[i] = (h > l) ? 100.0 * (q[i] - l) / (h - l) : 50.0;
      if(i >= 2 * n + 1) r[i] = (k[i] + k[i - 1] + k[i - 2]) / 3.0;
     }
  }

//--- मागील n मेणबत्त्यांचा उच्चांक (side 1) किंवा नीचांक (side -1), चालू सोडून
void Extreme(const double &a[], int n, int side, double &r[])
  {
   int t = ArraySize(a);
   Blank(r, t);
   for(int i = n; i < t; i++)
     {
      double m = a[i - 1];
      for(int j = 2; j <= n; j++) m = (side > 0) ? MathMax(m, a[i - j]) : MathMin(m, a[i - j]);
      r[i] = m;
     }
  }

void Bands(const double &c[], int n, int side, double &r[])
  {
   int t = ArraySize(c);
   double m[];
   Sma(c, n, m);
   Blank(r, t);
   for(int i = n - 1; i < t; i++)
     {
      double v = 0;
      for(int j = 0; j < n; j++) v += (c[i - j] - m[i]) * (c[i - j] - m[i]);
      r[i] = m[i] + side * 2.0 * MathSqrt(v / n);
     }
  }

double LastAtr(int n)
  {
   double a = 0;
   int t = ArraySize(gC);
   for(int i = 1; i < t; i++)
     {
      double x = MathMax(gH[i] - gL[i], MathMax(MathAbs(gH[i] - gC[i - 1]), MathAbs(gL[i] - gC[i - 1])));
      if(i <= n) a += x / n;
      else       a += (x - a) / n;
     }
   return(a);
  }

//--- "SMA:200" सारखा शब्द वाचणे
bool Operand(string s, double &r[])
  {
   string p[];
   int k = StringSplit(s, ':', p);
   if(k < 1) return(false);
   string t = p[0];
   if(t == "C") { ArrayCopy(r, gC); return(true); }
   if(k < 2) return(false);
   double v = StringToDouble(p[1]);
   int n = (int)v;
   if(t == "N") { ArrayResize(r, ArraySize(gC)); ArrayInitialize(r, v); return(true); }
   if(n < 2 || n > 500) return(false);
   if(t == "SMA") { Sma(gC, n, r); return(true); }
   if(t == "EMA") { Ema(gC, n, r); return(true); }
   if(t == "WMA") { Wma(gC, n, r); return(true); }
   if(t == "RSI") { Rsi(gC, n, r); return(true); }
   if(t == "STK") { StochRsi(gC, n, r); return(true); }
   if(t == "HH")  { Extreme(gH, n, 1, r); return(true); }
   if(t == "LL")  { Extreme(gL, n, -1, r); return(true); }
   if(t == "BBU") { Bands(gC, n, 1, r); return(true); }
   if(t == "BBL") { Bands(gC, n, -1, r); return(true); }
   return(false);
  }

//--- सर्व अटी पूर्ण = 1, नाही = 0, नियम चुकीचा = -1
int Check(string rules)
  {
   if(StringLen(rules) == 0) return(0);
   string one[];
   int cnt = StringSplit(rules, ';', one);
   int last = ArraySize(gC) - 1;
   int all = 1;
   for(int q = 0; q < cnt; q++)
     {
      string w[];
      if(StringSplit(one[q], ' ', w) != 4) return(-1);
      double a[], b[];
      if(!Operand(w[0], a) || !Operand(w[2], b)) return(-1);
      string op = w[1];
      if(op != "gt" && op != "lt" && op != "xa" && op != "xb") return(-1);
      int back = (int)StringToInteger(w[3]);
      bool ok = false;
      for(int i = last; i >= last - back && i > 0; i--)
        {
         if(a[i] == EMPTY_VALUE || b[i] == EMPTY_VALUE) break;
         if(op == "gt" && a[i] > b[i]) ok = true;
         if(op == "lt" && a[i] < b[i]) ok = true;
         if(op == "xa" || op == "xb")
           {
            if(a[i - 1] == EMPTY_VALUE || b[i - 1] == EMPTY_VALUE) break;
            if(op == "xa" && a[i] > b[i] && a[i - 1] <= b[i - 1]) ok = true;
            if(op == "xb" && a[i] < b[i] && a[i - 1] >= b[i - 1]) ok = true;
           }
         if(ok) break;
        }
      if(!ok) all = 0;
     }
   return(all);
  }

bool LoadBars()
  {
   MqlRates r[];
   ArraySetAsSeries(r, false);
   int n = CopyRates(_Symbol, _Period, 1, BARS_NEEDED, r);   // 1 = फक्त बंद झालेल्या मेणबत्त्या
   if(n < 520) { note = "Not enough candles yet"; return(false); }
   ArrayResize(gO, n); ArrayResize(gH, n); ArrayResize(gL, n); ArrayResize(gC, n);
   for(int i = 0; i < n; i++) { gO[i] = r[i].open; gH[i] = r[i].high; gL[i] = r[i].low; gC[i] = r[i].close; }
   return(true);
  }

//--- या अल्गोचा चालू ट्रेड
ulong MyPosition()
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == Magic)
         return(t);
     }
   return(0);
  }

//--- आजचे ट्रेड व आजचा नफा/तोटा
void Today(int &count, double &pl)
  {
   count = 0;
   pl = 0;
   datetime now = TimeCurrent();
   datetime day = now - now % 86400;
   if(!HistorySelect(day, now + 60)) { count = MaxTrades; return; }
   for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
     {
      ulong d = HistoryDealGetTicket(i);
      if(d == 0 || HistoryDealGetInteger(d, DEAL_MAGIC) != Magic || HistoryDealGetString(d, DEAL_SYMBOL) != _Symbol) continue;
      if(HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN) count++;
      pl += HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_COMMISSION) + HistoryDealGetDouble(d, DEAL_SWAP);
     }
  }

//--- ठरलेल्या जोखमीवरून लॉट. किमान लॉटही जास्त जोखमीचा असेल तर 0
double Lots(double stop)
  {
   double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   double ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double mn = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double mx = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double st = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(tv <= 0 || ts <= 0 || st <= 0 || stop <= 0) return(0);
   double risk = AccountInfoDouble(ACCOUNT_BALANCE) * MathMin(RiskPercent, 2.0) / 100.0;
   double v = MathFloor(risk / (stop / ts * tv) / st + 0.0000001) * st;
   if(v < mn) return(0);
   return(NormalizeDouble(MathMin(v, mx), 8));
  }

void OpenTrade(int side, double atr)
  {
   if(!DemoOnly()) return;
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK), bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(ask <= 0 || bid <= 0) return;
   if((ask - bid) / bid * 100.0 > MaxSpreadPct) { note = "Skipped: spread too high"; return; }
   double p = (side > 0) ? ask : bid;
   double stop = StopATR * atr;
   double gap = (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point;
   if(stop <= gap) { note = "Skipped: stop too close"; return; }
   double v = Lots(stop);
   if(v <= 0) { note = "Skipped: minimum lot is above your risk"; return; }
   double sl = NormalizeDouble(p - side * stop, _Digits);
   double tp = (TargetR > 0) ? NormalizeDouble(p + side * TargetR * stop, _Digits) : 0.0;
   bool ok = (side > 0) ? trade.Buy(v, _Symbol, p, sl, tp, "PZ demo") : trade.Sell(v, _Symbol, p, sl, tp, "PZ demo");
   note = ok ? ((side > 0) ? "Bought" : "Sold") : "Order failed: " + trade.ResultRetcodeDescription();
  }

void Show()
  {
   int n; double pl;
   Today(n, pl);
   Comment("Paishacha Zad  |  DEMO only\n", StrategyName, "\nToday: ", IntegerToString(n), " trades, ", DoubleToString(pl, 2), " ", AccountInfoString(ACCOUNT_CURRENCY), "\n", (Paused ? "Paused" : note));
  }

int OnInit()
  {
   if(!DemoOnly())
     {
      Alert("Paishacha Zad: this is a REAL account. The EA works only on a DEMO account.");
      return(INIT_FAILED);
     }
   if(StringFind(_Symbol, "GOLD") < 0 && StringFind(_Symbol, "XAU") < 0)
     {
      Alert("Paishacha Zad: open a GOLD chart first.");
      return(INIT_FAILED);
     }
   if(StopATR < 0.2 || TargetR < 0 || MaxBars < 1 || RiskPercent <= 0 || RiskPercent > 2 || DailyLoss <= 0 || DailyLoss > 10 || MaxTrades < 1)
     {
      Alert("Paishacha Zad: check inputs. Risk must be 0-2%, daily loss 0-10%.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   trade.SetExpertMagicNumber(Magic);
   trade.SetTypeFillingBySymbol(_Symbol);
   trade.SetDeviationInPoints(50);
   lastBar = iTime(_Symbol, _Period, 0);      // सुरू केल्यावर पुढच्या मेणबत्तीपासून
   note = "Waiting for the next candle";
   Show();
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason) { Comment(""); }

void OnTick()
  {
   datetime t = iTime(_Symbol, _Period, 0);
   if(t == 0 || t == lastBar) return;
   if(!DemoOnly()) { ExpertRemove(); return; }
   lastBar = t;

   ulong pos = MyPosition();
   if(pos > 0)
     {
      if(PositionSelectByTicket(pos) && iBarShift(_Symbol, _Period, (datetime)PositionGetInteger(POSITION_TIME)) >= MaxBars)
         note = trade.PositionClose(pos) ? "Closed: time over" : "Close failed: " + trade.ResultRetcodeDescription();
      else
         note = "Trade is open";
      Show();
      return;
     }
   if(Paused || !LoadBars()) { Show(); return; }

   int n; double pl;
   Today(n, pl);
   if(n >= MaxTrades) { note = "Daily trade limit reached"; Show(); return; }
   double startBal = AccountInfoDouble(ACCOUNT_BALANCE) - pl;
   if(pl <= -startBal * DailyLoss / 100.0) { note = "Daily loss limit reached"; Show(); return; }

   int L = Check(LongRules), S = Check(ShortRules);
   note = "Waiting for a signal";
   if(L < 0 || S < 0) note = "Rule text is wrong. Load the .set file again.";
   else
     {
      double atr = LastAtr(14);
      if(L == 1 && S == 0) OpenTrade(1, atr);
      if(S == 1 && L == 0) OpenTrade(-1, atr);
     }
   Show();
  }
//+------------------------------------------------------------------+
