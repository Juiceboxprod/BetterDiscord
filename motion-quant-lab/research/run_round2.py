"""Run the round 2 tests in PREREGISTRATION_2.md and write RESULTS_2.md."""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT), str(ROOT / "research")]
from mql import backtest, strategies  # noqa: E402
from run_research import load  # noqa: E402

NEW = ("BNB", "SOL", "XRP", "LTC")


def positions(rule, candles):
    if rule == "vote":
        runs = [strategies.run(r, candles) for r in ("trend", "breakout", "momentum")]
        return [sum(run[i][0] for run in runs) >= 2 for i in range(len(candles))]
    closes, out, long = [c["close"] for c in candles], [], False
    for i, close in enumerate(closes):
        if i >= strategies.WARMUP - 1:
            avg = strategies.sma(closes, 200, i)
            long = close >= avg * 0.98 if long else close > avg * 1.02
        out.append(long)
    return out


def test(rule, coin, first, last):
    candles = load(coin + "USDT")
    start = max(strategies.WARMUP, next(i for i, c in enumerate(candles) if c["date"] >= first))
    end = max(i for i, c in enumerate(candles) if c["date"] <= last) + 1
    pos = positions(rule, candles)
    rets, exposed, trades = backtest.simulate(candles, pos, start, end, backtest.BASE)
    stress = backtest.metrics(backtest.simulate(candles, pos, start, end, backtest.STRESS)[0])
    hold = backtest.simulate(candles, [True] * len(candles), start, end, backtest.BASE)[0]
    exposure = sum(exposed) / len(exposed)
    return {"m": backtest.metrics(rets, trades), "stress": stress["net_return"], "hold": backtest.metrics(hold),
            "from": candles[start]["date"],
            "excess": {candles[start + k]["date"]: r - exposure * h for k, (r, h) in enumerate(zip(rets, hold))}}


def main():
    pct = lambda x: f"{x * 100:+.0f}%"
    body, verdicts = [], {}
    for rule, name in (("vote", "Team vote"), ("buffer", "Buffered trend")):
        new = {c: test(rule, c, "2019-01-01", "2026-11-30") for c in NEW}
        app = {c: test(rule, c, "2023-01-01", "2026-11-30") for c in ("BTC", "ETH")}
        days = sorted(set().union(*(v["excess"] for v in new.values())))
        pooled = [sum(xs) / len(xs) for xs in
                  ([v["excess"][d] for v in new.values() if d in v["excess"]] for d in days)]
        lower = backtest.bootstrap_lower(pooled, level=0.975)
        checks = {
            "profit at stress cost on 3 of 4": sum(v["stress"] > 0 for v in new.values()) >= 3,
            "Sharpe above holding on 3 of 4": sum(v["m"]["sharpe"] > v["hold"]["sharpe"] for v in new.values()) >= 3,
            "smaller drawdown on all 4": all(v["m"]["max_drawdown"] < v["hold"]["max_drawdown"] for v in new.values()),
            "pooled edge statistically clear": lower > 0,
            "BTC and ETH profitable 2023-2026": all(v["m"]["net_return"] > 0 for v in app.values()),
        }
        verdicts[name] = all(checks.values())
        body += [f"## {name}: {'QUALIFIED' if verdicts[name] else 'did not qualify'}", "",
                 "| Coin | From | Net | Net (stress) | Holding | Sharpe (hold) | Max drop (hold) | Trades |",
                 "|---|---|---|---|---|---|---|---|"]
        for coin, v in {**new, **app}.items():
            m, h = v["m"], v["hold"]
            body.append(f"| {coin} | {v['from']} | {pct(m['net_return'])} | {pct(v['stress'])} | {pct(h['net_return'])} "
                        f"| {m['sharpe']:.2f} ({h['sharpe']:.2f}) "
                        f"| {m['max_drawdown'] * 100:.0f}% ({h['max_drawdown'] * 100:.0f}%) | {m['trades']} |")
        body += [""] + [f"- {'PASS' if ok else 'FAIL'}: {k}" for k, ok in checks.items()] + [""]
    head = ["# Round 2 results", "", "Plan: [PREREGISTRATION_2.md](PREREGISTRATION_2.md)", ""]
    text = "\n".join(head + body)
    (ROOT / "research" / "RESULTS_2.md").write_text(text)
    print(text)


if __name__ == "__main__":
    main()
