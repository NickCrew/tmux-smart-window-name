# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

The full gate, identical to CI:

```bash
shellcheck --shell=bash smart-window-name.tmux scripts/explain tests/integration/run.sh
for f in smart-window-name.tmux scripts/explain tests/integration/run.sh; do bash -n "$f"; done
tests/integration/run.sh
```

`tests/integration/run.sh` is a single sequential bash script with no test
framework, so there is no way to select one case. To iterate on one behavior,
comment out later blocks locally or add a temporary `assert_equal` next to the
related case, then restore the file before committing.

The suite creates its own tmux server on a throwaway socket under `~/tmp`.
Never point naming changes at a daily tmux server.

## Architecture

The plugin has no runtime. `smart-window-name.tmux` runs once when TPM loads it,
composes a tmux format string, and stores it in the global user option
`@smart_window_name`. tmux then evaluates that format on its own schedule
through `automatic-rename-format`. Nothing polls, no hook fires, no background
process exists. This is the property every change has to preserve.

Consequences worth holding onto before editing anything:

- Naming logic is written in tmux format syntax, not bash. Bash only assembles
  and validates the string.
- Only fields tmux exposes while evaluating `automatic-rename-format` are
  available. Active-pane and window fields work; many session fields do not.
- Reloading the plugin re-derives the format from current options, which is why
  the test calls `run_plugin` repeatedly.

### Format composition

`smart-window-name.tmux:48-61` builds the format in layers:

1. `CLEAN_TITLE` strips leading non-alphanumeric characters from `pane_title`.
2. `TITLE_UNUSABLE` is true for an empty title, the short hostname, or a match
   against the generic-title pattern.
3. `FALLBACK` picks the current path basename when the foreground command looks
   like an agent, otherwise the command name. With path fallback off it is just
   the command.
4. `SOURCE_FORMAT` chooses title or fallback, unless
   `@smart-window-name-format` replaces the whole selection.
5. `WINDOW_NAME_FORMAT` wraps the result in `#{=N:...}`, which truncates by
   display cells rather than bytes. Unicode-width cases in the test depend on
   this.

### Option handling

Options are read with defaults (`tmux_option`), then validated, and only then
written. Every `die` happens before the first `set-option`, so a bad option
leaves the previously published format intact. The test asserts this for both an
out-of-range max length and an unsafe pattern.

User-supplied patterns are interpolated into a tmux format, never into a shell
command. `validate_pattern` rejects commas, closing braces, and newlines because
those characters terminate the surrounding format construct. A pattern that gets
through must stay inert data.

### scripts/explain

Read-only diagnostic. It resolves a pane, then re-evaluates
`#{E:@smart_window_name}` against that pane and prints the inputs beside the
result. It refuses anything that is not an exact existing pane ID. Its output
includes the pane's working directory, so review it before pasting into an
issue.

## Invariants

`CONTRIBUTING.md` carries the full list. The ones the test enforces directly:

- The plugin claims no key binding, hook, status format, or pane-border format.
  The test snapshots those before loading and compares after.
- The published format never contains `#(`, which would start an external
  command.
- A meaningful pane title outranks path and command.
- A manual `rename-window` sets `automatic-rename` off for that window, and the
  plugin leaves that alone.
- The active pane supplies the name for a multi-pane window.

## Test mechanics

Two assertion styles, and picking the wrong one produces confusing failures:

- `render_name` evaluates the format immediately. Use it for naming logic.
- `wait_for_name` polls the real `window_name` until tmux renames the window.
  That rename is driven by `status-interval`, which the suite sets to 1. Use it
  only when the assertion is about tmux actually applying the name.

`run_plugin` invokes the entrypoint with `TMUX` pointed at the test socket.

## Repo conventions

- Trunk-based on `master`. Short-lived branch plus a merge request for shared
  changes.
- Merge request titles must be Conventional Commits. CI fails the pipeline
  otherwise.
- Shell and `.tmux` files use tabs and LF. `.gitattributes` pins LF on the
  executable entry points because CRLF breaks their shebangs.
- CI runs on `debian:bookworm-slim` with `tags: [k8s]` and installs shellcheck
  or tmux per job.
- README and CONTRIBUTING are the complete documentation set. There is no
  changelog, version file, or release artifact: TPM clones the repository
  directly.
