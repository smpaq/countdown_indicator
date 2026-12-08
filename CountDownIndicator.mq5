//+------------------------------------------------------------------+
//|                                           CountDownIndicator.mq5 |
//|                                                                  |
//| Candle-close countdown for intraday charts.                      |
//| Displays the remaining time until the current candle closes as a |
//| single right-aligned label in the top-right corner of the chart. |
//| Intentionally shows nothing on D1/W1/MN1 and higher timeframes.  |
//+------------------------------------------------------------------+
#property version   "1.01"
#property description "Candle-close countdown for intraday timeframes."
#property indicator_chart_window
#property indicator_buffers 0
#property indicator_plots   0

//--- stable object name (part of the documented behavior)
#define CC_LABEL_NAME "CC_Countdown_Label"
//--- monospaced font so digit widths do not jitter
#define CC_FONT_NAME  "Consolas"

//--- last display bucket written to the label; -1 forces the next update
int g_lastBucket = -1;

//--- font size choices; the numeric values are point sizes
enum ENUM_CC_FONT_SIZE
  {
   Small  = 8,    // Small
   Medium = 10,   // Medium
   Large  = 14,   // Large
   XL     = 18    // XL
  };

//--- text color choices; a plain enum renders as a drop-down list in the
//--- Inputs tab, so it stays editable everywhere (a native color input
//--- opens a palette dialog that is unavailable on some setups)
enum ENUM_CC_TEXT_COLOR
  {
   CC_Black      = clrBlack,      // Black
   CC_White      = clrWhite,      // White
   CC_Silver     = clrSilver,     // Silver
   CC_Gray       = clrGray,       // Gray
   CC_DarkGray   = clrDarkGray,   // Dark Gray
   CC_Red        = clrRed,        // Red
   CC_Green      = clrGreen,      // Green
   CC_Blue       = clrBlue,       // Blue
   CC_Orange     = clrOrange,     // Orange
   CC_Yellow     = clrYellow,     // Yellow
   CC_Maroon     = clrMaroon,     // Maroon
   CC_Navy       = clrNavy,       // Navy
   CC_Teal       = clrTeal,       // Teal
   CC_Purple     = clrPurple,     // Purple
   CC_Magenta    = clrMagenta     // Magenta
  };

//--- the only two inputs
input ENUM_CC_FONT_SIZE  InpFontSize  = Medium;     // Font size
input ENUM_CC_TEXT_COLOR InpTextColor = CC_Black;   // Text color

//+------------------------------------------------------------------+
//| Intraday timeframes are strictly shorter than one day.           |
//+------------------------------------------------------------------+
bool IsIntraday()
  {
   return (PeriodSeconds(_Period) < 86400);
  }

//+------------------------------------------------------------------+
//| Format a clamped remaining time as a short countdown string.     |
//| Pure helper: integer in, string out.                             |
//+------------------------------------------------------------------+
string FormatRemaining(const int remaining)
  {
   if(remaining <= 0)
      return "0s";

   if(remaining < 60)
      return StringFormat("%ds", remaining);

   if(remaining < 3600)
      return StringFormat("%dm %02ds", remaining / 60, remaining % 60);

   return StringFormat("%dh %02dm", remaining / 3600, (remaining % 3600) / 60);
  }

//+------------------------------------------------------------------+
//| Map remaining seconds to the granularity of the label text.      |
//| Above one hour only whole minutes are shown, so the text can     |
//| change at most once per minute; otherwise it changes per second. |
//+------------------------------------------------------------------+
int DisplayBucket(const int remaining)
  {
   //--- offset the minute buckets so they cannot collide with the
   //--- second-valued buckets used below one hour (0..3599)
   return (remaining >= 3600) ? 3600 + remaining / 60 : remaining;
  }

//+------------------------------------------------------------------+
//| Compute the clamped number of seconds until the current candle   |
//| closes. Returns false when no valid bar history is available.    |
//+------------------------------------------------------------------+
bool ComputeRemaining(int &remaining)
  {
   long barOpen    = (long)iTime(_Symbol, _Period, 0);
   int  periodSecs = PeriodSeconds(_Period);

   if(barOpen <= 0 || periodSecs <= 0)
      return false;

   long target = barOpen + (long)periodSecs;
   int  value  = (int)(target - (long)TimeCurrent());

   //--- never show negative time or more than one period
   if(value < 0)
      value = 0;
   if(value > periodSecs)
      value = periodSecs;

   remaining = value;
   return true;
  }

