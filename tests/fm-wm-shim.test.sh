#!/usr/bin/env bash
# shellcheck disable=SC2329,SC2034 # Assertion stubs and fixture locals are defined for the code under test, not invoked here.
# Behavior tests for the `wm` provider/model shim as a harness name.
#
# `wm` is the operator's bash shim over the SAME Wintermolt binary: it takes
# `<provider>/<model>` positionally, exports WINTERMOLT_BACKEND=forai plus that
# provider's URL/key, maps an optional --reasoning-effort through the model
# catalog, and then runs the real `wintermolt` executable as its CHILD (never
# exec). The facts pinned here are the ones that would silently break a wm
# worker:
#   1. `wm` is accepted as a harness name everywhere a harness name is read,
#      and collapses to the wintermolt family, so every control mechanic
#      (interrupt key, repeat count, exit command, composer scope, busy read)
#      is the wintermolt one with no second copy of any table.
#   2. `wm` is a crewmate/scout adapter only: a secondmate launch is refused,
#      exactly as wintermolt's is.
#   3. No `wm` comm arm exists in detection: the shim's child IS `wintermolt`,
#      so ancestry and the pane foreground already resolve wintermolt, and a
#      bare two-letter `wm` comm (a window manager, say) must never claim it.
#   4. The launch template takes the model POSITIONALLY (not WINTERMOLT_MODEL),
#      pins WINTERMOLT_NO_FALLBACK=1, and passes --reasoning-effort - the one
#      effort axis this adapter really supports, unlike wintermolt's own.
#   5. A wm launch with no model is refused up front, because a bare `wm`
#      prints usage and exits 2 in the pane.
set -u

# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# bin/fm-harness.sh checks verified ENV markers before ancestry. A suite run
# from inside another harness inherits those markers, which outrank the fake
# ancestry the detection cases set up. Drop the ambient markers so the asserted
# verdict does not depend on which harness launched the suite.
unset CLAUDECODE PI_CODING_AGENT FM_PI_HARNESS GROK_AGENT CURSOR_AGENT CURSOR_INVOKED_AS \
  ATLASSIAN_AGENT_TYPE ROVODEV_CLI GEMINI_CLI AGENT FM_OMP_HARNESS FM_COMPOSER_HARNESS

# shellcheck source=/dev/null
. "$ROOT/bin/fm-control-lib.sh"
# shellcheck source=/dev/null
. "$ROOT/bin/fm-busy-lib.sh"
# shellcheck source=/dev/null
. "$ROOT/bin/fm-composer-lib.sh"

HARNESS="$ROOT/bin/fm-harness.sh"
SPAWN="$ROOT/bin/fm-spawn.sh"
TMP_ROOT=$(fm_test_tmproot fm-wm-shim)

test_wm_is_a_verified_harness_name() {
  local out
  out=$(fm_control_harnesses)
  printf '%s\n' "$out" | grep -qx wm \
    || fail "wm must be listed among the verified harnesses"
  printf '%s\n' "$out" | grep -qx wintermolt \
    || fail "wintermolt must remain listed among the verified harnesses"
  fm_control_harness_supported wm \
    || fail "wm must pass the verified-harness support check"
  pass "fm-control-lib.sh: wm is a verified harness name"
}

test_wm_collapses_to_the_wintermolt_family() {
  local family
  family=$(fm_control_harness_family wm)
  [ "$family" = wintermolt ] \
    || fail "wm must collapse to the wintermolt family, got '$family'"
  family=$(fm_control_harness_family wintermolt)
  [ "$family" = wintermolt ] \
    || fail "wintermolt must keep its own family, got '$family'"
  pass "fm-control-lib.sh: wm collapses to the wintermolt family"
}

test_wm_control_mechanics_are_wintermolts() {
  local family key repeat exit_cmd gap
  family=$(fm_control_harness_family wm)
  key=$(fm_control_interrupt_key "$family")
  repeat=$(fm_control_interrupt_repeat "$family")
  exit_cmd=$(fm_control_exit_command "$family")
  [ "$key" = Escape ] || fail "wm must interrupt with Escape, got '$key'"
  [ "$repeat" = 1 ] || fail "wm must take a single interrupt press, got '$repeat'"
  [ "$exit_cmd" = /quit ] || fail "wm must exit with /quit, got '$exit_cmd'"
  # No composer clear key is verified for this adapter, so the discard verb
  # stays refused rather than improvising one.
  gap=$(fm_control_composer_discard_key "$family" 2>/dev/null || true)
  [ -z "$gap" ] || fail "wm must not claim a verified composer discard key, got '$gap'"
  pass "fm-control-lib.sh: wm control mechanics are the wintermolt ones"
}

