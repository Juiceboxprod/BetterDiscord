"""Turn candles, a live quote and any open real trade into one signal."""
from . import strategies

QUOTE_MAX_AGE = 120   # seconds
ROUND_TRIP = 0.01     # 0.5% cost per side


def stale_reason(candles, quote, now):
    today = int(now // 86400 * 86400)
    if len(candles) < strategies.WARMUP + 1:
        return "Not enough price history."
    if candles[-1]["t"] != today - 86400:
        return f"Daily data is out of date (last closed day {candles[-1]['date']})."
    recent = candles[-(strategies.WARMUP + 1):]
    if any(b["t"] - a["t"] != 86400 for a, b in zip(recent, recent[1:])):
        return "Daily data has gaps."
    if quote is None:
        return "No live price."
    if now - quote[1] > QUOTE_MAX_AGE:
        return f"Live price is {int(now - quote[1])} seconds old."
    return None


def atr(candles, n=14):
    tr = [max(b["high"] - b["low"], abs(b["high"] - a["close"]), abs(b["low"] - a["close"]))
          for a, b in zip(candles[-n - 1:-1], candles[-n:])]
    return sum(tr) / len(tr)


def suggest(price, stop, bankroll, risk_pct):
    """Dollars to spend so that a fill at the stop, plus costs, loses about risk_pct of bankroll."""
    if not (bankroll > 0 and 0 < risk_pct <= 100 and 0 < stop < price):
        return None
    loss_fraction = (price - stop) / price + ROUND_TRIP
    dollars = min(bankroll, bankroll * risk_pct / 100 / loss_fraction)
    return {"dollars": round(dollars, 2), "loss_at_stop": round(dollars * loss_fraction, 2)}


def advise(rule, candles, quote, now, trade=None):
    """trade is the user's open real position in this coin, or None.
    A stop breach is reported whenever the live quote is fresh, even if daily data is not."""
    fresh_quote = quote is not None and now - quote[1] <= QUOTE_MAX_AGE
    if trade and fresh_quote and quote[0] <= trade["stop"]:
        return {"action": "SELL", "why": [f"Price {quote[0]:,.2f} is at or below your stop {trade['stop']:,.2f}."],
                "stale": False, "stop": trade["stop"], "key": f"stop-{trade['id']}"}
    problem = stale_reason(candles, quote, now)
    if problem:
        return {"action": "WAIT", "why": [problem, "No signal until the data is current."],
                "stale": True, "stop": None, "key": "stale"}
    states = strategies.run(rule, candles)
    i = len(candles) - 1
    action, why = strategies.action(states, i), [states[i][1]]
    long = states[i][0]
    if trade:
        action = "HOLD" if long else "SELL"
        why.append(f"You are in. Your stop is {trade['stop']:,.2f}." if long
                   else "You are in, but this rule is now out.")
    elif action == "HOLD":
        why.append("The rule bought on an earlier day. You have no trade here.")
    elif action == "SELL":
        why.append("The rule just exited. You have nothing to sell here.")
    stop = trade["stop"] if trade else round(quote[0] - 2 * atr(candles), 2)
    return {"action": action, "why": why, "stale": False, "stop": stop,
            "key": f"{candles[-1]['date']}-{action}"}


def markers(rule, candles):
    """Historical rule changes. Decided at a close, shown on the next day (the earliest fill)."""
    states = strategies.run(rule, candles)
    out = []
    for i in range(strategies.WARMUP, len(candles) - 1):
        a = strategies.action(states, i)
        if a in ("BUY", "SELL"):
            out.append({"date": candles[i + 1]["date"], "side": a, "price": candles[i + 1]["open"]})
    return out
