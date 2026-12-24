#!/usr/bin/env bash
# Portable omb (Oh My Blood) worker adapter regression. Vendor facts were
# observed live on omb 0.1.7 in a tmux pseudo-terminal (2026-12-24); this
# suite needs no omb login and never runs the real CLI.
set -u
# shellcheck source=tests/fixtures.sh
. "$(dirname "${BASH_SOURCE[0]}")/fixtures.sh"
# shellcheck source=bin/fm-busy-lib.sh
. "$ROOT/bin/fm-busy-lib.sh"
# shellcheck source=bin/fm-agent-process-lib.sh
. "$ROOT/bin/fm-agent-process-lib.sh"
# shellcheck source=bin/fm-omb-process-lib.sh
. "$ROOT/bin/fm-omb-process-lib.sh"
# shellcheck source=bin/fm-control-lib.sh
. "$ROOT/bin/fm-control-lib.sh"
# shellcheck source=bin/fm-composer-lib.sh
. "$ROOT/bin/fm-composer-lib.sh"
TMP_ROOT=$(fm_test_tmproot fm-omb-harness)
HARNESS="$ROOT/bin/fm-harness.sh"
unset CLAUDECODE PI_CODING_AGENT GROK_AGENT CURSOR_AGENT CURSOR_INVOKED_AS GEMINI_CLI FM_OMP_HARNESS ATLASSIAN_AGENT_TYPE ROVODEV_CLI HERDR_ENV FM_HERMES_HARNESS

# --- identity -----------------------------------------------------------------
mkdir -p "$TMP_ROOT/names"
for name in omb omb-helper; do ln -s /bin/bash "$TMP_ROOT/names/$name"; done
# shellcheck disable=SC2016
out=$(CLAUDECODE=1 "$TMP_ROOT/names/omb" -c '"$1"; :' _ "$HARNESS")
[ "$out" = omb ] || fail "native omb ancestry must beat an inherited CLAUDECODE: $out"
# An unrelated `omb-helper` name is not omb. The ancestry walk itself may still
# reach a real omb process above the shell (a developer running this suite from
# inside omb, as the adapter's own author does), which is correct detection;
# the anchored matcher is what decides the name.
fm_omb_process_matches omb || fail "fm_omb_process_matches missed the exact name"
fm_omb_process_matches /nix/store/x/bin/omb || fail "fm_omb_process_matches missed a full path"
fm_omb_process_matches ombx && fail "fm_omb_process_matches is not anchored"
[ "$(fm_agent_process_classify_name /run/current-system/sw/bin/omb)" = agent ] || fail "liveness lost omb"
[ "$(fm_agent_process_classify_name omb-helper)" = other ] || fail "liveness claims an unrelated executable"
pass "omb native identity beats a leaked Claude marker; anchored liveness"

# --- busy tail ----------------------------------------------------------------
# Rows rendered by omb 0.1.7 in a 120x30 tmux pane (cwd and model fixed
# placeholders): the fixed bottom status row ends in the percentage while idle
# and gains a spinner and elapsed time at the right end while a turn runs.
busy_row='  /tmp/probe  DeepSeek V4.1 Flash 1214 (Melious) xhigh  0%                                            ⣀ 3s'
idle_row='  /tmp/probe  DeepSeek V4.1 Flash 1214 (Melious) xhigh  0%'
idle_fresh='  /tmp/probe  DeepSeek V4.1 Flash 1214 (Melious) xhigh'
busy_fresh='  /tmp/probe  DeepSeek V4.1 Flash 1214 (Melious) xhigh                      ⠁ 3s'
printf '%s\n' "$busy_row" | fm_busy_omb_tail_busy || fail "busy status row did not match"
printf '%s\n' "$busy_fresh" | fm_busy_omb_tail_busy || fail "busy row before any usage report did not match"
printf '%s\n' "$idle_row" | fm_busy_omb_tail_busy && fail "idle status row matched as busy"
printf '%s\n' "$idle_fresh" | fm_busy_omb_tail_busy && fail "fresh idle status row matched as busy"
# Ordinary conversation output that merely ends in a percentage must not match.
printf '  ok  100%% done\n' | fm_busy_omb_tail_busy && fail "conversation output matched as busy"
# Only the last non-blank row is read: an earlier busy row followed by the idle
# status row is idle.
printf '%s\n\n%s\n' "$busy_row" "$idle_row" | fm_busy_omb_tail_busy && fail "a stale busy row outranked the live status row"
pass "omb status-row busy tail matches the live shapes only"

# --- control verbs ------------------------------------------------------------
[ "$(fm_control_interrupt_key omb)" = Escape ] || fail "omb interrupt key is not Escape"
[ "$(fm_control_interrupt_repeat omb)" = 1 ] || fail "omb interrupt is not a single press"
[ "$(fm_control_interrupt_clear_key omb)" = "" ] || fail "omb interrupt needs no clear key (live: the composer stays empty)"
[ "$(fm_control_interrupt_transport omb)" = key ] || fail "omb interrupt is not a key transport"
[ "$(fm_control_interrupt_ack_source omb)" = none ] || fail "omb has no cancellation ack"
[ "$(fm_control_exit_command omb)" = /quit ] || fail "omb exit command is not /quit"
fm_control_harness_supported omb || fail "omb is not a supported control harness"
fm_control_harness_supports_kind omb ship || fail "omb should run ship"
fm_control_harness_supports_kind omb scout || fail "omb should run scout"
fm_control_harness_supports_kind omb secondmate && fail "omb must be refused as a secondmate"
pass "omb control verbs: Escape interrupt, /quit exit, crewmate/scout only"

# --- composer -----------------------------------------------------------------
caps=$'styled=1\nidentity=1\nrows=8\n'
status_row='  /tmp/probe  DeepSeek V4.1 Flash 1214 (Melious) xhigh  0%'
idle_screen=$(printf '  ok\n\n\xe2\x80\xba type /help for keys\n\n%s\n' "$status_row")
draft_screen=$(printf '  ok\n\n\xe2\x80\xba hello world\n\n%s\n' "$status_row")
[ "$(fm_composer_classify_screen "$caps" "$idle_screen" "" omb)" = empty ] || fail "omb idle placeholder did not read empty"
[ "$(fm_composer_classify_screen "$caps" "$draft_screen" "" omb)" = pending ] || fail "omb draft did not read pending"
[ "$(fm_composer_classify_screen "$caps" "$(printf '  ok\n\n\xe2\x80\xba hi\n')" "" omb)" = unknown ] \
  || fail "omb without its status row read proven"
pass "omb composer: placeholder empty, draft pending, no status row unknown"

echo "PASS: fm-omb-harness"
