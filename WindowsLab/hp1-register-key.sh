#!/usr/bin/env bash
# Register HP-1's reverse-tunnel public key on this Mac.
#
# HP-1 runs the SSH client, so its key must be authorised here, restricted to exactly one thing:
# binding the reverse forward on port 2222. It gets no shell, no PTY and no other forwarding.
#
#   WindowsLab/hp1-register-key.sh 'ssh-ed25519 AAAAC3... hp1bridge'
#
# Get the key from the output of WindowsLab/hp1-bridge-setup.ps1 on HP-1.
set -euo pipefail

key="${1:-}"
if [ -z "$key" ]; then
    echo "usage: $(basename "$0") 'ssh-ed25519 AAAA... comment'" >&2
    exit 2
fi

case "$key" in
    ssh-ed25519\ *|ssh-rsa\ *|ecdsa-sha2-nistp256\ *) ;;
    *) echo "error: that does not look like an ssh public key" >&2; exit 2 ;;
esac

keytype=$(printf '%s' "$key" | awk '{print $1}')
keybody=$(printf '%s' "$key" | awk '{print $2}')
if [ -z "$keybody" ]; then
    echo "error: missing key body" >&2
    exit 2
fi

auth="$HOME/.ssh/authorized_keys"
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"
touch "$auth"
chmod 600 "$auth"

if grep -q 'hp1-reverse-tunnel' "$auth"; then
    echo "already registered: hp1-reverse-tunnel present in $auth"
    exit 0
fi

# restrict  : no pty, no agent/x11/tun forwarding, no user rc files
# port-forwarding + permitlisten: the one capability HP-1 needs, bound to 2222 only
printf 'restrict,port-forwarding,permitlisten="2222" %s %s hp1-reverse-tunnel\n' \
    "$keytype" "$keybody" >> "$auth"

echo "registered HP-1 tunnel key in $auth"
echo "HP-1 can now bind 127.0.0.1:2222 here. Verify with: nc -z 127.0.0.1 2222 && ssh hp-1 hostname"
