#!/bin/zsh
# Shut this Mac down after the 03:00 kleinanzeigen-voebb ("send VÖBB books") job ends.
#
# Run by the LaunchDaemon com.local.voebb-shutdown-after-daily at 03:00, as root:
#   * /sbin/shutdown needs root,
#   * an AppleScript "shut down" from launchd hangs on a TCC permission prompt
#     (proven 2026-12-13 00:15: osascript waited forever, nothing was asked on screen).
#
# Ordering is proven, not guessed:
#   1. wait (default 5 min) for today's run marker, which run.sh touches as its first action,
#   2. wait while launchd reports the daily agent still running,
#   3. shut down only when the marker exists and the agent is no longer running.
# No marker  -> the job never started  -> leave the Mac on.
# Still running after the max wait -> leave the Mac on, say so in the log.
#
# Knobs (for testing only, all optional):
#   VOEBB_SHUTDOWN_DRY_RUN=1         do every check, never shut down
#   VOEBB_SHUTDOWN_LOG=<path>        log file (default /var/log/voebb-shutdown-after-daily.log)
#   VOEBB_SHUTDOWN_MARKER_WAIT=<s>   seconds to wait for the marker (default 300)
#   VOEBB_SHUTDOWN_MAX_WAIT=<s>      seconds to wait for the job to end (default 21600 = 6 h)

OWNER_UID=502
OWNER_HOME=/Users/macbookpro
MARKER="$OWNER_HOME/.local/share/kleinanzeigen-voebb/last-run-$(date +%F)"
AGENT="gui/$OWNER_UID/com.local.kleinanzeigen-voebb-daily"
LOG="${VOEBB_SHUTDOWN_LOG:-/var/log/voebb-shutdown-after-daily.log}"
MARKER_WAIT="${VOEBB_SHUTDOWN_MARKER_WAIT:-300}"
MAX_WAIT="${VOEBB_SHUTDOWN_MAX_WAIT:-21600}"

log() { /bin/echo "$(date '+%F %T') $*" >>"$LOG" 2>/dev/null || true; }

# The agent is "running" for exactly as long as the 03:00 job is alive (run.sh execs
# opencode, so the label - not the process name - is the stable thing to watch).
job_running() {
  /bin/launchctl print "$AGENT" 2>/dev/null | /usr/bin/grep -q 'state = running'
}

log "start (dry_run=${VOEBB_SHUTDOWN_DRY_RUN:-0}, marker=$MARKER)"

waited=0
while [[ ! -f "$MARKER" && $waited -lt $MARKER_WAIT ]]; do
  sleep 10
  waited=$(( waited + 10 ))
done
if [[ ! -f "$MARKER" ]]; then
  log "no marker after ${MARKER_WAIT}s - the daily job did not start; no shutdown"
  exit 0
fi
log "marker present"

deadline=$(( $(date +%s) + MAX_WAIT ))
while job_running; do
  if (( $(date +%s) > deadline )); then
    log "daily job still running after ${MAX_WAIT}s; no shutdown"
    exit 0
  fi
  sleep 30
done

# The agent has exited. Give the report e-mail a moment to flush, then power down.
log "daily job finished; shutting down in 60s"
[[ "${VOEBB_SHUTDOWN_DRY_RUN:-0}" == "1" ]] && { log "dry run: would shut down now"; exit 0; }
sleep 60
log "powering off"
/sbin/shutdown -h now
