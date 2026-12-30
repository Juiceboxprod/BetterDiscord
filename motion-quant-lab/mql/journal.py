"""Local record of the real trades you placed yourself, plus the forward signal log.
Nothing here talks to an exchange."""
import json
import math
import os
import pathlib
import threading
import time
import uuid

from . import strategies

LOCK = threading.Lock()


def home():
    p = pathlib.Path(os.environ.get("MQL_HOME", pathlib.Path.home() / ".motion-quant-lab"))
    p.mkdir(parents=True, exist_ok=True)
    return p


def book():
    """Practice keys get their own records, so practice results never mix with real ones."""
    try:
        practice = json.loads((home() / "alpaca.json").read_text()).get("paper", False)
    except FileNotFoundError:
        practice = False
    path = home() / "practice" if practice else home()
    path.mkdir(exist_ok=True)
    return path


def _file():
    return book() / "trades.json"


def trades():
    try:
        return json.loads(_file().read_text())
    except FileNotFoundError:
        return []


def _save(rows):
    tmp = _file().with_suffix(".tmp")
    tmp.write_text(json.dumps(rows, indent=1))
    tmp.replace(_file())


def add(trade):
    with LOCK:
        _save(trades() + [trade])


def replace(trade):
    with LOCK:
        _save([trade if t["id"] == trade["id"] else t for t in trades()])


def open_trade(coin):
    return next((t for t in trades() if t["coin"] == coin and t["closed"] is None), None)


def _number(x, name, allow_zero=False):
    try:
        v = float(x)
    except (TypeError, ValueError):
        raise ValueError(f"{name} must be a number.")
    if not math.isfinite(v) or v < 0 or (v == 0 and not allow_zero):
        raise ValueError(f"{name} must be {'zero or more' if allow_zero else 'above zero'}.")
    return v


def log_buy(coin, rule, price, dollars, fee, stop, signal):
    """dollars is what the coins cost before the fee."""
    price, dollars = _number(price, "Price"), _number(dollars, "Amount")
    fee, stop = _number(fee, "Fee", True), _number(stop, "Stop")
    if stop >= price:
        raise ValueError("Stop must be below your buy price.")
    with LOCK:
        rows = trades()
        if any(t["coin"] == coin and t["closed"] is None for t in rows):
            raise ValueError(f"You already have an open {coin} trade. Log the sell first.")
        t = {"id": uuid.uuid4().hex[:8], "coin": coin, "rule": rule, "opened": int(time.time()),
             "buy_price": price, "dollars": dollars, "qty": dollars / price, "buy_fee": fee, "stop": stop,
             "signal_at_buy": signal["action"], "why_at_buy": signal["why"], "closed": None}
        rows.append(t)
        _save(rows)
    return t


def log_sell(trade_id, price, fee, signal_action):
    price, fee = _number(price, "Price"), _number(fee, "Fee", True)
    with LOCK:
        rows = trades()
        t = next((t for t in rows if t["id"] == trade_id and t["closed"] is None), None)
        if t is None:
            raise ValueError("That trade is not open.")
        pnl = t["qty"] * price - fee - t["dollars"] - t["buy_fee"]
        planned = (t["buy_price"] - t["stop"]) * t["qty"]
        t.update(closed=int(time.time()), sell_price=price, sell_fee=fee, pnl=round(pnl, 2),
                 r=round(pnl / planned, 2), signal_at_sell=signal_action)
        _save(rows)
    return t


def stats():
    rows = trades()
    done = [t for t in rows if t["closed"] is not None]
    streak = 0
    for t in reversed(done):
        if t["signal_at_buy"] != "BUY" or t["signal_at_sell"] != "SELL":
            break
        streak += 1
    return {"closed": len(done), "wins": sum(t["pnl"] > 0 for t in done),
            "total_pnl": round(sum(t["pnl"] for t in done), 2), "streak": streak}


def record_forward(coin, candles, price, now):
    """Append each rule's call once per closed day. Only called with current data; never backfilled."""
    path = home() / "forward_log.jsonl"
    day = candles[-1]["date"]
    with LOCK:
        seen = path.exists() and any(
            json.loads(line)["coin"] == coin and json.loads(line)["candle"] == day
            for line in path.read_text().splitlines() if line)
        if seen:
            return False
        calls = {}
        for rule in strategies.NAMES:
            states = strategies.run(rule, candles)
            calls[rule] = strategies.action(states, len(candles) - 1)
        with open(path, "a") as fh:
            fh.write(json.dumps({"logged": int(now), "coin": coin, "candle": day,
                                 "price_when_logged": price, "calls": calls}) + "\n")
    return True


def forward_count():
    path = home() / "forward_log.jsonl"
    return len(path.read_text().splitlines()) if path.exists() else 0
