"""Rebuild research/data/*.csv from Binance's public archive, verifying published checksums."""
import csv, datetime as dt, hashlib, http.client, io, pathlib, time, urllib.error, urllib.request, zipfile

BASE = "https://s3-ap-northeast-1.amazonaws.com/data.binance.vision/data/spot/monthly/klines"
OUT = pathlib.Path(__file__).parent / "data"


def get(url, missing_ok=False):
    for attempt in range(6):
        try:
            with urllib.request.urlopen(url, timeout=60) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            if e.code == 404 and missing_ok:
                return None  # not listed yet
            raise
        except (OSError, http.client.HTTPException):
            if attempt == 5:
                raise
            time.sleep(2 ** attempt)


def fetch(symbol):
    rows = []
    for year in range(2017, 2027):
        for month in range(1, 13):
            if (year, month) < (2017, 8) or (year, month) > (2026, 11):
                continue
            url = f"{BASE}/{symbol}/1d/{symbol}-1d-{year}-{month:02d}.zip"
            blob = get(url, missing_ok=not rows)
            if blob is None:
                continue
            want = get(url + ".CHECKSUM").split()[0].decode()
            if hashlib.sha256(blob).hexdigest() != want:
                raise SystemExit(f"checksum mismatch: {url}")
            z = zipfile.ZipFile(io.BytesIO(blob))
            for line in z.read(z.namelist()[0]).decode().splitlines():
                f = line.split(",")
                if not f[0].isdigit():
                    continue
                t = int(f[0])
                t //= 1_000_000 if t > 10**14 else 1000  # archive switched to microseconds in 2025
                day = dt.datetime.fromtimestamp(t, dt.timezone.utc).date().isoformat()
                rows.append([day, f[1], f[2], f[3], f[4], f[5]])
    rows.sort()
    with open(OUT / f"{symbol}.csv", "w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["date", "open", "high", "low", "close", "volume"])
        w.writerows(rows)
    days = [dt.date.fromisoformat(r[0]) for r in rows]
    gaps = sum((b - a).days - 1 for a, b in zip(days, days[1:]))
    print(symbol, len(rows), rows[0][0], rows[-1][0], "missing days:", gaps, "duplicates:", len(days) - len(set(days)))


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    import sys
    for s in sys.argv[1:] or ("BTCUSDT", "ETHUSDT", "BNBUSDT", "SOLUSDT", "XRPUSDT", "LTCUSDT"):
        fetch(s)
