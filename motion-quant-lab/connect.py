"""Save your Alpaca API keys on this computer and check that they work.

    python3 connect.py            real-money keys
    python3 connect.py --paper    Alpaca practice keys, for a rehearsal
    python3 connect.py --remove   forget the saved keys
"""
import getpass
import sys

from mql import broker

if __name__ == "__main__":
    if "--remove" in sys.argv:
        broker.key_file().unlink(missing_ok=True)
        sys.exit("Keys removed.")
    paper = "--paper" in sys.argv
    print("Practice" if paper else "REAL MONEY", "keys from your Alpaca dashboard. Typing stays hidden.")
    key = getpass.getpass("API key ID: ").strip()
    secret = getpass.getpass("Secret key: ").strip()
    b = broker.Broker(key, secret, paper)
    try:
        cash = b.cash()
        status = b.account().get("crypto_status", "unknown")
    except (broker.BrokerError, broker.Unknown) as exc:
        sys.exit(f"Not saved. {exc}")
    broker.save_keys(key, secret, paper)
    print(f"Connected. Cash available: ${cash:,.2f}. Crypto status: {status}.")
    if status != "ACTIVE":
        print("Turn on crypto trading in your Alpaca account before placing orders.")
    print("Now run: python3 app.py")
