"""The four predeclared rules. Each value at index i uses only candles 0..i (all closed)."""

NAMES = {
    "trend": "Trend (200-day average)",
    "breakout": "Breakout (20-day high / 10-day low)",
    "dip": "Dip in an uptrend (2-day RSI)",
    "momentum": "Momentum (90 days)",
}
WARMUP = 200


def sma(xs, n, i):
    return sum(xs[i - n + 1:i + 1]) / n


def rsi2(closes, i):
    """Simple two-change RSI."""
    a, b = closes[i - 1] - closes[i - 2], closes[i] - closes[i - 1]
    up, down = max(a, 0) + max(b, 0), max(-a, 0) + max(-b, 0)
    return 50.0 if up + down == 0 else 100.0 * up / (up + down)


def step(rule, candles, closes, i, long):
    """Return (should be long after candle i closes, plain-English reason)."""
    c = closes[i]
    if rule == "trend":
        avg = sma(closes, 200, i)
        above = c > avg
        return above, f"Close {c:,.2f} is {'above' if above else 'at or below'} the 200-day average {avg:,.2f}."
    if rule == "breakout":
        if long:
            low = min(k["low"] for k in candles[i - 10:i])
            stay = c >= low
            return stay, f"Close {c:,.2f} is {'holding above' if stay else 'below'} the prior 10-day low {low:,.2f}."
        high = max(k["high"] for k in candles[i - 20:i])
        go = c > high
        return go, f"Close {c:,.2f} is {'above' if go else 'not above'} the prior 20-day high {high:,.2f}."
    if rule == "dip":
        if long:
            avg = sma(closes, 5, i)
            stay = c <= avg
            return stay, f"Close {c:,.2f} is {'still under' if stay else 'back above'} the 5-day average {avg:,.2f}."
        r, avg = rsi2(closes, i), sma(closes, 200, i)
        go = r < 10 and c > avg
        return go, f"2-day RSI is {r:.0f} (buys under 10) and close is {'above' if c > avg else 'below'} the 200-day average."
    if rule == "momentum":
        then = closes[i - 90]
        up = c > then
        return up, f"Close is {(c / then - 1) * 100:+.1f}% versus 90 days ago."
    raise ValueError(rule)


def run(rule, candles):
    """Position (bool) and reason after each closed candle."""
    closes = [k["close"] for k in candles]
    out, long = [], False
    for i in range(len(candles)):
        if i < WARMUP - 1:
            out.append((False, "Not enough history yet."))
            continue
        long, why = step(rule, candles, closes, i, long)
        out.append((long, why))
    return out


def action(states, i):
    now, before = states[i][0], states[i - 1][0] if i else False
    if now:
        return "HOLD" if before else "BUY"
    return "SELL" if before else "WAIT"
