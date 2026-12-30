#!/bin/bash
cd "$(dirname "$0")" || exit 1
if ! command -v python3 >/dev/null || ! python3 -c 'pass' 2>/dev/null; then
  echo "Python 3 is needed. Run:  xcode-select --install   then open this file again."
  read -r -p "Press Return to close."
  exit 1
fi
python3 app.py || read -r -p "Press Return to close."
