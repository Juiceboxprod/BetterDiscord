"""Run the predeclared tests and write results.json and RESULTS.md."""
import csv
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
from mql import backtest, strategies  # noqa: E402

PERIODS = {"development": ("2018-01-01", "2022-12-31"), "holdout": ("2023-01-01", "2026-11-30")}


def load(symbol):
    with open(ROOT / "research" / "data" / f"{symbol}.csv") as fh:
        return [{"date": r["date"], **{k: float(r[k]) for k in ("open", "high", "low", "close")}}
                for r in csv.DictReader(fh)]


def main():
    out = {}
    for coin in ("BTC", "ETH"):
        candles = load(coin + "USDT")
        for period, (a, b) in PERIODS.items():
            idx = [i for i, k in enumerate(candles) if a <= k["date"] <= b]
            for rule in strategies.NAMES:
                out.setdefault(rule, {}).setdefault(coin, {})[period] = backtest.evaluate(
                    candles, rule, idx[0], idx[-1] + 1)
    qualified = [r for r, v in out.items() if all(v[c]["holdout"]["passes"] for c in v)]
    (ROOT / "research" / "results.json").write_text(json.dumps({"qualified": qualified, "rules": out}, indent=1))

    pct = lambda x: f"{x * 100:+.0f}%"
    lines = ["# Research results", "",
             "**" + (f"Qualified: {', '.join(qualified)}" if qualified else
                     "No rule qualified. None of the four shows a reliable edge.") + "**", "",
             "Rules and pass conditions: [PREREGISTRATION.md](PREREGISTRATION.md). Base costs 0.5% per side.", ""]
    for period, (a, b) in PERIODS.items():
        lines += [f"## {period.title()} ({a} to {b})", "",
                  "| Rule | Coin | Net | Net (stress) | Buy and hold | Sharpe (hold) | Max drop (hold) | Trades | Win rate | Passes |",
                  "|---|---|---|---|---|---|---|---|---|---|"]
        for rule, coins in out.items():
            for coin, v in coins.items():
                r = v[period]
                m, h = r["rule"], r["hold"]
                lines.append(
                    f"| {strategies.NAMES[rule]} | {coin} | {pct(m['net_return'])} | {pct(m['stress_net_return'])} "
                    f"| {pct(h['net_return'])} | {m['sharpe']:.2f} ({h['sharpe']:.2f}) "
                    f"| {m['max_drawdown'] * 100:.0f}% ({h['max_drawdown'] * 100:.0f}%) | {m['trades']} "
                    f"| {(m['win_rate'] or 0) * 100:.0f}% | {'yes' if r['passes'] else 'no'} |")
        lines.append("")
    lines += ["## Failed holdout checks", ""]
    for rule, coins in out.items():
        for coin, v in coins.items():
            failed = [k for k, ok in v["holdout"]["checks"].items() if not ok]
            lines.append(f"- {strategies.NAMES[rule]}, {coin}: {'; '.join(failed) or 'none'}")
    lines += ["", "## Limits", "",
              "- The holdout is not truly unseen: the history is public. Only the forward log is.",
              "- Research uses Binance BTC/USDT and ETH/USDT; the live app uses Coinbase USD prices.",
              "- The backtest goes all-in with no stop. The app's suggested size and stop were not tested.",
              "- Fees vary by exchange and account. Taxes are not modelled."]
    (ROOT / "research" / "RESULTS.md").write_text("\n".join(lines) + "\n")
    print("\n".join(lines))


if __name__ == "__main__":
    main()
