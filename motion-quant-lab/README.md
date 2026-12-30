# Motion Quant Lab

A local Mac app that watches BTC and ETH, shouts BUY / SELL (with bings), shows HOLD / WAIT, and keeps a
journal of the **real** trades you place yourself in your own exchange app. It never connects to an
account and never places orders.

This is a new build from a written brief. It is not a continuation of the earlier "V6" code.

## Set up on a Mac
1. Unzip `motion-quant-lab.zip`.
2. Open **Terminal**, type `cd ` (with the space), drag the unzipped folder onto the window, press Return.
3. Run: `python3 app.py`
4. If macOS offers to install developer tools, accept, then run step 3 again.
5. The app opens at http://127.0.0.1:8765. Press **Let's play** (this turns sound on).

Next time you can double-click `Start Motion Quant Lab.command`. If macOS blocks it, use System Settings >
Privacy & Security > Open Anyway, or use step 3. No packages to install and no API keys.

If you see a certificate error and installed Python from python.org, run "Install Certificates.command"
in your Python folder under Applications.

## Using it
| Signal | Meaning |
|---|---|
| BUY! | The selected rule turned on at yesterday's close (days are UTC) |
| SELL! | The rule turned off while you hold, or the live price hit your stop |
| HOLD | The rule is still on |
| WAIT | The rule is off, or the data is missing or old |

- Trade in your exchange app, then log the price, amount and fee here.
- Signals change at most once a day. The live price is checked about every 15 seconds for your stop.
- **The app must be open and the Mac awake to alert you.** For protection while away, set a real stop
  order at your exchange.
- One open trade per coin. No editing in the app: to fix a mistake, quit and edit
  `~/.motion-quant-lab/trades.json`.

## Honest research summary
No rule qualified. See [research/RESULTS.md](research/RESULTS.md) and the plan committed before testing,
[research/PREREGISTRATION.md](research/PREREGISTRATION.md). From January 2023 to November 2026:

- The 200-day trend rule made +163% on BTC (holding: +257%) and +85% on ETH (holding: +38%), with smaller
  drops. Its edge is not statistically clear, on too few trades. It is the default for its smaller drops.
- Buying dips lost about half on both coins, mostly through many trades and their costs.

Background from published work (recalled, not re-checked for this build): trend and momentum effects have
been reported in many markets (Moskowitz, Ooi & Pedersen 2012; Liu & Tsyvinski 2021 for crypto), while
studies of day traders find most lose money (Barber et al.; Chague et al. on Brazil).

The forward log (`~/.motion-quant-lab/forward_log.jsonl`) records each rule's call once per day the app is
open. It is the only truly unseen evidence. Review it after several months.

## Tests
    python3 -m unittest discover -s tests
    python3 research/run_research.py     # recompute results from the bundled data
    python3 research/fetch_data.py       # download the data again, with checksum checks

## Test status
- 13 automated tests pass (Linux, Python 3.13): no look-ahead, next-open fills, stale data, stop alerts,
  sizing, journal math, request protection, forward log.
- Browser run in Chromium with **synthetic** prices: BUY, log buy, log sell, scoreboard, coin switch,
  narrow screen, no console errors.
- Live Coinbase check on 30 December 2026: BTC and ETH loaded (599 daily candles each, no gaps, prices
  seconds old) and the screen ran in Chromium with no errors.
- **Not tested:** on a Mac, in Safari, or how the sounds actually sound.
