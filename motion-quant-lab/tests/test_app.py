import json
import math
import os
import pathlib
import sys
import tempfile
import threading
import time
import unittest
import urllib.error
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent))
import app  # noqa: E402
from mql import advice, backtest, data, journal, strategies  # noqa: E402

DAY = 86400
NOW = 1_800_000_000 // DAY * DAY + 3600


def series(n=600, now=NOW, drift=0.001):
    today = now // DAY * DAY
    out, price = [], 100.0
    for i in range(n):
        t = today - (n - i) * DAY
        close = price * (1 + drift + 0.04 * math.sin(i / 7) * math.cos(i / 31))
        out.append({"date": time.strftime("%Y-%m-%d", time.gmtime(t)), "t": t, "open": price,
                    "high": max(price, close) * 1.01, "low": min(price, close) * 0.99, "close": close})
        price = close
    return out


class Rules(unittest.TestCase):
    def test_no_lookahead(self):
        full = series()
        for rule in strategies.NAMES:
            whole = strategies.run(rule, full)
            for cut in (200, 251, 400, 599):
                self.assertEqual(whole[:cut], strategies.run(rule, full[:cut]), rule)

    def test_fill_is_next_open_with_costs(self):
        k = [{"open": o, "close": c} for o, c in [(10, 10), (20, 22), (30, 30)]]
        rets, _, trades = backtest.simulate(k, [True, False, False], 1, 3, (0.01, 0.0))
        self.assertAlmostEqual(math.prod(1 + r for r in rets), 0.99 * 0.99 * 30 / 20)
        self.assertEqual(len(trades), 1)

    def test_drawdown(self):
        self.assertAlmostEqual(backtest.metrics([0.1, -0.5, 0.2])["max_drawdown"], 0.5)


class Signals(unittest.TestCase):
    def test_partial_day_is_dropped(self):
        today = NOW // DAY * DAY
        raw = [[today, 1, 2, 1, 2, 0], [today - DAY, 1, 2, 1, 2, 0]]
        self.assertEqual([c["t"] for c in data.parse_candles(raw, NOW)], [today - DAY])

    def test_stale_data_means_wait(self):
        k = series()
        for quote in (None, (100.0, NOW - 600)):
            self.assertEqual(advice.advise("trend", k, quote, NOW)["action"], "WAIT")
        self.assertTrue(advice.advise("trend", k, (100.0, NOW), NOW + 3 * DAY)["stale"])
        gap = k[:-50] + k[-49:]
        self.assertIn("gaps", advice.stale_reason(gap, (100.0, NOW), NOW))

    def test_stop_beats_everything_but_needs_a_fresh_price(self):
        trade = {"id": "x", "stop": 90.0}
        self.assertEqual(advice.advise("trend", [], (89.0, NOW), NOW, trade)["action"], "SELL")
        self.assertEqual(advice.advise("trend", [], (89.0, NOW - 999), NOW, trade)["action"], "WAIT")

    def test_position_aware(self):
        k = series()
        long = strategies.run("trend", k)[-1][0]
        got = advice.advise("trend", k, (1e9, NOW), NOW, {"id": "x", "stop": 1.0})["action"]
        self.assertEqual(got, "HOLD" if long else "SELL")

    def test_size_risks_the_chosen_amount(self):
        s = advice.suggest(100, 90, 1000, 2)
        self.assertAlmostEqual(s["loss_at_stop"], 20, places=1)
        self.assertLessEqual(advice.suggest(100, 99.9, 1000, 50)["dollars"], 1000)
        self.assertIsNone(advice.suggest(100, 110, 1000, 2))

    def test_markers_use_next_open(self):
        k = series()
        opens = {c["date"]: c["open"] for c in k}
        marks = advice.markers("breakout", k)
        self.assertTrue(marks)
        self.assertTrue(all(m["price"] == opens[m["date"]] for m in marks))


class JournalAndServer(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        os.environ["MQL_HOME"] = self.tmp.name
        app._cache.clear()
        self.real = data.candles, data.ticker
        now = int(time.time())
        data.candles = lambda coin: series(now=now)
        data.ticker = lambda coin: (100.0, time.time())
        self.server = app.ThreadingHTTPServer(("127.0.0.1", 0), app.Handler)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.url = f"http://127.0.0.1:{self.server.server_address[1]}"

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        data.candles, data.ticker = self.real
        del os.environ["MQL_HOME"]
        self.tmp.cleanup()

    def call(self, path, body=None, headers=None):
        req = urllib.request.Request(self.url + path, data=json.dumps(body).encode() if body else None,
                                     headers=headers if headers is not None else {"X-MQL": "1"})
        try:
            with urllib.request.urlopen(req) as r:
                return r.status, r.read()
        except urllib.error.HTTPError as e:
            return e.code, e.read()

    def test_round_trip(self):
        buy = {"coin": "BTC", "rule": "trend", "price": 100, "dollars": 500, "fee": 2, "stop": 90}
        self.assertEqual(self.call("/api/buy", buy)[0], 200)
        self.assertEqual(self.call("/api/buy", buy)[0], 400)  # no double position
        code, body = self.call("/api/sell", {"coin": "BTC", "rule": "trend", "price": 110, "fee": 2})
        self.assertEqual(code, 200)
        self.assertAlmostEqual(json.loads(body)["pnl"], 46.0)
        self.assertEqual(journal.stats()["closed"], 1)

    def test_bad_input_and_cross_site_posts_are_refused(self):
        buy = {"coin": "BTC", "rule": "trend", "price": 100, "dollars": "nan", "fee": 0, "stop": 90}
        self.assertEqual(self.call("/api/buy", buy)[0], 400)
        self.assertEqual(self.call("/api/buy", dict(buy, dollars=5), headers={})[0], 403)
        self.assertEqual(self.call("/api/state", headers={"Host": "evil.example"})[0], 403)
        self.assertEqual(self.call("/../mql/data.py")[0], 404)
        self.assertEqual(journal.trades(), [])

    def test_forward_log_records_once(self):
        for _ in range(3):
            self.call("/api/state?coin=BTC&rule=trend")
        self.assertEqual(journal.forward_count(), 1)

    def test_data_failure_shows_wait(self):
        def boom(coin):
            raise OSError("offline")
        data.candles = boom
        app._cache.clear()
        s = json.loads(self.call("/api/state?coin=BTC&rule=trend")[1])
        self.assertEqual((s["signal"]["action"], s["price"], s["chart"]), ("WAIT", None, []))


if __name__ == "__main__":
    unittest.main()