test_wm_is_crewmate_and_scout_only() {
  fm_control_harness_supports_kind wm ship \
    || fail "wm must be supported as a ship harness"
  fm_control_harness_supports_kind wm scout \
    || fail "wm must be supported as a scout harness"
  if fm_control_harness_supports_kind wm secondmate; then
    fail "wm must refuse a secondmate launch, as wintermolt does"
  fi
  pass "fm-control-lib.sh: wm is a crewmate/scout adapter only"
}

test_wm_composer_scope_takes_the_wintermolt_rule() {
  # The wintermolt-only composer rule (the reverse-video cursor cell idle
  # placeholder) must turn on for a pane recorded as wm, and an unset or
  # unrelated value must leave every read exactly as it was.
  ( FM_COMPOSER_HARNESS=wm fm_composer_wintermolt_scope ) \
    || fail "wm must enable the wintermolt composer scope"
  ( FM_COMPOSER_HARNESS=wintermolt fm_composer_wintermolt_scope ) \
    || fail "wintermolt must still enable the wintermolt composer scope"
  if ( FM_COMPOSER_HARNESS=claude fm_composer_wintermolt_scope ); then
    fail "an unrelated harness must not enable the wintermolt composer scope"
  fi
  if ( unset FM_COMPOSER_HARNESS; fm_composer_wintermolt_scope ); then
    fail "an unset FM_COMPOSER_HARNESS must not enable the wintermolt composer scope"
  fi
  pass "fm-composer-lib.sh: wm takes the wintermolt composer scope"
}

test_wm_busy_read_is_the_wintermolt_footer_read() {
  local state tail_idle tail_busy verdict
  state="$TMP_ROOT/busy-state"
  mkdir -p "$state"
  printf 'shell\n' > "$state/$test_busy_id.state"
  tail_idle=' Enter send  ↑↓ PgUp/PgDn scroll  Esc quit    openai · deepseek-v4.1-flash-1017  ● ready'
  tail_busy=' Enter send  ↑↓ PgUp/PgDn scroll  Esc stop    openai · deepseek-v4.1-flash-1017  ⠴ working'
  # The busy verdict is the pinned footer row alone, anchored to the pane's
  # LAST non-empty row, so the same capture classifies identically under the
  # wm name as under wintermolt.
  verdict=$(fm_busy_classify tmux fake:win wm "$test_busy_id" "$state" "$tail_busy")
  case "$verdict" in
    'busy wintermolt-regex') ;;
    *) fail "a busy wm footer must read busy wintermolt-regex, got '$verdict'" ;;
  esac
  verdict=$(fm_busy_classify tmux fake:win wm "$test_busy_id" "$state" "$tail_idle")
  case "$verdict" in
    'unknown wintermolt-regex') ;;
    *) fail "an idle wm footer must read unknown wintermolt-regex, got '$verdict'" ;;
  esac
  verdict=$(fm_busy_classify tmux fake:win wintermolt "$test_busy_id" "$state" "$tail_busy")
  case "$verdict" in
    'busy wintermolt-regex') ;;
    *) fail "wintermolt must keep its own busy verdict, got '$verdict'" ;;
  esac
  pass "fm-busy-lib.sh: wm busy read is the wintermolt footer read"
}

test_wm_never_claims_ancestry_on_its_own_comm() {
  local fakebin out
  fakebin=$(fm_fakebin "$TMP_ROOT/anc-wm")
  cat > "$fakebin/ps" <<'SH'
#!/usr/bin/env bash
case "$*" in
  *"comm="*) printf '%s\n' "${FAKE_PS_COMM:?}"; exit 0 ;;
  *"args="*) printf '%s\n' "${FAKE_PS_ARGS:?}"; exit 0 ;;
