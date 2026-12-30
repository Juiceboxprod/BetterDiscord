# Research results

**No rule qualified. None of the four shows a reliable edge.**

Rules and pass conditions: [PREREGISTRATION.md](PREREGISTRATION.md). Base costs 0.5% per side.

## Development (2018-01-01 to 2022-12-31)

| Rule | Coin | Net | Net (stress) | Buy and hold | Sharpe (hold) | Max drop (hold) | Trades | Win rate | Passes |
|---|---|---|---|---|---|---|---|---|---|
| Trend (200-day average) | BTC | +95% | +77% | +19% | 0.52 (0.43) | 67% (81%) | 16 | 12% | no |
| Trend (200-day average) | ETH | +280% | +247% | +62% | 0.75 (0.60) | 75% (94%) | 15 | 20% | no |
| Breakout (20-day high / 10-day low) | BTC | +414% | +355% | +19% | 0.95 (0.43) | 56% (81%) | 20 | 45% | no |
| Breakout (20-day high / 10-day low) | ETH | +783% | +673% | +62% | 1.02 (0.60) | 61% (94%) | 22 | 45% | no |
| Dip in an uptrend (2-day RSI) | BTC | -32% | -58% | +19% | -0.11 (0.43) | 49% (81%) | 80 | 57% | no |
| Dip in an uptrend (2-day RSI) | ETH | -40% | -65% | +62% | 0.07 (0.60) | 73% (94%) | 92 | 60% | no |
| Momentum (90 days) | BTC | +109% | +72% | +19% | 0.56 (0.43) | 68% (81%) | 32 | 19% | no |
| Momentum (90 days) | ETH | +65% | +39% | +62% | 0.50 (0.60) | 79% (94%) | 29 | 28% | no |

## Holdout (2023-01-01 to 2026-11-30)

| Rule | Coin | Net | Net (stress) | Buy and hold | Sharpe (hold) | Max drop (hold) | Trades | Win rate | Passes |
|---|---|---|---|---|---|---|---|---|---|
| Trend (200-day average) | BTC | +163% | +137% | +257% | 0.85 (0.93) | 34% (53%) | 17 | 35% | no |
| Trend (200-day average) | ETH | +85% | +71% | +38% | 0.57 (0.44) | 44% (68%) | 13 | 31% | no |
| Breakout (20-day high / 10-day low) | BTC | +94% | +70% | +257% | 0.71 (0.93) | 41% (53%) | 22 | 45% | no |
| Breakout (20-day high / 10-day low) | ETH | -40% | -48% | +38% | -0.17 (0.44) | 67% (68%) | 24 | 38% | no |
| Dip in an uptrend (2-day RSI) | BTC | -50% | -75% | +257% | -0.64 (0.93) | 53% (53%) | 111 | 47% | no |
| Dip in an uptrend (2-day RSI) | ETH | -46% | -69% | +38% | -0.39 (0.44) | 57% (68%) | 91 | 51% | no |
| Momentum (90 days) | BTC | +108% | +79% | +257% | 0.70 (0.93) | 40% (53%) | 25 | 28% | no |
| Momentum (90 days) | ETH | +28% | +10% | +38% | 0.37 (0.44) | 56% (68%) | 26 | 27% | no |

## Failed holdout checks

- Trend (200-day average), BTC: Sharpe beats holding by 0.20; at least 20 trades; edge is statistically clear
- Trend (200-day average), ETH: Sharpe beats holding by 0.20; at least 20 trades; edge is statistically clear
- Breakout (20-day high / 10-day low), BTC: Sharpe beats holding by 0.20; edge is statistically clear
- Breakout (20-day high / 10-day low), ETH: profit after costs; Sharpe beats holding by 0.20; edge is statistically clear
- Dip in an uptrend (2-day RSI), BTC: profit after costs; Sharpe beats holding by 0.20; edge is statistically clear
- Dip in an uptrend (2-day RSI), ETH: profit after costs; Sharpe beats holding by 0.20; edge is statistically clear
- Momentum (90 days), BTC: Sharpe beats holding by 0.20; edge is statistically clear
- Momentum (90 days), ETH: Sharpe beats holding by 0.20; edge is statistically clear

## Limits

- The holdout is not truly unseen: the history is public. Only the forward log is.
- Research uses Binance BTC/USDT and ETH/USDT; the live app uses Coinbase USD prices.
- The backtest goes all-in with no stop. The app's suggested size and stop were not tested.
- Fees vary by exchange and account. Taxes are not modelled.
