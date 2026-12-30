# Round 2 (committed before its data was downloaded or results computed)

Written after seeing round 1, so BTC and ETH are no longer unseen. The deciding test uses four coins not
examined in this project: BNB, SOL, XRP, LTC (Binance daily candles to 2026-11, long or flat, next-open fills,
same costs as round 1). Each is tested from its first day with 200 days of history, no earlier than 2019-01-01.

## Hypotheses (fixed, no tuning, no additions)
- H5 Team vote: long while at least 2 of round 1's Trend, Breakout and Momentum rules are long.
- H6 Buffered trend: enter when close > 1.02 x the 200-day average; exit when close < 0.98 x that average.

## A rule qualifies only if ALL hold
1. Net positive at stress cost on at least 3 of the 4 new coins.
2. Sharpe above buy-and-hold on at least 3 of the 4.
3. Smaller maximum drawdown than buy-and-hold on all 4.
4. Pooled edge: the daily average across coins of (rule return - average exposure x holding return) is above
   zero at the lower bound of a 97.5% block-bootstrap interval (20-day blocks, 5000 samples, seed 7).
5. On BTC and ETH (the coins the app trades), positive net at base cost in 2023-01 to 2026-11.

A rule that qualifies is added to the app. One that does not is reported and left out.

## Limits known in advance
The four coins are large today, so failed coins are missing (survivorship), and coins move together,
so four coins are far less than four independent tests.
