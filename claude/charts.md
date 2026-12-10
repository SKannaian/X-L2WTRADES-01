# NY-Open Drive: all example charts in one place

**Start here.** This file replaces the other chart folders as the one reference. Every chart below uses **one rulebook**, **one chart style**, and **Pacific time (PST)**.

The 12 examples are grouped by what happens:

| Group | Examples | Result |
| --- | --- | --- |
| [1. Long winners](#1-long-winners) | L1, L2 | +2R each |
| [2. Short winners](#2-short-winners) | S1, S2 | +2R each |
| [3. No trade](#3-no-trade-days) | N1, N2, N3, N4 | 0 (no order filled) |
| [4. Failed longs](#4-failed-longs) | FL1, FL2 | -1R, -0.27R |
| [5. Failed shorts](#5-failed-shorts) | FS1, FS2 | -1R, -0.22R |

The prices are made up (NQ-style 5-minute bars). These examples teach the rules. They are **not** evidence that the strategy works.

---

## How to read every chart

![How to read the charts](charts-md/L1-long-win-pullback.png)

| On the chart | Meaning |
| --- | --- |
| **Gold shaded area** (6:30-6:45) | The first 15 minutes after the open. The three candles here are what you judge. |
| **Blue shaded area** (6:45-7:00) | Your limit order is working. If it hasn't filled by 7:00, cancel it. |
| **Yellow dashed lines** ONH / ONL | Overnight high and overnight low, marked at 6:15. |
| **Blue box** FVG | The fair value gap (price imbalance) left by the drive. |
| **White dotted line** LIMIT | Your entry price: the middle of the gap. |
| **Red dotted line** STOP | Where you are wrong. |
| **Teal dashed line** TARGET | 2x your risk (2R). |
| **White dot** | Where your order filled. |
| **White square** | Where you got out. |
| **Left panel** | The trade ticket, the three YES/NO checks at 6:45, and a plain-English summary. |
| **Top-right pill** | The result in R. **+2R** means you made twice what you risked. **-1R** means you lost what you risked. |

**R explained:** if your stop is 25 points away, 1R = 25 points. A +2R win makes 50 points, and a -1R loss loses 25.

---

## The rules (same for every chart)

**Timeframe:** 5-minute candles. **Times:** PST (9:30 a.m. ET = 6:30 a.m. PST).

| Time (PST) | What you do |
| --- | --- |
| **6:15** | Mark the overnight high (ONH) and overnight low (ONL). |
| **6:30-6:45** | Watch the first three 5-minute candles. Do nothing yet. |
| **6:45** | Run the 3 checks below. All YES: place a limit order. Any NO: no trade today. |
| **7:00** | If the order hasn't filled, cancel it. Done. |
| **7:30** | If you're still in the trade, close it at the market. |
| **8:00** | Done for the day, whatever happened. |

**The 3 checks at 6:45** (for a long; a short is the mirror image):

1. **Expansion:** price is **60+ points above** the 6:30 open.
2. **Sweep + close:** price went **above the overnight high**, and the 6:40 candle **closed above it**.
3. **Fair value gap:** the **low of the 6:40 candle** is above the **high of the 6:30 candle**, which leaves a gap.

**The order:**

| | Long | Short |
| --- | --- | --- |
| Entry | Buy limit at the **middle of the gap** | Sell limit at the **middle of the gap** |
| Stop | 10 points **below** the gap | 10 points **above** the gap |
| Target | Entry + 2 x risk | Entry - 2 x risk |

> Where these come from: the post gives the 3 checks and the timing. It does **not** give the entry, stop, target, or the "60 points" number, so those were chosen here. The "candle must close beyond the level" part of check 2 is an added rule to filter out fake breakouts.

---

## 1. Long winners

### L1: Buy fills on the pullback

![L1 Long winner](charts-md/L1-long-win-pullback.png)

| Step | What happened |
| --- | --- |
| 6:15 | ONH 21,540 · ONL 21,440 |
| 6:45 checks | +98 pts ✅ · ONH swept, closed above ✅ · Gap 21,528-21,560 ✅ |
| Order | Buy 21,544 · Stop 21,518 · Target 21,596 (risk 26 pts) |
| Fill | 6:50, when price dips into the gap |
| Exit | Target hit at 7:05 → **+2R** |

**Takeaway:** the ideal day. Waiting for the pullback gives a good price.

### L2: Fast fill, fast target

![L2 Long winner](charts-md/L2-long-win-quick.png)

| Step | What happened |
| --- | --- |
| 6:15 | ONH 21,600 · ONL 21,500 |
| 6:45 checks | +88 pts ✅ · ONH swept, closed above ✅ · Gap 21,590-21,618 ✅ |
| Order | Buy 21,604 · Stop 21,580 · Target 21,652 (risk 24 pts) |
| Fill | 6:45, the very first bar dips into the gap |
| Exit | Target hit at 6:55 → **+2R** |

**Takeaway:** done within 10 minutes of the decision. Nothing to manage.

---

## 2. Short winners

### S1: Clean drive down

![S1 Short winner](charts-md/S1-short-win-clean.png)

| Step | What happened |
| --- | --- |
| 6:15 | ONH 21,600 · ONL 21,500 |
| 6:45 checks | -88 pts ✅ · ONL swept, closed below ✅ · Gap 21,486-21,512 ✅ |
| Order | Sell 21,499 · Stop 21,522 · Target 21,453 (risk 23 pts) |
| Fill | 6:45, on a bounce up into the gap |
| Exit | Target hit at 6:55 → **+2R** |

**Takeaway:** a long winner flipped upside down.

### S2: Fake push up first, then the real move down

![S2 Short winner](charts-md/S2-short-win-judas.png)

| Step | What happened |
| --- | --- |
| 6:15 | ONH 21,530 · ONL 21,470 (a narrow overnight range) |
| 6:30 | Spikes **above** ONH to 21,540, but closes back below: a fake (Judas swing) |
| 6:45 checks | -74 pts ✅ · ONL swept, closed below ✅ · Gap 21,466-21,498 ✅ |
| Order | Sell 21,482 · Stop 21,508 · Target 21,430 (risk 26 pts) |
| Fill | 6:50, on a bounce into the gap |
| Exit | Target hit at 7:00 → **+2R** |

**Takeaway:** the first move can be a trap. The "close beyond the level" rule ignores the fake push up and catches the real move down.

---

## 3. No-trade days

On these days you place **no trade** and lose nothing. Each one fails for a different reason.

| | Why no trade | What would have happened |
| --- | --- | --- |
| N1 | No move at all | Nothing; it chopped all morning |
| N2 | Fake breakout, closed back inside | A naive long would have lost |
| N3 | Big move, but no sweep | A long would have been stopped |
| N4 | Valid setup, but the order never filled | Missed a winner |

### N1: Chop around the open

![N1 No trade](charts-md/N1-no-trade-chop.png)

**6:45 checks:** +4 pts ❌ · No level swept ❌ · No gap ❌

**Takeaway:** the most common no-trade day. Close the laptop.

### N2: Fake breakout above ONH

![N2 No trade](charts-md/N2-no-trade-fake-breakout.png)

**6:45 checks:** -30 pts ❌ · ONH swept but **closed back below** ❌ · No gap ❌

**Takeaway:** buying the poke above ONH would have bought the top. The sell-off starts **after** 6:45, which is too late for this strategy, so you leave it alone.

### N3: Strong move, but ONH never reached

![N3 No trade](charts-md/N3-no-trade-no-sweep.png)

**6:45 checks:** +94 pts ✅ · ONH (21,600) **not reached** ❌ · Gap 21,500-21,520 ✅

**Takeaway:** 2 out of 3 is still no trade. Price stalled just under ONH and fell. A long here (buy 21,510, fill at 6:55) would have been stopped at 7:00. The sweep check saved a loss.

### N4: Valid setup, order never filled

![N4 No fill](charts-md/N4-no-trade-no-fill.png)

**6:45 checks:** +98 pts ✅ · ONH swept, closed above ✅ · Gap 21,512-21,540 ✅

**Order:** Buy 21,526. Price **never came back down** to it. Cancelled at 7:00.

**Takeaway:** the cost of waiting for a pullback. The strongest days can leave without you. The backtest should compare this with buying at market at 6:45.

---

## 4. Failed longs

All 3 checks passed on both of these. **The checks are not a guarantee.**

### FL1: Stopped out

![FL1 Failed long](charts-md/FL1-long-stopped.png)

| Step | What happened |
| --- | --- |
| 6:15 | ONH 21,540 · ONL 21,440 |
| 6:45 checks | +82 pts ✅ · ONH swept, closed above ✅ · Gap 21,526-21,550 ✅ |
| Order | Buy 21,538 · Stop 21,516 · Target 21,582 (risk 22 pts) |
| Fill | 6:50 |
| Exit | Price falls through the gap. Stop hit at 6:55 → **-1R** |

**Takeaway:** at 6:45 this looked exactly like a winner. A full loss.

### FL2: Goes nowhere, closed at 7:30

![FL2 Failed long](charts-md/FL2-long-time-stop.png)

| Step | What happened |
| --- | --- |
| Setup | **Identical to FL1** up to 6:45 |
| Fill | Buy 21,538 at 6:50 |
| After | Price drifts sideways inside the gap. No stop, no target |
| Exit | Closed at the 7:30 open, 21,532 → **-0.27R** (a small loss) |

**Takeaway:** the 7:30 time stop keeps a dead trade from turning into a bigger loss.

---

## 5. Failed shorts

### FS1: Stopped out

![FS1 Failed short](charts-md/FS1-short-stopped.png)

| Step | What happened |
| --- | --- |
| 6:15 | ONH 21,560 · ONL 21,480 |
| 6:45 checks | -84 pts ✅ · ONL swept, closed below ✅ · Gap 21,468-21,490 ✅ |
| Order | Sell 21,479 · Stop 21,500 · Target 21,437 (risk 21 pts) |
| Fill | 6:45 |
| Exit | Price snaps back above ONL. Stop hit at 6:50 → **-1R** |

**Takeaway:** a breakdown that gets reclaimed right away. At 6:45 it looked the same as S1.

### FS2: Goes nowhere, closed at 7:30

![FS2 Failed short](charts-md/FS2-short-time-stop.png)

| Step | What happened |
| --- | --- |
| Setup | **Identical to S1** up to 6:45 |
| Fill | Sell 21,499 at 6:45 |
| After | The drop stalls and price chops inside the gap |
| Exit | Closed at the 7:30 open, 21,504 → **-0.22R** (a small loss) |

**Takeaway:** compare S1 with FS2, and FL1 with FL2. **The same 6:45 picture can win or lose.** No rule can tell them apart in advance.

---

## What all 12 examples teach

1. **Winners and losers look the same at 6:45** (S1 vs FS2, L1 vs FL1). The strategy only makes money if, over many days, wins happen often enough that +2R outweighs the -1R losses.
2. **The break-even win rate at 2R is about 34%** before costs: win 1 in 3 at +2R and lose 2 in 3 at -1R, and you're roughly flat. The backtest has to show a clearly higher win rate than that, after commissions and slippage.
3. **No-trade days are part of the strategy** (N1-N3). They protect you from bad mornings.
4. **The limit-order entry has a hidden cost** (N4): it misses some of the best days.
5. **Twelve made-up examples prove nothing.** Only a backtest over hundreds of real days can say whether this works.

## Files

- `claude/charts.md`: this file
- `claude/charts-md/*.png`: the 12 charts
- `claude/charts-md/render-charts-md.ps1`: rebuilds them. It applies the rules to the price bars, works out every result, and stops if any chart would show something the rules don't produce. It needs Windows PowerShell and Microsoft Edge.

*Fictional examples for learning. Not financial advice.*
