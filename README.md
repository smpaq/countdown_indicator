# CountDownIndicator

A small MetaTrader 5 custom indicator that shows how much time remains until the current candle
closes. It renders a single right-aligned label in the top-right corner of the chart and updates on
every incoming tick. It works on intraday timeframes only (M1-M30, H1-H12, and the intermediate
periods); D1/W1/MN1 charts show no label.

## Installation

1. In MetaTrader 5, open **File > Open Data Folder** and go to `MQL5/Indicators/`.
2. Copy or symlink `CountDownIndicator.mq5` into that folder. From the repository root:

   ```sh
   cp CountDownIndicator.mq5 "<MT5 data folder>/MQL5/Indicators/"
   # or
   ln -s "$PWD/CountDownIndicator.mq5" "<MT5 data folder>/MQL5/Indicators/CountDownIndicator.mq5"
   ```

3. Open MetaEditor (F4), open the file under **Indicators**, and press **F7** to compile. The
   Errors tab should report no errors.
4. In MetaTrader 5, open the **Navigator** (Ctrl+N), expand **Indicators > Custom**, and drag
   `CountDownIndicator` onto a chart (or double-click it). If it is not listed, right-click the
   Navigator and choose **Refresh**.

No DLLs or external data files are required; the `.mq5` source is self-contained.

## Usage

Attach the indicator to any intraday chart. The label appears 10 px from the right edge and 20 px
from the top and counts down to the candle close:

| Remaining | Display |
|---|---|
| 0 seconds | `0s` |
| 1-59 seconds | `37s` |
| 1-59 minutes | `4m 07s` |
| 1 hour or more | `1h 02m` |

The minor unit is always two digits; the major unit is not padded. There is no prefix or suffix.

### Inputs

| Input | Default | Values |
|---|---|---|
| **Font size** | `Medium` | `Small` (8 pt), `Medium` (10 pt), `Large` (14 pt), `XL` (18 pt) |
| **Text color** | `Black` | `Black`, `White`, `Silver`, `Gray`, `Dark Gray`, `Red`, `Green`, `Blue`, `Orange`, `Yellow`, `Maroon`, `Navy`, `Teal`, `Purple`, `Magenta` |

Both inputs take effect when the indicator is (re)initialized, which MT5 performs when you apply
changed inputs.

Both inputs are plain drop-down lists on the **Inputs** tab: open the indicator's properties with
**Ctrl+I**, twice-click `CountDownIndicator` (or right-click it and choose **Properties**), then pick
a value. The **Colors** tab does not control this label: it only lists plot colors, and this
indicator has no plots.

### Behavior and caveats

- **Tick-driven, no timer.** The remaining time is evaluated on every tick and on candle rollover,
  but the label is only written when the visible value changes (per second, or per minute above one
  hour). If no ticks arrive (session break, weekend, holiday), the label keeps its last value, which
  may be greater than zero. It resumes automatically when ticks return.
- **D1/W1/MN1 and higher:** no label is created; any existing label is removed. Switching back to
  an intraday timeframe recreates it.
- **Fixed-period target.** The target is simply the current bar's open time plus the chart period.
  Real session schedules, holidays, and shortened trading days are ignored.
- **Late ticks** past the target are clamped to `0s`; the label never shows negative time.
- **Deleting the label** through the object list (Ctrl+B) is temporary: the object is named
  `CC_Countdown_Label` and is recreated on the next tick while the indicator is attached. Remove the
  indicator itself to delete it permanently.
- **Multiple instances** on the same chart share the same object name and are not supported.
