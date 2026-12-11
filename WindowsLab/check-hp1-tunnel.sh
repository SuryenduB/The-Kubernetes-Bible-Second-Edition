#!/usr/bin/env bash
# End-to-end health check for the HP-1 reverse SSH tunnel (WindowsLab/README.md §10).
#
#   WindowsLab/check-hp1-tunnel.sh
#
# Proves the whole path — 127.0.0.1:2222 bound by HP-1's outbound session, then a real
# BatchMode login over it — and when it is down, names the failing link:
#   * tunnel key missing here        -> HP-1 cannot authenticate to this Mac
#   * nothing is dialing in          -> Mac side ready, HP-1's loop/task is not running
#   * bound but login denied         -> this Mac's key is not authorised on HP-1
# Exit status: 0 healthy, 1 down, 2 degraded (bound, but not usable).
set -uo pipefail

PORT=2222
ALIAS=hp-1
AUTH=${HP1_CHECK_AUTH:-"$HOME/.ssh/authorized_keys"}   # override is for testing the logic
SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=8)

say() { printf '  %-34s %s\n' "$1" "$2"; }
port_open() { nc -z -G 2 127.0.0.1 "$PORT" >/dev/null 2>&1; }

echo "hp-1 tunnel check — $(date '+%Y-%m-%d %H:%M:%S')"

if port_open; then
    say "listener 127.0.0.1:$PORT" "OPEN"
    listening=1
else
    say "listener 127.0.0.1:$PORT" "CLOSED"
    listening=0
fi

key_state=none
if [ -r "$AUTH" ] && grep -q 'hp1-reverse-tunnel' "$AUTH" 2>/dev/null; then
    if grep 'hp1-reverse-tunnel' "$AUTH" | head -1 | grep -q 'permitlisten="2222"'; then
        say "tunnel key on this Mac" "registered (restricted to port $PORT)"
        key_state=restricted
    else
        say "tunnel key on this Mac" "registered, but NOT restricted to $PORT"
        key_state=unrestricted
    fi
else
    say "tunnel key on this Mac" "MISSING"
    key_state=missing
fi

out=$(ssh "${SSH_OPTS[@]}" "$ALIAS" hostname 2>&1); rc=$?
out=$(printf '%s' "$out" | tr -d '\r')
if [ $rc -eq 0 ]; then
    say "ssh ${SSH_OPTS[*]} $ALIAS hostname" "OK: $out"
else
    say "ssh ${SSH_OPTS[*]} $ALIAS hostname" "FAILED: $(printf '%s' "$out" | tail -1)"
fi

if [ $rc -eq 0 ]; then
    # Through the tunnel: is the persistence actually in place on HP-1?
    # HP-1's default shell is PowerShell, so statements are joined with ';' ('&' is not allowed).
    # HP1-ReverseTunnel (AtLogOn) is deliberately Disabled; HP1-ReverseTunnel-Boot is the supervisor.
    info=$(ssh "${SSH_OPTS[@]}" "$ALIAS" \
        'Write-Output ("boot=" + (Get-ScheduledTask -TaskName HP1-ReverseTunnel-Boot -ErrorAction SilentlyContinue).State) ; Write-Output ("watch=" + (Get-ScheduledTask -TaskName HP1-ReverseTunnel-Watchdog -ErrorAction SilentlyContinue).State) ; Write-Output ("ssh=" + @(Get-Process ssh -ErrorAction SilentlyContinue).Count)' 2>/dev/null | tr -d '\r')
    task=$(printf '%s\n' "$info" | sed -n 's/^boot=//p' | head -1)
    watch=$(printf '%s\n' "$info" | sed -n 's/^watch=//p' | head -1)
    client=$(printf '%s\n' "$info" | sed -n 's/^ssh=//p' | head -1)
    say "HP-1 supervisor task" "${task:-NOT FOUND} (HP1-ReverseTunnel-Boot, SYSTEM, boot)"
    say "HP-1 watchdog task" "${watch:-NOT FOUND} (HP1-ReverseTunnel-Watchdog, 5-min)"
    [ "${client:-0}" -gt 0 ] && say "HP-1 tunnel client" "running ($client)" || say "HP-1 tunnel client" "NOT running"
    [ "$key_state" = "unrestricted" ] && echo "  warning: authorized_keys line is not limited to permitlisten=\"2222\""
    echo
    echo "verdict: HEALTHY"
    exit 0
fi

echo
if [ "$listening" -eq 0 ] && [ "$key_state" = "missing" ]; then
    echo "verdict: DOWN — HP-1's tunnel key is not registered on this Mac, so its client cannot"
    echo "         log in and no tunnel is ever built. Fix on this Mac:"
    echo "           WindowsLab/hp1-register-key.sh '<C:\\ProgramData\\hp1bridge\\id_ed25519.pub from HP-1>'"
    echo "         (or re-run WindowsLab/hp1-bridge-setup.ps1 on HP-1, which self-registers)."
    exit 1
fi

if [ "$listening" -eq 0 ]; then
    echo "verdict: DOWN — this Mac is ready (key registered), but nothing is dialing in from HP-1."
    echo "         HP-1 runs headless on purpose: HP1-ReverseTunnel-Boot (SYSTEM, at boot) loops"
    echo "         C:\\ProgramData\\hp1bridge\\system\\tunnel-boot.cmd, trying the LAN first"
    echo "         (macbookpro@192.168.0.9) and Tailscale second. No logged-in user is required, so"
    echo "         a login is NOT the first suspect. Both paths ride HP-1's Ethernet, so check that"
    echo "         link first, then the task, from HP-1's console (Chrome Remote Desktop):"
    echo "           schtasks /query /tn HP1-ReverseTunnel-Boot /fo LIST"
    echo "           type C:\\ProgramData\\hp1bridge\\system\\tunnel-boot.cmd"
    recent=$(log show --last 10m --predicate 'process == "sshd"' 2>/dev/null | grep -iE 'publickey|forward|bind|2222' | tail -3)
    if [ -n "$recent" ]; then
        echo "         sshd on this Mac logged (last 10 min):"
        printf '%s\n' "$recent" | sed 's/^/           /'
    fi
    exit 1
fi

# Port is bound, so HP-1's client is talking to this Mac: the failure is further in.
case "$out" in
    *"Permission denied"*)
        echo "verdict: DEGRADED — the tunnel is up but the login was refused, so HP-1's sshd does not"
        echo "         accept ~/.ssh/hp1_bridge. On HP-1 check:"
        echo "           type C:\\ProgramData\\ssh\\administrators_authorized_keys | findstr freebuff-agent"
        echo "         Re-running WindowsLab/hp1-bridge-setup.ps1 there re-installs that key."
        exit 2 ;;
    *"Connection refused"*|*"Connection reset"*)
        echo "verdict: DEGRADED — tunnel bound, but HP-1's own sshd refused the forwarded connection."
        echo "         On HP-1 (console): Get-Service sshd"
        exit 2 ;;
    *)
        echo "verdict: DEGRADED — tunnel bound, but the session failed for another reason (above)."
        echo "         On HP-1 (console): type C:\\ProgramData\\hp1bridge\\tunnel.log"
        exit 2 ;;
esac
