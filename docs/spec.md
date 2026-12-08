# Candle Close Countdown — Stage 1 Specification

**Status:** Ready for implementation
**Platform:** MetaTrader 5 / MQL5
**Deliverables:** `CountDownIndicator.mq5` (indicator source) and `README.md` (installation/usage doc,
written by the implementer)
**Scope:** Intraday timeframes only (M1–H12)

---

## 1. Summary

A lightweight MT5 indicator that displays the remaining time until the current candle closes on
intraday charts, as a single text label in the top-right corner of the chart.

The label is tick-driven: it updates on every incoming tick and holds its last value when no ticks
arrive. Daily and higher timeframes are out of scope; on those charts the indicator shows nothing.

---

## 2. Deliverables

The implementer produces two files at the repository root:

| Item | Path | Written by |
|---|---|---|
| Indicator source | `CountDownIndicator.mq5` | Implementer |
| Installation and usage doc | `README.md` | Implementer |

- `CountDownIndicator.mq5` is the only code file: a single self-contained `.mq5` with no DLLs, no
  external data files, no required standard-library includes, and no `/src` directory.
- No compiled artifact (`.ex5`) is produced, built, or committed.
- The implementer writes `README.md` and must include installation and activation instructions:
  copying or symlinking `CountDownIndicator.mq5` into `<MT5 data folder>/MQL5/Indicators/`,
  compiling it in MetaEditor, and attaching it to an intraday chart. It should also describe the two
  inputs (font size, text color) and the no-label behavior on D1/W1/MN1 charts.
- The implementer does not install, symlink, or compile the indicator; the user performs those steps
  by following `README.md`.
- Keep the object-name constant and input names stable; they are part of the behavior.

---

## 3. Definitions

- **Server time** — broker time used for bar timestamps. `TimeCurrent()` and `iTime()` are
  server-time based. Local PC time (`TimeLocal()`) must never be used.
- **Intraday period** — any standard MT5 timeframe where `PeriodSeconds(period) < 86400`:
  M1–M30, H1–H12, and the intermediate periods (M2, M3, H2, H3, H6, H8, etc.).
- **Target** — the server time at which the current candle closes.
- **Remaining** — integer seconds from the latest tick to the target, clamped to
  `[0, periodSeconds]`.

---

## 4. Functional requirements

### FR-1 — Timeframe gate

- If `PeriodSeconds(_Period) < 86400`: show the label.
- Otherwise (D1/W1/MN1 or any period ≥ 86400 s): no label. Do not create the object; if it exists,
  delete it.
- `_Period` is the chart timeframe; `PERIOD_CURRENT` resolves to it.

### FR-2 — Target computation

- Read the current bar's open time: `barOpen = iTime(_Symbol, _Period, 0)`.
- `periodSecs = PeriodSeconds(_Period)`.
- `target = barOpen + periodSecs`.
- Do not consult session schedules, holidays, or symbol metadata.

### FR-3 — Remaining computation

- On each update: `remaining = target - TimeCurrent()`.
- Clamp: `remaining = MathMax(0, MathMin(remaining, periodSecs))`.
- `TimeCurrent()` is the server time of the latest tick, so `remaining` is an integer number of
  seconds. The "round up" requirement is therefore satisfied naturally: the label reads `1s`
  during the final second and `0s` at or after the target.
- The bar open is re-read on every update, so when a new candle appears the target moves forward and
  the countdown resets automatically. No rollover state, no bar-count tracking.

### FR-4 — Update model

- Update inside `OnCalculate` on every call (i.e., every incoming tick / bar update).
- The remaining time is evaluated on every tick, but the label object and its formatter are only
  written when the displayed value can change: once per second below one hour, once per minute at
  one hour and above (the text shows only whole minutes there).
- No `EventSetTimer`, no `OnTick`, no `OnTimer`, no chart-event handlers.
- If no ticks arrive, leave the displayed text unchanged. This is the intended pause during session
  breaks, weekends, and holidays.
- Render once from `OnInit` so the label is correct immediately after attach, timeframe change, or
  symbol change.

### FR-5 — Text formatting

