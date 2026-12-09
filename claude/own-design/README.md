# Claude's own design: six scenarios for the NY-open drive

This folder is a separate set of examples, built from Claude's own reading of the [@L2WTrades post](https://x.com/L2WTrades/status/2130408763727437889). It does not reuse the bars or trades in `../charts/` or the repo's root `charts/`.

All times are **Pacific (PST, UTC-8)**. 9:30 a.m. Eastern is 6:30 a.m. Pacific. The prices are fictional NQ-style 5-minute bars.

Every outcome on these charts is **computed** by [render-own.ps1](render-own.ps1) from the bars using the rulebook below, not drawn by hand. That covers the YES/NO checks, the limit price, the fill bar, the exit, and the R result. Each scenario also says what it is meant to show. If the rules produce anything else, the script stops with an error.

## The rulebook these charts use

The post leaves most of the execution open. These are the choices made here, and why.

| Rule | Value used | From the post? | Why |
| --- | --- | --- | --- |
| Overnight high / low (ONH / ONL) | High and low from the futures reopen (3:00 p.m. PST) to 6:30 a.m. PST | Not defined | The standard futures "overnight" session |
| Judged window | The three 5-minute bars 6:30, 6:35, 6:40, finished at **6:45** | Post says the 30-min candle, but enters at 9:45 ET | A decision at 6:45 can only use bars finished by 6:45 |
| 1. Expansion | 6:40 bar close is at least **60 points** from the 6:30 open | "Aggressive", no number | A fixed bar for the examples; a real test should scale it to volatility |
| 2. Sweep | The window trades beyond ONH (long) or ONL (short) | Yes | |
| 2b. **Acceptance** (added) | The 6:40 bar **closes** beyond that level | **No, Claude's addition** | Meant to separate a real drive from a Judas swing, which wicks through and closes back inside |
| 3. Fair value gap | Low of the 6:40 bar above the high of the 6:30 bar (long), or the mirror for a short | Yes | |
| Entry | Limit at the **middle of the gap**, live 6:45 to 7:00, then cancelled | Only "enter at 9:45" | A defined price instead of chasing the 6:45 print |
| Stop | 10 points beyond the far edge of the gap | Not given | The gap failing means the displacement failed |
| Target | **2R** | Not given | |
| Time stop | Flatten at the 7:30 open if still in | "Out by 10:30 ET" | |
| Hard flat | 8:00 | "Done by 11:00 ET" | |
| Same-bar ties | If a bar trades both stop and target, count the **stop** | n/a | Conservative: 5-minute bars can't show which came first |

```mermaid
flowchart TD
    A["6:15 PST<br/>Mark ONH and ONL"] --> B["6:30-6:45<br/>Watch three 5-min bars"]
    B --> C{"Moved 60+ pts<br/>from the open?"}
    C -- No --> X["No trade<br/>Done for the day"]
    C -- Yes --> D{"Swept ONH or ONL<br/>in that direction?"}
    D -- No --> X
    D -- Yes --> E{"6:40 bar CLOSED<br/>beyond the level?"}
    E -- No --> X
    E -- Yes --> F{"Fair value gap<br/>6:30 to 6:40?"}
    F -- No --> X
    F -- Yes --> G["6:45: limit at gap middle<br/>stop beyond the gap, 2R target"]
    G --> H{"Filled by 7:00?"}
    H -- No --> Y["Cancel. No trade."]
    H -- Yes --> I["Target, stop,<br/>or flatten at 7:30"]
```

## The six scenarios

| # | Scenario | Rules say | Result | Shows |
| --- | --- | --- | --- | --- |
| 1 | A+ long | Trade | **+2R** | The day the post is selling |
| 2 | Judas swing up, then sell-off | No trade | 0 | The acceptance rule avoids buying a fake breakout |
| 3 | Stop run both sides | Trade short | **+2R** | The Judas swing traded from the other side |
| 4 | Runaway drive | Valid, but no fill | 0 | The cost of a pullback entry |
| 5 | Drive and gap, ONH out of reach | No trade | 0 (would have been -1R) | What the sweep check is for |
| 6 | Everything passes, then reverses | Trade short | **-1R** | The checks are not a guarantee |

### 1. A+ long: sweep, acceptance, gap, pullback fill

![Scenario 1](01-aplus-long.png)