esac
exit 1
SH
  chmod +x "$fakebin/ps"
  # A bare `wm` comm is a two-letter word (a window manager, say). The shim's
  # child IS wintermolt, so no wm comm arm exists and this must stay unknown.
  out=$(FAKE_PS_COMM=wm FAKE_PS_ARGS='wm' PATH="$fakebin:$PATH" "$HARNESS")
  [ "$out" != wintermolt ] \
    || fail "a bare wm comm must not detect wintermolt, got '$out'"
  [ "$out" = unknown ] \
    || fail "a bare wm comm must read unknown, got '$out'"
  # The shim's CHILD is the real binary, which is what ancestry sees.
  out=$(FAKE_PS_COMM=wintermolt FAKE_PS_ARGS='wintermolt' \
    PATH="$fakebin:$PATH" "$HARNESS")
  [ "$out" = wintermolt ] \
    || fail "the wintermolt child under the wm shim must detect wintermolt, got '$out'"
  pass "fm-harness.sh: no wm comm arm; the wintermolt child carries the identity"
}

test_wm_launch_template_is_positional_model_and_effort() {
  # The launch template and the flag builders are read straight out of
  # bin/fm-spawn.sh in a subshell, the way the spawn does.
  local tmpl modelflag effortflag
  tmpl=$(
    # shellcheck source=/dev/null
    . "$ROOT/bin/fm-spawn.sh" 2>/dev/null || true
    true
  ) || true
  # Sourcing the whole spawn runs its argument parsing, so the template is
  # exercised through the same function in a definition-only extraction.
  tmpl=$(awk '
    /^launch_template\(\)/ {in_fn=1}
    in_fn && /^  wm\) printf/ {print; found=1}
    in_fn && /^}$/ {if (found) exit; in_fn=0}
  ' "$SPAWN")
  [ -n "$tmpl" ] || fail "bin/fm-spawn.sh must carry a wm launch template"
  case "$tmpl" in
    *__WMBIN__*) ;;
    *) fail "the wm launch template must carry the __WMBIN__ placeholder, got: $tmpl" ;;
  esac
  case "$tmpl" in
    *__MODELFLAG__*) ;;
    *) fail "the wm launch template must carry the positional __MODELFLAG__, got: $tmpl" ;;
  esac
  case "$tmpl" in
    *__EFFORTFLAG__*) ;;
    *) fail "the wm launch template must carry __EFFORTFLAG__ (wm supports --reasoning-effort), got: $tmpl" ;;
  esac
  case "$tmpl" in
    *WINTERMOLT_NO_FALLBACK=1*) ;;
    *) fail "the wm launch template must pin WINTERMOLT_NO_FALLBACK=1, got: $tmpl" ;;
  esac
  case "$tmpl" in
    *WINTERMOLT_MODEL=*) fail "the wm launch must NOT use WINTERMOLT_MODEL (the shim takes the model positionally)" ;;
  esac
  # The model and effort builders carry wm arms of their own.
  modelflag=$(awk '
    /^model_flag_for_harness\(\)/ {in_fn=1}
    in_fn && /^  wm\)/ {print "found"; exit}
    in_fn && /^}$/ {exit}
  ' "$SPAWN")
  [ -n "$modelflag" ] || fail "model_flag_for_harness must carry a wm arm"
  effortflag=$(awk '
    /^effort_flag_for_harness\(\)/ {in_fn=1}
    in_fn && /^    wm\)/ {print "found"; exit}
    in_fn && /^}$/ {exit}
  ' "$SPAWN")
  [ -n "$effortflag" ] || fail "effort_flag_for_harness must carry a wm arm"
  pass "bin/fm-spawn.sh: wm launch takes a positional model, pins no-fallback, and passes effort"
}

test_wm_spawn_refuses_a_model_less_launch() {
  # A bare `wm` prints usage and exits 2, so the spawn must refuse up front
  # rather than stand up a pane that dies on its first instruction.
  local out rc
  out=$(FM_SPAWN_NO_GUARD=1 "$SPAWN" wm-nomodel-$$ "$TMP_ROOT" --harness wm --mode local-only --yolo off 2>&1)
  rc=$?
  [ "$rc" -ne 0 ] || fail "a wm launch with no model must be refused"
  case "$out" in
    *"requires --model"*) ;;
    *) fail "the refusal must name the missing model, got: $out" ;;
  esac
  pass "bin/fm-spawn.sh: a model-less wm launch is refused up front"
}

