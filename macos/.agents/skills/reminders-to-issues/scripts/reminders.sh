#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$SCRIPT_DIR/reminders.swift"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/reminders-to-issues"
HASH="$(shasum -a 256 "$SRC" | awk '{print $1}' | cut -c1-16)"
BIN="$CACHE_DIR/reminders-$HASH"

if [ ! -x "$BIN" ]; then
  mkdir -p "$CACHE_DIR"
  if command -v swiftc >/dev/null 2>&1; then
    TMP_BIN="$BIN.tmp.$$"
    if swiftc -O -framework EventKit -framework Foundation "$SRC" -o "$TMP_BIN" 2>/dev/null; then
      mv -f "$TMP_BIN" "$BIN"
    else
      rm -f "$TMP_BIN"
      exec swift "$SRC" "$@"
    fi
  else
    exec swift "$SRC" "$@"
  fi
fi

exec "$BIN" "$@"