Given clamped integer `remaining`:

| Condition | Format | Example |
|---|---|---|
| `remaining <= 0` | `0s` | `0s` |
| `1 <= remaining < 60` | `<n>s` | `37s` |
| `60 <= remaining < 3600` | `<m>m <ss>s` | `4m 07s` |
| `remaining >= 3600` | `<h>h <mm>m` | `3h 05m` |

- The minor unit is zero-padded to two digits; the major unit is not padded.
- Under one minute there is no leading zero: `7s`, not `07s`.
- No prefix, suffix, timeframe name, or units other than `s`, `m`, `h`.
- Maximum for intraday is H12: `12h 00m` at the very start of an H12 candle.

Reference cases:

| remaining | text |
|---|---|
| 0 | `0s` |
| 1 | `1s` |
| 7 | `7s` |
| 59 | `59s` |
| 60 | `1m 00s` |
| 67 | `1m 07s` |
| 252 | `4m 12s` |
| 3599 | `59m 59s` |
| 3600 | `1h 00m` |
| 3725 | `1h 02m` |
| 43200 | `12h 00m` |

### FR-6 — Presentation

- One `OBJ_LABEL` in the main chart window (subwindow 0).
- Fixed object name, e.g. `"CC_Countdown_Label"`. The name is stable so the object is reused, not
  duplicated.
- Top-right corner, right-aligned:
  - `OBJPROP_CORNER = CORNER_RIGHT_UPPER`
  - `OBJPROP_ANCHOR = ANCHOR_RIGHT_UPPER` (verified: `OBJ_LABEL` supports
    `OBJPROP_ANCHOR` with `ENUM_ANCHOR_POINT`)
  - Right margin: 10 px from the chart's right edge.
  - Top margin: 20 px from the chart's top edge.
  - Consequence: the text's right edge is fixed; the string grows leftward as its width changes.
- Non-interactive: `OBJPROP_SELECTABLE = false`, `OBJPROP_SELECTED = false`,
  `OBJPROP_BACK = false` (drawn in the foreground).
- Visible in the object list: `OBJPROP_HIDDEN = false`, so the user can inspect and delete the
  label manually. It remains non-selectable on the chart itself. Removing the indicator is done via
  the terminal's Indicators list and is independent of this property; deleting only the object is
  temporary because `OnCalculate` recreates it while the indicator is attached (see FR-8).
- Font: monospaced so digit widths do not jitter. Use `Consolas`; `Courier New` is an acceptable
  portable fallback.
- The terminal redraws on each new quote, so an explicit `ChartRedraw()` is only needed after
  creating the object or changing its properties — not on every text update.

### FR-7 — Inputs

| Input | Type | Default | Values |
|---|---|---|---|
| Font size | `enum` | `Medium` | `Small` = 8 pt, `Medium` = 10 pt, `Large` = 14 pt, `XL` = 18 pt |
| Text color | `enum` | `Black` | `Black`, `White`, `Silver`, `Gray`, `Dark Gray`, `Red`, `Green`, `Blue`, `Orange`, `Yellow`, `Maroon`, `Navy`, `Teal`, `Purple`, `Magenta` |

- Only these two inputs. No corner, offset, font, prefix, alert, or timeframe inputs.
- Input labels should be human-readable (`"Font size"`, `"Text color"`).
- Both inputs use drop-down lists so they stay editable in every environment; a native `color`
  input opens an external palette dialog that may not be available.

### FR-8 — Lifecycle

- `OnInit`:
  - If intraday: create the label if missing, (re)apply all properties, render the current value,
    call `ChartRedraw`.
  - If not intraday: delete the label if it exists; return `INIT_SUCCEEDED`.
- `OnCalculate`:
  - If not intraday: delete the label if it exists; return `rates_total`.
  - If intraday: recreate the label if it was removed (e.g., deleted manually from the object list),
    then compute and, if the text changed, update `OBJPROP_TEXT`. Removing the indicator itself is
    handled by `OnDeinit` and is not undone.
- `OnDeinit`:
  - Delete the label for every reason (indicator removed, timeframe change, symbol change, template
    change, terminal shutdown).
