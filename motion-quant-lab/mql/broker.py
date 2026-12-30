"""Minimal Alpaca Trading API client (spot crypto). Keys stay in a local file on this computer."""
import json
import os
import urllib.error
import urllib.parse
import urllib.request

from . import journal

URLS = {False: "https://api.alpaca.markets", True: "https://paper-api.alpaca.markets"}
SYMBOLS = {"BTC": "BTC/USD", "ETH": "ETH/USD"}
DONE = {"filled", "canceled", "expired", "rejected", "done_for_day", "replaced"}


class BrokerError(Exception):
    """Alpaca answered with an error, so the request did not take effect."""

    def __init__(self, status, message):
        super().__init__(f"Alpaca: {message}")
        self.status = status


class Unknown(Exception):
    """No clear answer. An order may or may not have been accepted."""


def key_file():
    return journal.home() / "alpaca.json"


def save_keys(key, secret, paper=False):
    path = key_file()
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as fh:
        json.dump({"key": key, "secret": secret, "paper": paper}, fh)
    os.chmod(path, 0o600)


def load():
    """A connected Broker, or None when no keys have been saved."""
    try:
        c = json.loads(key_file().read_text())
    except FileNotFoundError:
        return None
    return Broker(c["key"], c["secret"], c.get("paper", False))


class Broker:
    def __init__(self, key, secret, paper=False):
        self.paper = paper
        self.base = URLS[paper]
        self.headers = {"APCA-API-KEY-ID": key, "APCA-API-SECRET-KEY": secret, "Content-Type": "application/json"}

    def request(self, method, path, body=None):
        req = urllib.request.Request(self.base + path, method=method, headers=self.headers,
                                     data=json.dumps(body).encode() if body else None)
        try:
            with urllib.request.urlopen(req, timeout=15) as r:
                raw = r.read()
                return json.loads(raw) if raw else None
        except urllib.error.HTTPError as e:
            if e.code >= 500:
                raise Unknown(f"Alpaca server error {e.code}.")
            try:
                message = json.load(e)["message"]
            except (ValueError, KeyError, TypeError):
                message = f"error {e.code}"
            raise BrokerError(e.code, message)
        except (OSError, ValueError) as e:
            raise Unknown(f"No clear answer from Alpaca: {e}")

    def account(self):
        return self.request("GET", "/v2/account")

    def cash(self):
        a = self.account()
        return float(a.get("non_marginable_buying_power") or a["cash"])

    def holding(self, coin):
        want = SYMBOLS[coin].replace("/", "")
        for p in self.request("GET", "/v2/positions"):
            if p["symbol"].replace("/", "") == want:
                return float(p["qty"])
        return 0.0

    def submit(self, coin, side, client_order_id, **extra):
        return self.request("POST", "/v2/orders", dict(
            symbol=SYMBOLS[coin], side=side, client_order_id=client_order_id, **extra))

    def order(self, client_order_id):
        """The order, or None if Alpaca never received it."""
        q = urllib.parse.urlencode({"client_order_id": client_order_id})
        try:
            return self.request("GET", f"/v2/orders:by_client_order_id?{q}")
        except BrokerError as e:
            if e.status == 404:
                return None
            raise

    def cancel(self, order_id):
        try:
            self.request("DELETE", f"/v2/orders/{order_id}")
        except BrokerError as e:
            if e.status not in (404, 422):  # already gone or already finished
                raise