Moves +98 points from the 21,496 open. The 6:35 bar takes ONH 21,540 and the 6:40 bar closes above it at 21,594. The gap is 21,528-21,560. The buy limit at 21,544 doesn't fill at 6:45 (low 21,562) but fills on the 6:50 pullback. The stop is 21,518 (26 points of risk). The 7:05 high of 21,604 hits the 21,596 target: **+2R**.

### 2. Judas swing: the acceptance rule says no trade

![Scenario 2](02-judas-filtered.png)

The 6:30 bar wicks to 21,558, through ONH 21,540. By 6:40 the price is back at 21,486, 30 points below the open. If "ONH swept" alone were the signal, this would be a long at the top. All three checks fail here. ONL breaks at 6:55, after the decision, so that move is not this rule's trade. Sitting it out is the right call, but it also leaves the day's real move untouched.

### 3. Stop run both sides: the second sweep is the trade

![Scenario 3](03-judas-reversal-short.png)

The overnight range is narrow (21,470-21,530). The 6:30 bar runs ONH stops to 21,540, then the 6:35 bar drops 60 points to 21,448. The 6:40 bar sweeps ONL to 21,420 and closes below it at 21,428, which leaves a bearish gap of 21,466-21,498. The sell limit at 21,482 fills on the 6:50 retrace, the stop is 21,508, and the 7:00 low hits the 21,430 target: **+2R**. This is the reply's Judas-swing warning, traded from the other side.

### 4. Valid long, limit never fills

![Scenario 4](04-no-fill.png)

All three checks pass, but the price never comes back to 21,526. The order is cancelled at 7:00, and the market goes on to 21,672 without it. The strongest drives tend to look like this. A back study should run the gap-limit entry and a market order at 6:45 side by side, because they will produce very different win rates and average R.

### 5. Drive and gap, but no sweep: the filter saves a loss

![Scenario 5](05-no-sweep-saves.png)

There is a +94-point drive and a clean gap (21,500-21,520), but ONH sits at 21,600 and is never reached. The drive stalls at 21,596 and rolls over. Had the sweep check been skipped, a gap-middle buy at 21,510 fills at 6:55 and the 7:00 bar takes out the 21,490 stop. This is the case the sweep check is meant to filter.

### 6. All three checks pass, still a loser

![Scenario 6](06-valid-short-stopped.png)

A -84-point drive takes ONL 21,480 and closes below it, with a bearish gap of 21,468-21,490. The sell limit at 21,479 fills at 6:45, and the 6:50 bar reclaims everything and hits the 21,500 stop: **-1R**. At 6:45 a failed breakdown looks exactly like scenario 3. No 6:45 filter can tell these two days apart. Only the win rate across hundreds of days shows whether the 2R winners pay for these.

## What designing these taught

1. **Six made-up days prove nothing.** They were built to show each branch of the rules. The +2R, +2R, 0, 0, 0, -1R tally is not evidence of anything.
2. **The post's rules can't be traded as written.** Before any test, you have to pick an expansion threshold, an overnight window, an entry, a stop, and a target. Each pick is a parameter that can be overfit.
3. **The acceptance close is the most useful addition.** Without it, scenario 2 is a loss. Whether it helps over hundreds of real days is the first thing to measure.
4. **Entry choice changes the strategy.** Scenario 4 (missed winner) and scenario 1 (better price) pull in opposite directions. Test the gap limit and a market order at 6:45 separately.
5. **Scenarios 3 and 6 look the same at 6:45.** That's the core risk. The edge, if there is one, lives in the ratio of days like 3 to days like 6, so a back study needs a large sample.

## What to carry into the back study

- Test the rulebook above as **version A**, and the same rules **without the acceptance close** as **version B**. The difference between them measures the one rule added here.
- Test an **entry variant**: market at 6:45 versus the gap-middle limit.
- Log the **no-fill rate** and the **no-trade rate** alongside win rate, average R, and max drawdown.
- Scale the 60-point expansion threshold to volatility (for example, 0.3 x the 14-day ATR) before testing across years where NQ prices differ a lot.

## Rebuild

```powershell
.\render-own.ps1
```

This needs Windows PowerShell and Microsoft Edge (used headless for the screenshots). The script prints each scenario's computed result.

## Disclaimer

These are hypothetical, fictional bars built for illustration. Not financial advice and not a record of any trade.