- MT5 reinitializes indicators on timeframe/symbol change, so switching H1→D1 removes the label and
  D1→H1 recreates it with no extra handlers.

---

## 5. Edge cases and accepted limitations

- **No ticks / session break / weekend / holiday:** the label freezes at its last value, which may
  be greater than zero. Accepted.
- **Fixed period vs. real session:** the target ignores actual session length (e.g., a 23-hour
  futures day). The final stretch may be off by the break. Accepted for stage 1.
- **Late tick past the target:** clamped to `0s`; it never displays negative time.
- **Server clock behind bar open:** clamped to `periodSecs`; it never displays more than one period.
- **Sparse ticks:** the text jumps between updates. Accepted.
- **D1/W1/MN1 chart:** no object at all.
- **No valid history:** if `barOpen` is 0 or `periodSecs` is 0, skip rendering and leave the label
  absent/unchanged rather than showing nonsense.
- **Multiple instances on the same chart:** unsupported; instances share the same object name.
- **Indicator removed:** the object is deleted in `OnDeinit`; no leftover object and no template
  residue.

---

## 6. Acceptance tests

1. Attach to an H1 chart: a label appears in the top-right within 10 px of the right edge and 20 px
   of the top; text looks like `59m 58s` or similar and decreases on ticks.
2. On candle rollover: text jumps back to approximately the full period (e.g., `59m 5Xs`) without
   user action.
3. Switch H1→M5: label remains visible and now counts within five minutes.
4. Switch H1→D1: label disappears; the chart shows no label object.
5. Switch D1→M15: label reappears and counts down.
6. Attach directly to a D1 chart: no label is created.
7. Change `Font size` through all four values and `Text color` to a contrasting color: changes take
   effect after the indicator reinitializes (or on the next tick).
8. The label is visible in `Ctrl+B` and can be deleted there; it is recreated on the next tick while
   the indicator remains attached. Removing the indicator via the Indicators list removes the label
   permanently, and `Ctrl+B` shows no leftover object.
9. On a quiet symbol or during a market break: the label stops changing, does not go negative, and
   does not crash.
10. Formatting matches the reference table exactly (spot-check at least `0`, `1`, `59`, `60`, `67`,
    `3599`, `3600`, `3725`, `43200`).

---

## 7. Out of scope

- D1/W1/MN1 targets, including session schedules (`SymbolInfoSessionTrade`), holidays, and
  variable-length months.
- Alerts, sounds, push notifications.
- Multi-timeframe panels or rotating labels.
- Sub-second precision, 1 Hz timers, smooth interpolation.
- Persistence beyond the indicator's normal lifecycle.
- Internationalization / localized unit strings.

---

## 8. Implementation notes

- `PeriodSeconds()` is the single source of truth for period length; do not hand-roll a timeframe
  switch.
- Use `iTime(_Symbol, _Period, 0)` for the current bar open and `TimeCurrent()` for server "now".
  Never use `TimeLocal()`.
- `OBJPROP_ANCHOR` accepts `ENUM_ANCHOR_POINT` for `OBJ_LABEL` (verified in the MQL5 reference), so
  `ANCHOR_RIGHT_UPPER` + `CORNER_RIGHT_UPPER` gives the fixed-right-edge behavior without manual
  width calculations.
- Guard object creation with `ObjectFind()`; reuse or recreate as needed.
- `OnCalculate` runs on every tick but skips the label write unless the displayed value changed.
  A `DisplayBucket()` helper maps `remaining` to the text granularity (seconds below one hour,
  minutes at one hour and above), and the last written bucket is cached so `FormatRemaining()` and
  `ObjectSetString(..., OBJPROP_TEXT, ...)` only run on an actual change. A freshly created object
  resets the cache so it always receives text immediately.
- Keep formatting logic in a pure helper (integer in, string out) so it is deterministic and easy to
  extend in a later stage.
- No `ChartRedraw()` on every tick; the terminal redraws on quote arrival. Call it after
  creation/property changes.

---

## 9. Open questions

None. All stage-1 decisions are settled.