test_wm_secondmate_launch_is_refused() {
  local out rc
  out=$(FM_SPAWN_NO_GUARD=1 "$SPAWN" wm-sm-$$ "$TMP_ROOT" --secondmate --harness wm 2>&1)
  rc=$?
  [ "$rc" -ne 0 ] || fail "a wm secondmate launch must be refused"
  case "$out" in
    *"crewmate/scout adapter only"*) ;;
    *) fail "the secondmate refusal must name the crewmate/scout bound, got: $out" ;;
  esac
  pass "bin/fm-spawn.sh: a wm secondmate launch is refused"
}



test_wm_effort_is_passed_only_when_the_catalog_lists_it() {
  # The shim REFUSES an effort level absent from the model's thinkingLevelMap
  # (exit 2, verified live), which would kill the launch before the TUI starts.
  # firstmate therefore reads the same catalog the shim reads and passes the
  # flag only when it resolves; otherwise it records the effort and omits it.
  local out helper_dir
  helper_dir=$(mktemp -d "$TMP_ROOT/models.XXXXXX")
  cat > "$helper_dir/models.json" <<'JSON'
{"providers":{"melious":{"models":[
  {"id":"deepseek-v4.1-flash-1017","thinkingLevelMap":{"off":"none","low":"low","medium":"high","high":"high","xhigh":"max"}},
  {"id":"glm-5.3"}
]}}}
JSON
  out=$(PI_MODELS_JSON="$helper_dir/models.json" bash -euo pipefail -c '
    eval "$(sed -n "/^fm_wm_models_json()/,/^}/p" "$1")"
    eval "$(sed -n "/^fm_wm_model_has_effort()/,/^}/p" "$1")"
    fm_wm_model_has_effort melious/deepseek-v4.1-flash-1017 high && echo listed
    fm_wm_model_has_effort melious/deepseek-v4.1-flash-1017 max || echo omitted-unlisted
    fm_wm_model_has_effort melious/glm-5.3 high || echo omitted-no-map
    fm_wm_model_has_effort deepseek-v4.1-flash-1017 low && echo bare-id-listed
    fm_wm_model_has_effort nope high || echo omitted-absent
  ' _ "$SPAWN")
  assert_contains "$out" "listed" "a listed thinking level must be passed through"
  assert_contains "$out" "omitted-unlisted" "an unlisted level must be omitted, not passed"
  assert_contains "$out" "omitted-no-map" "a model with no thinkingLevelMap must omit the flag"
  assert_contains "$out" "bare-id-listed" "a bare model id resolves as melious/<model>"
  assert_contains "$out" "omitted-absent" "an absent model must omit the flag"
  pass "bin/fm-spawn.sh: wm effort passes only when the catalog lists it"
}

test_wm_models_json_defaults_to_the_shims_own_path() {
  local out
  out=$(HOME=/home/someone PI_MODELS_JSON='' bash -euo pipefail -c '
    eval "$(sed -n "/^fm_wm_models_json()/,/^}/p" "$1")"
    fm_wm_models_json
  ' _ "$SPAWN")
  [ "$out" = /home/someone/.pi/agent/models.json ] \
    || fail "an unset PI_MODELS_JSON must default to \$HOME/.pi/agent/models.json, got '$out'"
  out=$(HOME=/home/someone PI_MODELS_JSON=/custom/models.json bash -euo pipefail -c '
    eval "$(sed -n "/^fm_wm_models_json()/,/^}/p" "$1")"
    fm_wm_models_json
  ' _ "$SPAWN")
  [ "$out" = /custom/models.json ] \
    || fail "PI_MODELS_JSON must win, got '$out'"
  pass "bin/fm-spawn.sh: wm reads the catalog the shim itself reads"
}

test_busy_id=wm-busy-1

test_wm_is_a_verified_harness_name
test_wm_collapses_to_the_wintermolt_family
test_wm_control_mechanics_are_wintermolts
test_wm_is_crewmate_and_scout_only
test_wm_composer_scope_takes_the_wintermolt_rule
test_wm_busy_read_is_the_wintermolt_footer_read
test_wm_never_claims_ancestry_on_its_own_comm
test_wm_launch_template_is_positional_model_and_effort
test_wm_spawn_refuses_a_model_less_launch
test_wm_secondmate_launch_is_refused
test_wm_effort_is_passed_only_when_the_catalog_lists_it
test_wm_models_json_defaults_to_the_shims_own_path
