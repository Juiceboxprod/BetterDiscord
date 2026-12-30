# Predeclared research plan (committed before any results were computed)

## Data
BTC and ETH daily candles from Binance's public archive (BTCUSDT, ETHUSDT), 2017-08 to 2026-11.
Long or flat only. No leverage, no shorting.

## Hypotheses (fixed parameters, no tuning, no additions after seeing results)
- H1 Trend: long while close > 200-day average.
- H2 Breakout: enter on a close above the prior 20-day high; exit on a close below the prior 10-day low.
- H3 Dip in uptrend: enter when 2-day RSI < 10 and close > 200-day average; exit when close > 5-day average.
- H4 Momentum: long while close > close 90 days earlier.

## Execution
Signal uses closed candles only. Fill at the NEXT candle's open. All-in position (research isolates the signal).
Base cost per side: 0.40% fee + 0.10% slippage. Stress: 0.60% + 0.20%.

## Periods
Development: 2018-01-01 to 2022-12-31 (reported, never used to choose parameters).
Holdout: 2023-01-01 to 2026-11-30 (decides).

## A rule qualifies only if ALL hold, on the holdout, for BOTH BTC and ETH
1. Positive net return at base cost and at stress cost.
2. Sharpe ratio at least 0.20 above buy-and-hold.
3. Smaller maximum drawdown than buy-and-hold.
4. At least 20 completed trades.
5. Mean daily return minus (rule's average exposure x buy-and-hold daily return) is above zero at the
   lower bound of a 98.75% block-bootstrap interval (20-day blocks, 5000 samples, fixed seed;
   98.75% corrects for testing four hypotheses).

## Known limits, stated in advance
The holdout is not truly fresh: this market history is public and the author of these rules has general
knowledge of it. These are well-known textbook rules. Only the forward paper log is genuinely unseen data.
