"""Long/flat backtest: decide on a closed candle, fill at the next open."""
import math
import random

from . import strategies

BASE = (0.004, 0.001)    # fee, slippage per side
STRESS = (0.006, 0.002)


def simulate(candles, positions, start, end, cost):
    """positions[i] is the decision made at the close of candle i.
    Returns (daily returns, exposure flags, completed trade returns) for candles start..end-1,
    marking equity at each close."""
    fee, slip = cost
    equity, units, entry = 1.0, 0.0, None
    rets, exposed, trades = [], [], []
    for i in range(start, end):
        before = equity
        want = positions[i - 1]
        o, c = candles[i]["open"], candles[i]["close"]
        if want and not units:
            entry = equity
            units = equity * (1 - fee) / (o * (1 + slip))
        elif not want and units:
            equity = units * o * (1 - slip) * (1 - fee)
            trades.append(equity / entry - 1)
            units = 0.0
        if units:
            equity = units * c
        rets.append(equity / before - 1)
        exposed.append(1.0 if units else 0.0)
    if units:  # liquidate at the end so both sides of the cost are paid
        final = equity * (1 - slip) * (1 - fee)
        rets[-1] = (1 + rets[-1]) * final / equity - 1
        trades.append(final / entry - 1)
    return rets, exposed, trades


def metrics(rets, trades=()):
    equity, peak, worst = 1.0, 1.0, 0.0
    for r in rets:
        equity *= 1 + r
        peak = max(peak, equity)
        worst = max(worst, 1 - equity / peak)
    mean = sum(rets) / len(rets)
    sd = math.sqrt(sum((r - mean) ** 2 for r in rets) / (len(rets) - 1))
    return {
        "net_return": equity - 1,
        "sharpe": mean / sd * math.sqrt(365) if sd else 0.0,
        "max_drawdown": worst,
        "trades": len(trades),
        "win_rate": sum(t > 0 for t in trades) / len(trades) if trades else None,
    }


def bootstrap_lower(xs, block=20, samples=5000, level=0.9875, seed=7):
    """Lower end of a two-sided block-bootstrap interval for the mean."""
    rng, n = random.Random(seed), len(xs)
    doubled = xs + xs[:block]
    prefix = [0.0]
    for x in doubled:
        prefix.append(prefix[-1] + x)
    blocks = math.ceil(n / block)
    means = sorted(
        sum(prefix[s + block] - prefix[s] for s in (rng.randrange(n) for _ in range(blocks))) / (blocks * block)
        for _ in range(samples))
    return means[int((1 - level) / 2 * samples)]


def evaluate(candles, rule, start, end):
    positions = [long for long, _ in strategies.run(rule, candles)]
    rets, exposed, trades = simulate(candles, positions, start, end, BASE)
    stress = metrics(simulate(candles, positions, start, end, STRESS)[0])
    hold_rets, _, hold_trades = simulate(candles, [True] * len(candles), start, end, BASE)
    exposure = sum(exposed) / len(exposed)
    excess = [r - exposure * h for r, h in zip(rets, hold_rets)]
    m, hold = metrics(rets, trades), metrics(hold_rets, hold_trades)
    m["exposure"] = exposure
    m["stress_net_return"] = stress["net_return"]
    m["excess_lower"] = bootstrap_lower(excess)
    checks = {
        "profit after costs": m["net_return"] > 0 and m["stress_net_return"] > 0,
        "Sharpe beats holding by 0.20": m["sharpe"] >= hold["sharpe"] + 0.20,
        "smaller drawdown than holding": m["max_drawdown"] < hold["max_drawdown"],
        "at least 20 trades": m["trades"] >= 20,
        "edge is statistically clear": m["excess_lower"] > 0,
    }
    return {"rule": m, "hold": hold, "checks": checks, "passes": all(checks.values())}
