"""Real orders: buy, sell, protective stop, and matching local records to what Alpaca says happened.

Rules that keep an order from being sent twice:
- an order's id is written to disk BEFORE it is sent;
- after an unclear answer we only look the order up, never resend it;
- while any order is unresolved, no new one is started for that coin.
"""
import json
import threading
import time
import uuid

from . import broker as brokers
from . import journal

LOCK = threading.RLock()
FEE = 0.0025       # estimate of Alpaca's taker fee, used for the sell side
MIN_ORDER = 10.0
STOP_SLACK = 0.995  # stop-limit: limit price sits 0.5% under the stop
GIVE_UP = 60        # seconds before an order Alpaca has never heard of is dropped


class TradeError(Exception):
    pass


def state():
    try:
        s = json.loads((journal.book() / "broker_state.json").read_text())
    except FileNotFoundError:
        s = {}
    for key, default in (("pending", {}), ("last_buy_key", {}), ("dollars", 0)):
        s.setdefault(key, default)
    return s


def save_state(s):
    path = journal.book() / "broker_state.json"
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(s))
    tmp.replace(path)


def set_dollars(x):
    value = journal._number(x, "Dollars per trade")
    if value < MIN_ORDER:
        raise TradeError(f"Dollars per trade must be at least ${MIN_ORDER:.0f}.")
    with LOCK:
        s = state()
        s["dollars"] = value
        save_state(s)


def _settle(b, cid, tries=10, pause=0.5):
    """Wait for an order to finish. Returns the order, which may still be open."""
    order = None
    for _ in range(tries):
        order = b.order(cid)
        if order and order["status"] in brokers.DONE:
            break
        time.sleep(pause)
    return order


def _filled(order):
    qty = float(order.get("filled_qty") or 0)
    return qty, float(order.get("filled_avg_price") or 0) if qty else 0.0


def buy(b, coin, rule, dollars, atr, signal, auto=False):
    dollars = journal._number(dollars, "Amount")
    if signal["stale"]:
        raise TradeError("Price data is not current, so no order was sent.")
    if dollars < MIN_ORDER:
        raise TradeError(f"The smallest order here is ${MIN_ORDER:.0f}.")
    with LOCK:
        sync(b, coin)
        s = state()
        if coin in s["pending"]:
            raise TradeError("An earlier buy is still unresolved. No new order was sent.")
        if journal.open_trade(coin):
            raise TradeError(f"You already have an open {coin} trade.")
        cash = b.cash()
        if dollars > cash:
            raise TradeError(f"Only ${cash:,.2f} is available at Alpaca.")
        cid = "mql-buy-" + uuid.uuid4().hex[:16]
        s["pending"][coin] = {"cid": cid, "rule": rule, "atr": atr, "before": b.holding(coin),
                              "signal": signal["action"], "why": signal["why"], "sent": time.time(), "auto": auto}
        s["last_buy_key"][coin] = signal["key"]
        save_state(s)
        try:
            b.submit(coin, "buy", cid, type="market", time_in_force="ioc", notional=f"{dollars:.2f}")
        except brokers.BrokerError:
            s["pending"].pop(coin)
            save_state(s)
            raise
        except brokers.Unknown:
            pass  # look it up below
        try:
            _settle(b, cid)
            sync(b, coin)
        except brokers.Unknown:
            pass
        trade = journal.open_trade(coin)
        if trade:
            return trade
        if coin in state()["pending"]:
            raise TradeError("Sent, but Alpaca has not confirmed it yet. Check your Alpaca account.")
        raise TradeError("Alpaca did not fill the order. Nothing was bought.")


def _resolve_buy(b, coin):
    s = state()
    p = s["pending"].get(coin)
    if not p:
        return
    order = b.order(p["cid"])
    if order is None:
        if time.time() - p["sent"] > GIVE_UP:
            s["pending"].pop(coin)
            save_state(s)
        return
    if order["status"] not in brokers.DONE:
        return
    qty, price = _filled(order)
    if qty and not any(t.get("buy_cid") == p["cid"] for t in journal.trades()):
        # Alpaca takes the buy fee out of the coins, so record what actually arrived.
        arrived = b.holding(coin) - p["before"]
        held = min(qty, arrived) if arrived > 0 else qty * (1 - FEE)
        stop = price - 2 * p["atr"]
        journal.add({"id": uuid.uuid4().hex[:8], "coin": coin, "rule": p["rule"], "opened": int(time.time()),
                     "buy_price": price, "dollars": round(qty * price, 2), "qty": held, "buy_fee": 0.0,
                     "stop": round(stop if stop > 0 else price * 0.9, 2), "signal_at_buy": p["signal"],
                     "why_at_buy": p["why"], "closed": None, "broker": True, "auto": p.get("auto", False), "buy_cid": p["cid"],
                     "left": held, "proceeds": 0.0, "fees": 0.0, "stop_cid": None, "sell_cid": None,
                     "sent": 0, "signal_at_sell": None})
    s["pending"].pop(coin)
    save_state(s)


