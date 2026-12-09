# X-L2WTRADES-01

Notes on the opening-drive idea in [@L2WTrades' Dec 8, 2026 post](https://x.com/L2WTrades/status/2130408763727437889), with every clock time in **Pacific Standard Time (PST, UTC-8)**.

The post is about the New York cash open. 9:30 a.m. Eastern is **6:30 a.m. Pacific**. These notes use US index futures as the working example (Nasdaq-style prices). The same clock applies to the cash index. It is not a foreign cash session.

The five charts are illustrated. The prices are fictional, drawn so each entry, stop, and exit is exact. They are not a recorded session and they are not a trade recommendation.

## The idea

The post says the first 90 minutes after the cash open is when size has to show itself, because that is when liquidity is deepest.

- Buyers active: price expands up from the open.
- Sellers active: price expands down from the open.
- Nobody active: price chops around the open. Skip the day.

The claim is that the rest of the session is mostly follow-through or noise, and that forcing trades from late morning through the afternoon is where a lot of losing trades come from. Catch the drive, or stand down.

## Session clock

Pacific is three hours behind Eastern all year, because both coasts change the clocks together. In December the Pacific name is PST. In summer the same digits are PDT, still three hours behind Eastern. Every time below is the Pacific clock, labeled PST.

| Pacific (PST) | Eastern | What you do |
| --- | --- | --- |
| 6:15 a.m. | 9:15 a.m. | Open the chart. Mark the overnight high and overnight low. |
| 6:30 a.m. | 9:30 a.m. | Cash open. Watch for expansion off the open. |
| 6:45 a.m. | 9:45 a.m. | If expansion, an overnight sweep, and a fair value gap are all present, enter with that direction. |
| 7:30 a.m. | 10:30 a.m. | Target filled, stop filled, or flatten because neither has hit. |
| 8:00 a.m. | 11:00 a.m. | Flat either way. Done for the day. |

Overnight high and overnight low, in these examples, are the high and low from the CME equity-index reopen at **3:00 p.m. PST** (6:00 p.m. Eastern) through the cash open at **6:30 a.m. PST**.

## The 6:45 a.m. check

All three have to be true on the opening drive. One miss and there is no trade.

1. **Expansion.** From 6:30 a.m. the price leaves the open hard in one direction. A small back-and-forth around the open does not count.
2. **Sweep.** That push takes out the overnight high (long) or the overnight low (short).
3. **Fair value gap.** The push is fast enough to leave a three-candle imbalance on the 5-minute chart.

A bullish gap: the low of candle 3 is above the high of candle 1. The gap is the space between those two prices. A bearish gap is the mirror: the high of candle 3 is below the low of candle 1.

On these charts, candle 1 is the 6:30 bar and candle 3 is the 6:40 bar. The middle bar is the displacement.

If the 6:30-7:00 window is chopping inside the overnight range, the day is a skip. The post's line for that case is to close the laptop. These examples do not go hunting for setups after 8:00 a.m.

## How the example orders are built

The post does not give a fill price, a stop, or a target. The charts use one explicit rule set so the pictures can be checked:

- Work a limit inside the fair value gap at **6:45 a.m. PST**, in the direction of the expansion.
- Put the stop beyond the far side of the gap, back through the swept overnight level.
- Target is **2R** (twice the stop distance).
- If neither the stop nor the target has filled by **7:30 a.m. PST**, flatten at the 7:30 price.
- Hard flat at **8:00 a.m. PST**.
- A stopped trade is finished. These rules do not flip to the other direction.

The white dot is the entry fill. The white square is the exit fill. The gold band is the 6:30-7:00 a.m. opening drive. Green candles close up. Red candles close down.

Regenerate the pictures with `charts/render-charts.ps1` (needs Microsoft Edge). The script checks each fill against the bars before it writes the PNG.

## 1. Long entry, target exit

Expansion up, overnight high swept, bullish gap. Limit fills inside the gap. Target fills on the 6:55 bar. The fade after 7:00 is someone else's trade. This one is already flat.

![Long entry and target exit, all times PST](charts/01-long-target-exit.png)

| | |
| --- | --- |
| Overnight high / low | 21,520 / 21,420 |
| Fair value gap | 21,535-21,570 |
| Entry | Buy 21,560 at 6:45 a.m. PST |
| Stop | 21,500 (60 points) |
| Target | 21,680 at 6:55 a.m. PST |
| Result | +2.00R |

The 6:30 high is 21,535, which takes 21,520. The 6:40 low is 21,570, so the gap is 21,535 to 21,570. The 6:45 wick trades back to 21,548, which fills 21,560. The 6:55 high is 21,688, which fills 21,680. No bar from the entry through that exit trades 21,500.

## 2. Short entry, target exit

Same three checks, pointed down.

![Short entry and target exit, all times PST](charts/02-short-target-exit.png)

| | |
| --- | --- |
| Overnight high / low | 21,570 / 21,480 |
| Fair value gap | 21,415-21,455 |
| Entry | Sell 21,430 at 6:45 a.m. PST |
| Stop | 21,505 (75 points) |
| Target | 21,280 at 6:55 a.m. PST |
| Result | +2.00R |

The 6:30 low is 21,455, through the overnight low at 21,480. The 6:40 high is 21,415, so the bearish gap is 21,415 to 21,455. The 6:45 high is 21,440, which fills the 21,430 sell. The 6:55 low is 21,270, which fills 21,280.

## 3. Stop exit

The 6:45 check passes. The long is valid. Price then trades back through the gap and the stop. The later selloff is the failure mode people call a Judas swing: the first push runs stops one way, then the real move goes the other way. Under these rules the stop ends the trade. There is no automatic short.

![Stop exit after a valid long, all times PST](charts/03-stop-exit.png)

| | |
| --- | --- |
| Overnight high / low | 21,520 / 21,400 |
| Fair value gap | 21,538-21,570 |
| Entry | Buy 21,555 at 6:45 a.m. PST |
| Stop | 21,485, filled at 6:50 a.m. PST |
| Target | 21,695, never traded |
| Result | -1.00R |

## 4. Time stop at 7:30 a.m. PST

Same long setup as chart 1. Price accepts above the open and holds a gain, but it never prints the target and never prints the stop. At 7:30 the order is closed at the 7:30 open, 21,608.

![Time stop exit at 7:30 a.m. PST](charts/04-time-stop-exit.png)

| | |
| --- | --- |
| Entry | Buy 21,560 at 6:45 a.m. PST |
| Stop | 21,500, not hit |
| Target | 21,680, not hit |
| Exit | 21,608 at 7:30 a.m. PST |
| Result | +0.80R (48 points / 60 points of risk) |

## 5. No trade

The 6:30 open is 21,480. Through 8:00 a.m. the bars stay between about 21,448 and 21,508. The overnight high 21,540 and overnight low 21,420 are untouched. No three-candle gap prints. All three checks are no. Flat at 8:00 a.m., with no order to manage.

![No-trade chop around the open, all times PST](charts/05-no-trade.png)

| Check at 6:45 a.m. PST | Result |
| --- | --- |
| Aggressive expansion | No |
| Overnight high or low swept | No |
| Fair value gap | No |

## What the post states, and what it does not

The post states the window, the three checks, and the "done by the end of the window" schedule. It also states a coaching offer at the end (DM the word SYSTEM). This repo is the clock, the checks, and the worked charts. It is not that offer.

The post does not define "aggressive" in points, does not define the overnight session, and does not give an entry price, stop, or target. The 2R target, the stop beyond the gap, and the 7:30 flatten are the example rules used so the charts have a fill. They are not in the post.

The dollar lines in the post (a $300k prop account, $15k a month, "eliminates 60%+ of losing trades") are the author's anecdote. Nothing here verifies them.

## Files

| File | What it is |
| --- | --- |
| `charts/01-long-target-exit.png` | Long, target filled at 6:55 a.m. PST |
| `charts/02-short-target-exit.png` | Short, target filled at 6:55 a.m. PST |
| `charts/03-stop-exit.png` | Valid long, stopped at 6:50 a.m. PST |
| `charts/04-time-stop-exit.png` | Neither side hit, flat at 7:30 a.m. PST |
| `charts/05-no-trade.png` | Chop. No order. Flat at 8:00 a.m. PST |
| `charts/render-charts.ps1` | Rebuilds the five PNGs and checks the fills |

## Disclaimer

Educational notes on a public post, plus hypothetical pictures. Not financial advice, not a signal, and not a record of anyone's fills. Futures and leveraged products can lose more than the amount risked.
