#!/usr/bin/env bash
# Install (or refresh) the durable HP-1 bootstrap endpoint on this Mac.
#
# Why a copy: launchd cannot read ~/Documents (macOS TCC), so the agent runs a copy under
# ~/Library/Application Support. The repo stays the source of truth — rerun this script after
# editing WindowsLab/hp1-bridge-setup.ps1 and it republishes the new payload.
#
#   WindowsLab/install-hp1-bootstrap.sh          # install + verify
#   WindowsLab/install-hp1-bootstrap.sh --remove # stop and uninstall
set -euo pipefail

LABEL=com.hp1bridge.bootstrap
REPO=$(cd "$(dirname "$0")/.." && pwd)
SRC="$REPO/WindowsLab"
DEST="$HOME/Library/Application Support/hp1bridge-bootstrap"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

if [ "${1:-}" = "--remove" ]; then
    launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
    rm -f "$PLIST"
    echo "removed $LABEL (the copy in '$DEST' and any registered tunnel key are left alone)"
    exit 0
fi

mkdir -p "$DEST" "$(dirname "$PLIST")"
cp "$SRC/hp1-bootstrap-server.py" "$DEST/server.py"
cp "$SRC/hp1-bridge-setup.ps1" "$DEST/hp1-bridge-setup.ps1"
cp "$SRC/$LABEL.plist" "$PLIST"

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
sleep 1
launchctl bootstrap "gui/$(id -u)" "$PLIST"

URL=""
for _ in $(seq 1 30); do
    if [ -f "$DEST/endpoint.txt" ]; then
        URL=$(sed -n 's/^url=//p' "$DEST/endpoint.txt" | head -1)
        [ -n "$URL" ] && curl -fsS -o /dev/null --max-time 2 "$URL" && break
        URL=""
    fi
    sleep 0.5
done
[ -n "$URL" ] || { echo "FAILED: endpoint never answered; see ~/Library/Logs/hp1bridge-bootstrap.log" >&2; exit 1; }

echo "endpoint : $URL"
echo "status   : HTTP $(curl -s -o /dev/null -w '%{http_code}' "$URL")"
if cmp -s <(curl -fsS "$URL") "$SRC/hp1-bridge-setup.ps1"; then
    echo "payload  : identical to $SRC/hp1-bridge-setup.ps1"
else
    echo "payload  : DIFFERS from the repo copy" >&2
    exit 1
fi
BARE=${URL#http://}
echo
echo "Paste this on HP-1, in an ELEVATED PowerShell, with the console focused:"
echo
echo "   irm $BARE|iex"
echo
echo "Then, on this Mac:  ssh -o BatchMode=yes hp-1 \"hostname\""
