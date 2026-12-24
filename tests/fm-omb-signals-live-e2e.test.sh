#!/usr/bin/env bash
# Credentialed omb TUI guard: drives the real omb in a private tmux server and
# checks the signals the omb adapter relies on (ready composer, busy status
# row, Escape interrupt, /quit exit). Opt-in:
#   FM_OMB_SIGNALS_LIVE=1 bash tests/fm-omb-signals-live-e2e.test.sh
# It uses the operator's own omb login and model settings unchanged and never
# sends domain work: one brief that sleeps, one interrupt, one exit.
set -u
# shellcheck source=tests/fixtures.sh
. "$(dirname "${BASH_SOURCE[0]}")/fixtures.sh"
fm_live_gate opt-in FM_OMB_SIGNALS_LIVE omb tmux
OMB_BIN=$(command -v omb)
REAL_TMUX=$(command -v tmux)
VERSION="omb $($OMB_BIN --version 2>/dev/null | head -1)"
LAB=$(mktemp -d "${TMPDIR:-/tmp}/omb.XXXXXX")
LAB=$(cd "$LAB" && pwd -P)
SOCKET="$LAB/tmux.sock"
WORK="$LAB/work"
mkdir -p "$WORK"
cleanup() {
  "$REAL_TMUX" -S "$SOCKET" kill-server >/dev/null 2>&1 || true
  if [ "${FM_OMB_LIVE_KEEP:-0}" = 1 ]; then
    printf 'omb guard evidence: %s\n' "$LAB"
  else
    chmod -R u+w "$LAB" >/dev/null 2>&1 || true
    rm -rf "$LAB"
  fi
}
trap cleanup EXIT
fail() {
  printf 'not ok - %s: %s (evidence %s)\n' "$VERSION" "$1" "$LAB" >&2
  exit 1
}
# shellcheck source=bin/fm-busy-lib.sh
. "$ROOT/bin/fm-busy-lib.sh"
# shellcheck source=bin/fm-composer-lib.sh
. "$ROOT/bin/fm-composer-lib.sh"
# shellcheck source=bin/fm-control-lib.sh
. "$ROOT/bin/fm-control-lib.sh"

cap() { "$REAL_TMUX" -S "$SOCKET" capture-pane -e -p -t omb 2>/dev/null || true; }
cap_plain() { "$REAL_TMUX" -S "$SOCKET" capture-pane -p -t omb 2>/dev/null || true; }
composer() {
  local screen
  screen=$(cap)
  fm_composer_classify_screen "$(printf 'styled=1\nidentity=1\nrows=30\n')" "$screen" '' omb
}

printf 'Run the bash command: sleep 25; echo finished\n' > "$WORK/brief.md"

"$REAL_TMUX" -S "$SOCKET" new-session -d -s omb -x 120 -y 30 -c "$WORK" "$OMB_BIN" || fail 'omb pane launch failed'

# --- ready gate: header drawn, composer reads empty on its placeholder --------
ready=0
for _ in $(seq 1 60); do
  screen=$(cap)
  if printf '%s\n' "$screen" | grep -Fq 'oh my blood' && [ "$(composer)" = empty ]; then
    ready=1
    break
  fi
  sleep 0.5
done
[ "$ready" = 1 ] || fail "omb did not reach the ready header + empty composer state"
cap_plain | fm_busy_omb_tail_busy && fail "idle status row read busy before any prompt"
pass "omb ready: header and empty composer on the placeholder; idle row not busy"

# --- brief pointer typed, delivery on the busy status row ---------------------
"$REAL_TMUX" -S "$SOCKET" send-keys -t omb "Read the brief at $WORK/brief.md and follow it exactly." Enter
busy=0
for _ in $(seq 1 120); do
  cap_plain | fm_busy_omb_tail_busy && { busy=1; break; }
  sleep 0.5
done
[ "$busy" = 1 ] || fail "the busy status row (spinner and elapsed time) never appeared after the pointer"
pass "omb delivery: the status row carries the spinner and elapsed time while the turn runs"

# --- interrupt: escape on a proven empty composer stops the turn -------------
[ "$(composer)" = empty ] || fail "composer is not provably empty before the interrupt"
"$REAL_TMUX" -S "$SOCKET" send-keys -t omb "$(fm_control_interrupt_key omb)"
settled=0
for _ in $(seq 1 40); do
  if ! cap_plain | fm_busy_omb_tail_busy; then
    settled=1
    break
  fi
  sleep 0.5
done
[ "$settled" = 1 ] || fail "Escape did not clear the busy status row"
sleep 1
[ "$(composer)" = empty ] || fail "composer did not return to its placeholder after Escape"
pass "omb interrupt: Escape settles the turn and leaves the composer empty"

# --- exit: /quit ends the process ---------------------------------------------
"$REAL_TMUX" -S "$SOCKET" send-keys -t omb "$(fm_control_exit_command omb)" Enter
gone=0
for _ in $(seq 1 20); do
  if ! "$REAL_TMUX" -S "$SOCKET" has-session -t omb 2>/dev/null; then
    gone=1
    break
  fi
  sleep 0.5
done
[ "$gone" = 1 ] || fail "/quit did not end the omb pane"
pass "omb exit: /quit ends the process"

echo "PASS: fm-omb-signals-live-e2e"
