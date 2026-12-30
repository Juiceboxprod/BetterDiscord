import os
import pathlib
import stat
import sys
import tempfile
import time
import unittest
import urllib.parse

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent))
import app  # noqa: E402
from mql import broker, data, journal, trader  # noqa: E402
from test_app import series  # noqa: E402

SIGNAL = {"action": "BUY", "why": ["test"], "stale": False, "key": "d-BUY"}


class Fake(broker.Broker):
    """Stands in for Alpaca at the HTTP request level."""

    def __init__(self, price=100.0):
        super().__init__("k", "s")
        self.price, self.cash_, self.held, self.orders = price, 1000.0, 0.0, {}
        self.fail_after_accept = self.reject = False
        self.submitted = []

    def request(self, method, path, body=None):
        if path == "/v2/account":
            return {"cash": str(self.cash_)}
        if path == "/v2/positions":
            return [{"symbol": "BTCUSD", "qty": str(self.held)}] if self.held else []
        if method == "POST":
            if self.reject:
                raise broker.BrokerError(403, "rejected")
            self.submitted.append(body)
            o = dict(body, id=body["client_order_id"], status="new", filled_qty="0")
            self.orders[o["id"]] = o
            if body["type"] == "market":
                self.fill(o)
            if self.fail_after_accept:
                self.fail_after_accept = False
                raise broker.Unknown("timeout")
            return o
        if method == "DELETE":
            self.orders[path.rsplit("/", 1)[1]]["status"] = "canceled"
            return None
        cid = urllib.parse.parse_qs(path.split("?")[1])["client_order_id"][0]
        if cid not in self.orders:
            raise broker.BrokerError(404, "not found")
        return self.orders[cid]

    def fill(self, o):
        if o["side"] == "buy":
            qty = float(o["notional"]) / self.price
            self.held += qty * 0.9975
            self.cash_ -= float(o["notional"])
        else:
            qty = float(o["qty"])
            self.held = max(0.0, self.held - qty)
            self.cash_ += qty * self.price
        o.update(status="filled", filled_qty=str(qty), filled_avg_price=str(self.price))

    def stops(self):
        return [o for o in self.orders.values() if o["type"] == "stop_limit" and o["status"] == "new"]


class Trading(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        os.environ["MQL_HOME"] = self.tmp.name
        self.b = Fake()

    def tearDown(self):
        del os.environ["MQL_HOME"]
        self.tmp.cleanup()

    def buy(self, dollars=200):
        return trader.buy(self.b, "BTC", "trend", dollars, 5.0, SIGNAL)

    def test_buy_records_what_arrived_and_leaves_a_stop(self):
        t = self.buy()
        self.assertAlmostEqual(t["qty"], 1.995)
        self.assertEqual(t["stop"], 90.0)
        trader.sync(self.b, "BTC")
        self.assertEqual(len(self.b.stops()), 1)
        self.assertEqual(self.b.stops()[0]["stop_price"], "90.00")

    def test_sell_cancels_stop_and_closes(self):
        self.buy()
        self.b.price = 110.0
        t = trader.sell(self.b, "BTC", "SELL")
        self.assertAlmostEqual(t["pnl"], round(1.995 * 110 * 0.9975 - 200, 2))
        self.assertEqual((self.b.stops(), self.b.held), ([], 0.0))

    def test_sells_only_what_this_app_bought(self):
        self.b.held = 3.0  # coins the user already owned
        self.buy()
        trader.sell(self.b, "BTC", "SELL")
        self.assertAlmostEqual(self.b.held, 3.0)

    def test_lost_reply_does_not_double_buy(self):
        self.b.fail_after_accept = True
        self.buy()
        self.assertEqual(sum(o["side"] == "buy" for o in self.b.submitted), 1)
        with self.assertRaises(trader.TradeError):
            self.buy()
        self.assertEqual(len(journal.trades()), 1)

    def test_lost_reply_does_not_double_sell(self):
        self.buy()
        self.b.fail_after_accept = True
        t = trader.sell(self.b, "BTC", "SELL")
        self.assertIsNotNone(t["closed"])
        self.assertEqual(sum(o["side"] == "sell" and o["type"] == "market" for o in self.b.submitted), 1)

    def test_stop_filled_while_away_is_recorded(self):
        self.buy()
        self.b.price = 89.8
        self.b.fill(self.b.stops()[0])
        trader.sync(self.b, "BTC")
        t = journal.trades()[0]
        self.assertEqual(t["signal_at_sell"], "STOP")
        self.assertLess(t["pnl"], 0)

    def test_refusals_send_nothing(self):
        for dollars, signal in ((5, SIGNAL), (5000, SIGNAL), (100, dict(SIGNAL, stale=True))):
            with self.assertRaises(trader.TradeError):
                trader.buy(self.b, "BTC", "trend", dollars, 5.0, signal)
        self.assertEqual(self.b.submitted, [])
        self.b.reject = True
        with self.assertRaises(broker.BrokerError):
            self.buy()
        self.assertEqual((journal.trades(), trader.state()["pending"]), ([], {}))

    def test_keys_are_private(self):
        broker.save_keys("a", "b")
        self.assertEqual(stat.S_IMODE(broker.key_file().stat().st_mode), 0o600)
        self.assertNotIn("secret", str(app.AUTO))

    def test_practice_and_real_records_stay_apart(self):
        broker.save_keys("a", "b", paper=True)
        self.buy()
        self.assertEqual(len(journal.trades()), 1)
        broker.save_keys("a", "b", paper=False)
        self.assertEqual((journal.trades(), trader.state()["last_buy_key"]), ([], {}))

    def test_auto_leaves_your_own_buys_and_stops_on_new_keys(self):
        real = broker.load, data.candles, data.ticker, app.advice.advise
        broker.load = lambda: self.b
        data.candles = lambda coin: series(now=int(time.time()))
        data.ticker = lambda coin: (100.0, time.time())
        app.advice.advise = lambda rule, c, q, now, trade=None: dict(SIGNAL, action="SELL" if trade else "WAIT")
        app._cache.clear()
        try:
            self.buy()  # bought by hand
            app.AUTO.update(on=True, rule="trend", key="k")
            app.auto_step()
            self.assertIsNone(journal.trades()[0]["closed"])
            app.AUTO["key"] = "other"
            app.auto_step()
            self.assertFalse(app.AUTO["on"])
        finally:
            app.AUTO["on"] = False
            broker.load, data.candles, data.ticker, app.advice.advise = real

    def test_auto_is_off_at_start_and_buys_once(self):
        self.assertFalse(app.AUTO["on"])
        real = broker.load, data.candles, data.ticker, app.advice.advise
        broker.load = lambda: self.b
        data.candles = lambda coin: series(now=int(time.time()))
        data.ticker = lambda coin: (100.0, time.time())
        app.advice.advise = lambda rule, c, q, now, trade=None: dict(SIGNAL, action="HOLD" if trade else "BUY")
        app._cache.clear()
        try:
            trader.set_dollars(100)
            app.auto_step()
            self.assertEqual(self.b.submitted, [])  # off: nothing is bought
            app.AUTO.update(on=True, rule="trend", key="k")
            app.auto_step()
            trader.sell(self.b, "BTC", "SELL")
            app.auto_step()  # same signal: must not buy BTC back
            buys = [o["symbol"] for o in self.b.submitted if o["side"] == "buy"]
            self.assertEqual(buys.count("BTC/USD"), 1)
        finally:
            app.AUTO["on"] = False
            broker.load, data.candles, data.ticker, app.advice.advise = real


if __name__ == "__main__":
    unittest.main()