//+------------------------------------------------------------------+
//| Apply every presentation property to the label object.           |
//+------------------------------------------------------------------+
void ApplyLabelProperties()
  {
   ObjectSetInteger(0, CC_LABEL_NAME, OBJPROP_CORNER,     CORNER_RIGHT_UPPER);
   ObjectSetInteger(0, CC_LABEL_NAME, OBJPROP_ANCHOR,     ANCHOR_RIGHT_UPPER);
   ObjectSetInteger(0, CC_LABEL_NAME, OBJPROP_XDISTANCE,  10);
   ObjectSetInteger(0, CC_LABEL_NAME, OBJPROP_YDISTANCE,  20);
   ObjectSetInteger(0, CC_LABEL_NAME, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, CC_LABEL_NAME, OBJPROP_SELECTED,   false);
   ObjectSetInteger(0, CC_LABEL_NAME, OBJPROP_BACK,       false);
   ObjectSetInteger(0, CC_LABEL_NAME, OBJPROP_HIDDEN,     false);
   ObjectSetInteger(0, CC_LABEL_NAME, OBJPROP_COLOR,      (color)InpTextColor);
   ObjectSetInteger(0, CC_LABEL_NAME, OBJPROP_FONTSIZE,   (long)InpFontSize);
   ObjectSetString(0, CC_LABEL_NAME, OBJPROP_FONT,        CC_FONT_NAME);
  }

//+------------------------------------------------------------------+
//| Delete the label object if it is present.                        |
//+------------------------------------------------------------------+
void DeleteLabel()
  {
   if(ObjectFind(0, CC_LABEL_NAME) >= 0)
     {
      ObjectDelete(0, CC_LABEL_NAME);
      ChartRedraw();
     }
  }

//+------------------------------------------------------------------+
//| Write the label text only when it actually changes.              |
//+------------------------------------------------------------------+
void SetLabelText(const string text)
  {
   if(ObjectGetString(0, CC_LABEL_NAME, OBJPROP_TEXT) != text)
      ObjectSetString(0, CC_LABEL_NAME, OBJPROP_TEXT, text);
  }

//+------------------------------------------------------------------+
//| Initialization: create and render the label on intraday charts.  |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_lastBucket = -1;

   if(!IsIntraday())
     {
      DeleteLabel();
      return INIT_SUCCEEDED;
     }

   int remaining = 0;
   if(!ComputeRemaining(remaining))
      return INIT_SUCCEEDED;

   if(ObjectFind(0, CC_LABEL_NAME) < 0)
     {
      if(!ObjectCreate(0, CC_LABEL_NAME, OBJ_LABEL, 0, 0, 0))
         return INIT_FAILED;
     }

   //--- (re)apply all properties on attach, timeframe/symbol change,
   //--- template change, or input change
   ApplyLabelProperties();
   SetLabelText(FormatRemaining(remaining));
   g_lastBucket = DisplayBucket(remaining);
   ChartRedraw();

   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
//| Tick-driven update (standard MQL5 OnCalculate signature).        |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
  {
   if(!IsIntraday())
     {
      DeleteLabel();
      return rates_total;
     }

   int remaining = 0;
   if(!ComputeRemaining(remaining))
      return rates_total;

   //--- recreate the label if it was removed manually while attached
   bool created = false;
   if(ObjectFind(0, CC_LABEL_NAME) < 0)
     {
      if(!ObjectCreate(0, CC_LABEL_NAME, OBJ_LABEL, 0, 0, 0))
         return rates_total;
      ApplyLabelProperties();
      g_lastBucket = -1;
      created = true;
     }

   //--- only write the label when the displayed value can change
   int bucket = DisplayBucket(remaining);
   if(bucket != g_lastBucket)
     {
      SetLabelText(FormatRemaining(remaining));
      g_lastBucket = bucket;
     }

   //--- the terminal redraws on quote arrival, so only redraw after
   //--- creation/property changes
   if(created)
      ChartRedraw();

   return rates_total;
  }

//+------------------------------------------------------------------+
//| Deinitialization: remove the label for every reason.             |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   DeleteLabel();
  }
//+------------------------------------------------------------------+