def _book(t, order):
    """Add a finished sell order's fills to the trade and close it if nothing is left."""
    qty, price = _filled(order)
    t["left"] = max(0.0, t["left"] - qty)
    t["proceeds"] += qty * price
    t["fees"] += qty * price * FEE
    if t["left"] <= t["qty"] * 0.001:  # ignore dust left by rounding
        sold_value = t["proceeds"]
        pnl = sold_value - t["fees"] - t["dollars"]
        planned = (t["buy_price"] - t["stop"]) * t["qty"]
        t.update(closed=int(time.time()), sell_price=sold_value / max(t["qty"] - t["left"], 1e-12),
                 sell_fee=round(t["fees"], 2), pnl=round(pnl, 2), r=round(pnl / planned, 2),
                 signal_at_sell=t["signal_at_sell"] or "STOP")


def _resolve_sell(b, t, field):
    """field is 'sell_cid' or 'stop_cid'. Books the order once it has finished."""
    cid = t[field]
    order = b.order(cid)
    if order is None:
        if time.time() - t["sent"] > GIVE_UP:
            t[field] = None
            journal.replace(t)
        return
    if order["status"] in brokers.DONE:
        t[field] = None
        _book(t, order)
        journal.replace(t)


def _place_stop(b, t):
    qty = min(t["left"], b.holding(t["coin"]))
    if qty <= 0:
        return
    cid = "mql-stop-" + uuid.uuid4().hex[:16]
    t.update(stop_cid=cid, sent=time.time(), stop_error=None)
    journal.replace(t)
    try:
        b.submit(t["coin"], "sell", cid, type="stop_limit", time_in_force="gtc", qty=f"{int(qty * 1e9) / 1e9:.9f}",
                 stop_price=f"{t['stop']:.2f}", limit_price=f"{t['stop'] * STOP_SLACK:.2f}")
    except brokers.BrokerError as e:
        t.update(stop_cid=None, stop_error=str(e))
        journal.replace(t)
    except brokers.Unknown:
        pass  # sync looks it up


def sync(b, coin):
    """Bring local records in line with Alpaca, and make sure an open trade has a stop."""
    with LOCK:
        _resolve_buy(b, coin)
        t = journal.open_trade(coin)
        if not t or not t.get("broker"):
            return
        for field in ("sell_cid", "stop_cid"):
            if t[field]:
                _resolve_sell(b, t, field)
        if t["closed"] is None and not t["sell_cid"] and not t["stop_cid"]:
            _place_stop(b, t)


def sell(b, coin, signal_action):
    with LOCK:
        t = journal.open_trade(coin)
        if not t or not t.get("broker"):
            raise TradeError("There is no open Alpaca trade for this coin.")
        t["signal_at_sell"] = signal_action
        journal.replace(t)
        if t["sell_cid"]:
            _resolve_sell(b, t, "sell_cid")
            if t["closed"]:
                return t
            if t["sell_cid"]:
                raise TradeError("A sell is already on its way. No second order was sent.")
        if t["stop_cid"]:  # the stop holds the coins, so it has to be cancelled first
            order = b.order(t["stop_cid"])
            if order and order["status"] not in brokers.DONE:
                b.cancel(order["id"])
                order = _settle(b, t["stop_cid"])
            if order and order["status"] not in brokers.DONE:
                raise TradeError("Could not cancel the stop order yet. Try again in a moment.")
            if order is None and time.time() - t["sent"] <= GIVE_UP:
                raise TradeError("The stop order is still being confirmed. Try again in a minute.")
            t["stop_cid"] = None
            if order:
                _book(t, order)
            journal.replace(t)
            if t["closed"]:
                return t
        qty = min(t["left"], b.holding(coin))
        if qty <= 0:
            raise TradeError(f"Alpaca shows no {coin}. If you sold it elsewhere, log the sale by hand.")
        cid = "mql-sell-" + uuid.uuid4().hex[:16]
        t.update(sell_cid=cid, sent=time.time())
        journal.replace(t)
        try:
            b.submit(coin, "sell", cid, type="market", time_in_force="ioc", qty=f"{int(qty * 1e9) / 1e9:.9f}")
        except brokers.BrokerError:
            t["sell_cid"] = None
            journal.replace(t)
            _place_stop(b, t)
            raise
        except brokers.Unknown:
            pass
        try:
            _settle(b, cid)
            _resolve_sell(b, t, "sell_cid")
            if t["closed"] is None and not t["sell_cid"]:
                _place_stop(b, t)
        except brokers.Unknown:
            pass
        if t["closed"] is None:
            raise TradeError("The sale is not complete. Check your Alpaca account.")
        return t
