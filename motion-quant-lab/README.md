# Motion Quant Lab

A local Mac app that watches BTC and ETH, shouts BUY / SELL (with bings), shows HOLD / WAIT, and keeps a
journal of **real** trades. Connected to Alpaca, it can buy and sell with one button or automatically.
You can also just log trades you placed elsewhere.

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

## Connect Alpaca (real orders)
1. Open an account at alpaca.markets, turn on crypto trading and add money. Check that Alpaca offers
   crypto where you live.
2. Create API keys in the Alpaca dashboard. Never paste them into a chat or put them in this folder.
3. In Terminal, in this folder, run `python3 connect.py` and paste the keys when asked (they stay hidden).
4. Run `python3 app.py`. The panel reads **REAL MONEY** with your cash.

Keys are saved in `~/.motion-quant-lab/alpaca.json`, readable only by your user. Remove them with
`python3 connect.py --remove` and delete the key in Alpaca. For a rehearsal without money, use practice
keys with `python3 connect.py --paper`.

**First time: buy the $10 minimum, check it in Alpaca, check the stop order is there, then sell.** This
code has never run against the real Alpaca service.

- **BUY NOW / SELL NOW** send a market order immediately.
- Each buy leaves a stop-limit sell order at Alpaca, which works with your Mac off. In a fast drop the
  price can jump past it and it may not fill.
- **Auto trade** is off every time the app starts. When on, it buys your chosen amount per coin on BUY
  and sells on SELL, without asking. It runs only while the Terminal window is open and the Mac is awake.
  At most one automatic buy per coin per daily signal. Turning it off leaves stop orders in place.
- Auto sells only trades it bought itself. Your own BUY NOW trades stay yours (their stop order remains).
- It sells only what it bought, not other coins you hold there.
- The bar at the top says **REAL MONEY** (red), **PRACTICE** (blue) or **NOT CONNECTED** (grey).
  Practice and real trades are kept in separate records.

## Add money
You add money in your Alpaca account on their website, never in this app. Use their deposit or funding
page to link your bank and transfer (ACH bank transfers usually take 1 to 3 business days; this comes from
third-party reviews, so confirm it on Alpaca's site). The cash then appears in the app's Alpaca panel.
- Profit figures for Alpaca trades estimate the sell fee at 0.25%. Alpaca's statements are the record.
- Signals come from Coinbase prices and orders fill at Alpaca, so prices differ slightly.

## Using it
| Signal | Meaning |
|---|---|
| BUY! | The selected rule turned on at yesterday's close (days are UTC) |
| SELL! | The rule turned off while you hold, or the live price hit your stop |
| HOLD | The rule is still on |
| WAIT | The rule is off, or the data is missing or old |

- Without Alpaca: trade in your exchange app, then log the price, amount and fee here.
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

## Round 2: two more ideas, four more coins
A team vote of three rules and a buffered 200-day trend rule were written down in
[research/PREREGISTRATION_2.md](research/PREREGISTRATION_2.md) before testing. **Neither qualified**
([research/RESULTS_2.md](research/RESULTS_2.md)), so neither was added. Both lost money on XRP.

## Tests
    python3 research/run_round2.py       # round 2
    python3 -m unittest discover -s tests
    python3 research/run_research.py     # recompute results from the bundled data
    python3 research/fetch_data.py       # download the data again, with checksum checks

## Test status
- 24 automated tests pass (Linux, Python 3.13): no look-ahead, next-open fills, stale data, stop alerts,
  sizing, journal math, request protection, forward log, and orders against a **simulated** Alpaca (stop
  placement, lost replies, no double orders, auto mode).
- Buy, sell and the auto switch clicked through in Chromium against the simulated Alpaca.
- **Never run against the real Alpaca service** (no keys, and it was not reachable from the build machine).
- Browser run in Chromium with **synthetic** prices: BUY, log buy, log sell, scoreboard, coin switch,
  narrow screen, no console errors.
- Live Coinbase check on 30 December 2026: BTC and ETH loaded (599 daily candles each, no gaps, prices
  seconds old) and the screen ran in Chromium with no errors.
- **Not tested:** on a Mac, in Safari, or how the sounds actually sound.
