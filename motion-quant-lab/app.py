"""Motion Quant Lab: a local signal monitor, real-trade journal and Alpaca order button."""
import json
import pathlib
import sys
import threading
import time
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

from mql import advice, broker, data, journal, strategies, trader

ROOT = pathlib.Path(__file__).resolve().parent
PORT = 8765
TYPES = {"/": ("index.html", "text/html"), "/app.js": ("app.js", "text/javascript"),
         "/style.css": ("style.css", "text/css")}
_cache = {}
AUTO = {"on": False, "rule": "trend", "note": ""}   # always off when the app starts


def cached(key, ttl, fn):
    hit = _cache.get(key)
    if hit and time.time() - hit[0] < ttl:
        return hit[1]
    value = fn()
    _cache[key] = (time.time(), value)
    return value


def market(coin):
    """(candles, quote, error). Failures give no data, never made-up data."""
    now = time.time()
    try:
        candles = cached(("candles", coin, int(now // 86400)), 600, lambda: data.candles(coin))
        quote = cached(("ticker", coin), 10, lambda: data.ticker(coin))
        return candles, quote, None
    except Exception as exc:  # network, HTTP or format errors all mean "no data"
        return [], None, f"Could not load Coinbase data: {exc}"


def account():
    """What the screen needs to know about the Alpaca connection. Never includes keys."""
    out = {"connected": False, "cash": None, "paper": False, "error": None,
           "dollars": trader.state()["dollars"], "auto": AUTO["on"], "auto_rule": AUTO["rule"], "note": AUTO["note"]}
    b = broker.load()
    if b:
        out.update(connected=True, paper=b.paper)
        try:
            out["cash"] = cached(("cash", b.base), 10, b.cash)
        except (broker.BrokerError, broker.Unknown) as exc:
            out["error"] = str(exc)
    return out


def place(side, coin, rule, dollars=None, auto=False):
    """Send one real order. A sale is judged by the rule the trade was opened with."""
    b = broker.load()
    if not b:
        raise trader.TradeError("No Alpaca account is connected. Run: python3 connect.py")
    trade = journal.open_trade(coin)
    rule = trade["rule"] if trade else rule
    candles, quote, _ = market(coin)
    signal = advice.advise(rule, candles, quote, time.time(), trade)
    try:
        if side == "buy":
            if signal["stale"]:
                raise trader.TradeError("Price data is not current, so no order was sent.")
            return trader.buy(b, coin, rule, dollars, advice.atr(candles), signal, auto)
        return trader.sell(b, coin, signal["action"])
    finally:
        _cache.pop(("cash", b.base), None)


def auto_step():
    """One pass of auto trading: sync, then act on each coin's signal."""
    b = broker.load()
    if not b:
        AUTO["on"] = False
        return
    if AUTO["on"] and b.headers["APCA-API-KEY-ID"] != AUTO.get("key"):
        AUTO.update(on=False, note="The Alpaca keys changed, so auto trading turned off.")
    for coin in data.PRODUCTS:
        try:
            trader.sync(b, coin)
            if not AUTO["on"]:
                continue
            trade = journal.open_trade(coin)
            rule = trade["rule"] if trade else AUTO["rule"]
            candles, quote, _ = market(coin)
            signal = advice.advise(rule, candles, quote, time.time(), trade)
            if trade and trade.get("auto") and signal["action"] == "SELL":
                place("sell", coin, rule)
                AUTO["note"] = f"Auto sold {coin} at {time.strftime('%H:%M')}."
            elif not trade and signal["action"] == "BUY":
                s = trader.state()
                # One buy per coin per signal, so a stopped-out trade is not bought straight back.
                if s["last_buy_key"].get(coin) != signal["key"]:
                    place("buy", coin, rule, s["dollars"], auto=True)
                    AUTO["note"] = f"Auto bought {coin} at {time.strftime('%H:%M')}."
        except (trader.TradeError, broker.BrokerError, broker.Unknown, ValueError) as exc:
            AUTO["note"] = f"{coin}: {exc}"


def auto_loop(stop):
    while not stop.wait(20):
        try:
            auto_step()
        except Exception as exc:  # keep watching; show the problem
            AUTO["note"] = f"Auto trading error: {exc}"


def state(coin, rule):
    now = time.time()
    candles, quote, error = market(coin)
    trade = journal.open_trade(coin)
    signal = advice.advise(rule, candles, quote, now, trade)
    if error:
        signal["why"] = [error, "No signal without data."]
    if candles and not advice.stale_reason(candles, quote, now):
        journal.record_forward(coin, candles, quote[0], now)
    return {
        "coin": coin, "rule": rule, "signal": signal, "source": data.SOURCE,
        "price": quote[0] if quote else None,
        "quote_age": int(now - quote[1]) if quote else None,
        "chart": [{"date": c["date"], "close": c["close"]} for c in candles[-180:]],
        "markers": advice.markers(rule, candles) if len(candles) > strategies.WARMUP else [],
        "trade": journal.open_trade(coin),
        "account": account(),
        "trades": journal.trades()[::-1][:30],
        "stats": journal.stats(),
        "forward_days": journal.forward_count(),
    }


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def local(self):
        """Reject other host names (DNS rebinding)."""
        port = self.server.server_address[1]
        return self.headers.get("Host") in (f"127.0.0.1:{port}", f"localhost:{port}")

    def send(self, code, body, kind="application/json"):
        if not isinstance(body, bytes):
            body = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", kind + "; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if not self.local():
            return self.send(403, {"error": "forbidden"})
        url = urlparse(self.path)
        if url.path in TYPES:
            name, kind = TYPES[url.path]
            return self.send(200, (ROOT / "web" / name).read_bytes(), kind)
        if url.path == "/api/state":
            q = parse_qs(url.query)
            coin, rule = q.get("coin", ["BTC"])[0], q.get("rule", ["trend"])[0]
            if coin not in data.PRODUCTS or rule not in strategies.NAMES:
                return self.send(400, {"error": "unknown coin or rule"})
            return self.send(200, state(coin, rule))
        if url.path == "/api/evidence":
            return self.send(200, (ROOT / "research" / "results.json").read_bytes())
        self.send(404, {"error": "not found"})

    def do_POST(self):
        # The custom header cannot be sent cross-site without a preflight, which this server refuses.
        if not self.local() or self.headers.get("X-MQL") != "1":
            return self.send(403, {"error": "forbidden"})
        try:
            body = json.loads(self.rfile.read(min(int(self.headers.get("Content-Length", 0)), 10000)))
            if self.path == "/api/auto":
                if body["on"]:
                    if not broker.load():
                        raise ValueError("Connect Alpaca first.")
                    if body["rule"] not in strategies.NAMES:
                        raise ValueError("Unknown rule.")
                    trader.set_dollars(body["dollars"])
                    AUTO.update(on=True, rule=body["rule"], note="Auto trading is on.",
                                key=broker.load().headers["APCA-API-KEY-ID"])
                else:
                    AUTO.update(on=False, note="Auto trading is off. Stop orders stay at Alpaca.")
                return self.send(200, {"on": AUTO["on"]})
            coin, rule = body["coin"], body["rule"]
            if coin not in data.PRODUCTS or rule not in strategies.NAMES:
                raise ValueError("Unknown coin or rule.")
            if self.path == "/api/order":
                if body["side"] not in ("buy", "sell"):
                    raise ValueError("Unknown order side.")
                if body["side"] == "buy":
                    trader.set_dollars(body["dollars"])
                return self.send(200, place(body["side"], coin, rule, body.get("dollars")))
            trade = journal.open_trade(coin)
            candles, quote, _ = market(coin)
            signal = advice.advise(rule, candles, quote, time.time(), trade)
            if self.path == "/api/buy":
                out = journal.log_buy(coin, rule, body.get("price"), body.get("dollars"),
                                      body.get("fee"), body.get("stop"), signal)
            elif self.path == "/api/sell":
                if not trade:
                    raise ValueError("No open trade.")
                if trade.get("broker"):
                    b = broker.load()
                    if not b or b.holding(coin) > 0:
                        raise ValueError("This trade is at Alpaca. Use the SELL NOW button.")
                # Judge the exit by the rule the trade was opened with.
                signal = advice.advise(trade["rule"], candles, quote, time.time(), trade)
                out = journal.log_sell(trade["id"], body.get("price"), body.get("fee"), signal["action"])
            else:
                return self.send(404, {"error": "not found"})
            self.send(200, out)
        except (ValueError, KeyError, TypeError, trader.TradeError, broker.BrokerError, broker.Unknown) as exc:
            self.send(400, {"error": str(exc)})


def serve(port=PORT, open_browser=True):
    try:
        server = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    except OSError:
        sys.exit(f"Port {port} is busy. Motion Quant Lab may already be running: http://127.0.0.1:{port}")
    url = f"http://127.0.0.1:{port}"
    print(f"Motion Quant Lab is running at {url}\nClose this window (or press Control-C) to stop.")
    if open_browser:
        threading.Timer(0.5, webbrowser.open, [url]).start()
    stop = threading.Event()
    threading.Thread(target=auto_loop, args=(stop,), daemon=True).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print()


if __name__ == "__main__":
    serve()
