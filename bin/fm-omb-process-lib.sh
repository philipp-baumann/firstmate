#!/usr/bin/env bash
# omb (Oh My Blood) process identity, shared by harness detection and the
# session-lock ancestry walk. This file has no side effects on source.
#
# omb is one self-contained Blood-compiled binary (verified omb 0.1.7 on
# macOS: `ps -o comm=` and tmux's #{pane_current_command} both report exactly
# `omb`, and a bash tool subprocess is its direct child). It publishes no
# harness-identity variable of its own, so like kimi, muse, agy, devin, kiro
# and cortex it is detected by anchored ancestry alone.
#
# Anchored throughout: ombx, omb-worker and any other name that merely
# contains omb are never this harness.
fm_omb_process_matches() {  # <comm> [args]
  local comm=${1:-}
  [ "${comm##*/}" = omb ]
}
