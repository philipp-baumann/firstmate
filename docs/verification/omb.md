# omb (Oh My Blood) verification

This record backs the crewmate and scout adapter for omb (`omb`).
The adapter reference is [`omb.md`](../../.agents/skills/harness-adapters/references/harness/omb.md).
[`fm-omb-signals-live-e2e.test.sh`](../../tests/fm-omb-signals-live-e2e.test.sh) is the opt-in credentialed live guard; [`fm-omb-harness.test.sh`](../../tests/fm-omb-harness.test.sh) is the portable regression.

## Vendor and host

- omb 0.1.7 (`nix store` build `x9lka0dhsnnhxxl8myx7pj5s4zf27pdd-oh-my-blood-0.1.7/bin/omb`), upstream `github.com/G-man3207/oh-my-blood` README as the keyboard reference (not re-verified by disassembly).
- macOS 26.5 arm64, tmux 3.8, a private tmux server per run.
- Model and auth used unchanged from the operator's `~/.omb/settings.json` (DeepSeek V4.1 Flash 1214 on Melious, effort xhigh).

## What was observed (2026-12-24)

- **Identity.** `tmux` `#{pane_current_command}` and `ps -o comm=` report exactly `omb`; a bash tool subprocess is its direct child. No harness identity variable was found; `FM_OMB_HARNESS=omb` is Firstmate's launch marker.
- **Composer.** The composer is a bare `› ` row above a blank row and the fixed bottom status row. Its empty placeholder is the dim text `type /help for keys` (colour 148); a typed draft is bright text after the prompt. `fm_composer_strip_ghost` strips the prompt glyph together with the dim placeholder (observed on the live `-e` capture), so the omb-scoped read strips ANSI only and matches the placeholder by its exact text.
- **Status row and busy.** The bottom row reads `  <cwd>  <model name> <effort>` on a fresh pane, gains a context percentage (`0%`) once a turn has reported usage, and gains a spinner and elapsed time at its right end (`⠄ 4s`, `⣀ 3s`) while a turn runs; the suffix disappears when the turn ends. The row is the last non-empty line of the pane, so the busy fallback anchors there.
- **Delivery.** Enter sends and steers a running turn. A pointer typed at the composer started the turn and the busy suffix appeared within a few seconds.
- **Interrupt.** A single Escape on a running turn (a sleeping bash tool call) cleared the busy suffix within the poll window; the composer returned to its placeholder (no draft restoration) and the status row stayed idle.
- **Exit.** `/quit` + Enter ended the process and the tmux session.
- **No flags.** `omb --help` lists only `omb`, `omb resume [id]`, `omb login`, `omb logout`, `omb update`, `omb --version`, `omb help`; an unknown option prints the same command list. Model and effort are set in `~/.omb/settings.json` only.

## Live guard

```text
$ FM_OMB_SIGNALS_LIVE=1 bash tests/fm-omb-signals-live-e2e.test.sh
ok - omb ready: header and empty composer on the placeholder; idle row not busy
ok - omb delivery: the status row carries the spinner and elapsed time while the turn runs
ok - omb interrupt: Escape settles the turn and leaves the composer empty
ok - omb exit: /quit ends the process
PASS: fm-omb-signals-live-e2e
```

The guard uses the operator's own omb login and settings and sends no domain work: one brief naming a sleeping command, one Escape, one `/quit`.

## Limits

- Busy state is a rendered-tail best-effort read: a narrow pane that wraps the status row, or a screen taller than the capture, reads unknown, never idle.
- No hook, extension API, non-interactive mode, status command, or model/effort launch flag exists on 0.1.7; firstmate cannot pin a per-task model or effort for an omb worker (a non-default `--model` is refused, `--effort` is recorded but not passed).
- Whether an unsent draft survives a turn-stop Escape was not verified, so the interrupt requires a proven empty composer.
- `omb resume [id]` exists but is not wired into relaunch; relaunch starts from the stored brief.
- Only tmux was verified; Herdr and every other backend are refused at spawn.
