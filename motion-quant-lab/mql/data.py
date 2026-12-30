"""Live market data from Coinbase's public API (no account or key)."""
import datetime as dt
import json
import time
import urllib.request

API = "https://api.exchange.coinbase.com/products/"
PRODUCTS = {"BTC": "BTC-USD", "ETH": "ETH-USD"}
SOURCE = "Coinbase Exchange public API"
DAY = 86400


def _get(path):
    req = urllib.request.Request(API + path, headers={"User-Agent": "market-data-client"})
    with urllib.request.urlopen(req, timeout=10) as r:
        return json.load(r)


def parse_candles(raw, now):
    """Coinbase rows are [time, low, high, open, close, volume], newest first.
    Today's still-forming candle is dropped."""
    today = int(now // DAY * DAY)
    out = {}
    for t, low, high, opn, close, _vol in raw:
        if t < today:
            day = dt.datetime.fromtimestamp(t, dt.timezone.utc).date().isoformat()
            out[t] = {"date": day, "t": t, "open": float(opn), "high": float(high),
                      "low": float(low), "close": float(close)}
    return [out[t] for t in sorted(out)]


def candles(coin, now=None):
    """About 600 closed daily candles (two requests of up to 300)."""
    now = now or time.time()
    today = int(now // DAY * DAY)
    iso = lambda t: dt.datetime.fromtimestamp(t, dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    raw = []
    for k in range(2):
        end = today - k * 300 * DAY
        raw += _get(f"{PRODUCTS[coin]}/candles?granularity={DAY}&start={iso(end - 299 * DAY)}&end={iso(end)}")
    return parse_candles(raw, now)


def ticker(coin):
    """(price, unix time of that trade)."""
    j = _get(f"{PRODUCTS[coin]}/ticker")
    stamp = j["time"].split(".")[0].rstrip("Z") + "+00:00"
    return float(j["price"]), dt.datetime.fromisoformat(stamp).timestamp()
