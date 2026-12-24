# omb (Oh My Blood)

omb is a spawned crewmate/scout TUI adapter on tmux only.
Primary and secondmate supervision and every other runtime backend are unsupported and refused.
[omb verification](../../../../../docs/verification/omb.md) owns dated vendor evidence and the live guard.

## Operating facts

| Fact | Value |
|---|---|
| Launch | The interactive `omb` TUI, launched BARE (omb has no positional prompt), clearing every foreign marker (`bin/fm-spawn.sh`'s template owns the exact `env -u` list). |
| Model and effort | Read only from `~/.omb/settings.json`; omb has no flags for either. A non-default `--model` is refused; `--effort` is recorded but not passed. |
| Busy and turn end | Rendered-tail fallback only: the fixed bottom status row gains a spinner and elapsed time at its right end while a turn runs (`⣀ 3s`), and loses it when the turn ends. No hook, no writer, no busy record is armed (`bin/fm-busy-lib.sh`, `fm_busy_omb_tail_busy`). Absence of the suffix reads unknown, never idle. |
| Interrupt | Single Escape, and only with a proven empty composer (`bin/fm-control.sh`): whether an unsent draft survives a turn-stop Escape was not verified. The composer returns to its placeholder. |
| Exit and relaunch | `/quit` + Enter ends the process. Relaunch starts from the stored task brief; omb's `omb resume [id]` is not wired into relaunch. |
| Identity | none of omb's own; `FM_OMB_HARNESS=omb` is Firstmate's launch marker and the anchored process name `omb` (`bin/fm-omb-process-lib.sh`) is its ancestry evidence. |
| Composer | A bare `› ` row above a blank row and the fixed bottom status row. Its empty placeholder is the dim text `type /help for keys`; the composer read is scoped on the omb identity (`bin/fm-composer-lib.sh`, `_fm_composer_omb_state`), and a screen without that `›` row above the bottom row reads unknown. |
| Autonomy | omb runs the model's commands and edits without asking (upstream warning); there is no trust dialog to answer. |
| Skills | Use ordinary text pointing at the installed skill's `SKILL.md`; omb loads skills from `.omb/skills`, `~/.omb/skills` and `~/.agents/skills`. |

## Launch and delivery

The spawn waits for the `oh my blood` header with the composer reading empty, types `Read the brief at <absolute brief path> and follow it exactly.` into the composer and presses Enter, then confirms delivery when the pointer shows in the transcript or the busy status row appears (`bin/fm-spawn.sh`, `omb_wait_for_ready`, `omb_wait_for_delivery`).
A failed gate closes the endpoint through the shared `rovo_endpoint_cleanup` path.

## Limits

No hook of any kind, no extension API, no non-interactive or JSON mode, no status command, and no model or effort flag were verified on omb 0.1.7; the busy signal is therefore a rendered-tail best-effort read, and the model recorded for a task is the one in `~/.omb/settings.json`, not a value firstmate can pin per task.
Only tmux was verified; Herdr and every other backend are refused at spawn.
