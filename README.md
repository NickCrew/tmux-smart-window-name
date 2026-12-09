![tmux-smart-window-name: Name windows for the work inside them.](assets/readme-banner.webp)

# tmux-smart-window-name


Keep tmux window names tied to the work inside them, even when the foreground
process calls itself `node` or a bare Claude version.

Claude publishes useful task context through the pane title. Codex defaults to
the spinner and project name, but can publish its thread name with one supported
configuration option. This plugin makes the pane title the primary naming
interface, removes spinner glyphs, and falls back to the current directory or
foreground command when the title carries no useful information.

It uses native tmux formats. There is no polling process, hook, claimed key, or
status-bar ownership.

## Requirements

- tmux 3.2 or newer
- [TPM](https://github.com/tmux-plugins/tpm)
- Bash

macOS and WSL are the intended environments. Native Windows is not supported
because tmux does not run there. WSL still needs a direct exercise.

## Install

Add the plugin above TPM's run line:

```tmux
set -g @plugin 'NickCrew/tmux-smart-window-name'

run -b '~/.tmux/plugins/tpm/tpm'
```

Press `prefix I` to install it. The SSH identity running TPM needs project
access.

No other configuration is required. New and automatically named windows begin
using the smart format when TPM loads the plugin.

## How a name is chosen

The active pane controls an automatically named window. The plugin applies this
order:

1. Strip leading non-alphanumeric characters from `pane_title`.
2. Use the cleaned title when it is meaningful.
3. Reject an empty title, the host name, common agent names, and bare semantic
   versions.
4. When an agent-like process has a generic title, use the basename of
   `pane_current_path`.
5. Use `pane_current_command` for ordinary command panes and when path fallback
   is disabled.
6. Limit the result to 48 display cells by default.

The defaults turn these live inputs into useful names:

| Pane title | Current command | Current path | Window name |
| --- | --- | --- | --- |
| `⠇ tmux` | `node` | `~/.config/tmux` | `tmux` |
| `✳ Service name concordance` | `2.1.263` | `~/source/source-control-automation` | `Service name concordance` |
| `node` | `node` | `~/source/crm-mapping` | `crm-mapping` |
| host name | `zsh` | any path | `zsh` |

## Manual names

Running `rename-window` makes tmux set `automatic-rename` to `off` for that
window. The plugin respects that state, so a manual name remains manual.

Re-enable automatic naming for the current window with:

```bash
tmux setw automatic-rename on
```

## Options

Set options before TPM loads the plugin.

| Option | Default | Meaning |
| --- | --- | --- |
| `@smart-window-name-max-length` | `48` | Final name width in display cells, from 1 through 200 |
| `@smart-window-name-agent-path-fallback` | `on` | Use the current directory for agent processes with generic titles |
| `@smart-window-name-agent-command-pattern` | agent command regex | Commands eligible for path fallback |
| `@smart-window-name-generic-title-pattern` | generic title regex | Titles that should not become window names |
| `@smart-window-name-format` | unset | Replace the source selection with a complete tmux format |

Custom patterns are case-insensitive regular expressions. They cannot contain a
comma or closing brace because those characters delimit the surrounding tmux
format. Override formats should use active-pane or window fields; tmux does not
provide every session field while evaluating `automatic-rename-format`.

The option controls the automatic name stored by tmux. A status theme can
truncate `window_name` further when it renders the window list.

For example:

```tmux
set -g @smart-window-name-max-length '64'
set -g @smart-window-name-agent-path-fallback 'off'
```

The plugin publishes the final format as `@smart_window_name`. Other tmux
components can render it with `#{E:@smart_window_name}` without copying the
naming logic.

## Agent integration

The pane title is the extraction interface. Any program can supply a semantic
name with:

```bash
tmux select-pane -T 'meaningful task name'
```

Terminal applications may set the same title through the normal terminal-title
escape sequence. Claude does this with task context by default.

Codex defaults its terminal title to the spinner and project name. Add the
thread field to `~/.codex/config.toml` so the plugin can name Codex windows for
the active chat:

```toml
[tui]
terminal_title = ["spinner", "thread"]
```

Use `/rename <name>` inside Codex when you want to set the chat name explicitly.
If no thread name is available, the plugin falls back to the current directory.
See the Codex [configuration reference](https://developers.openai.com/codex/config-reference/)
and [CLI reference](https://developers.openai.com/codex/cli/reference/) for the
supported title fields and commands.

## Explain a result

Run the read-only explanation command inside an affected pane:

```bash
~/.tmux/plugins/tmux-smart-window-name/scripts/explain
```

Target a different pane by its exact pane ID, for example:

```bash
~/.tmux/plugins/tmux-smart-window-name/scripts/explain -t '%12'
```

It prints the pane title, foreground command, current path, selected result, and
the window's `automatic-rename` state. Review paths before posting the output in
an issue.

## Workspace recovery

`tmux-workspace-recovery` restores saved window names and their
`automatic-rename` state. A restored automatic window resumes smart naming; a
saved manual window keeps its manual name.

## Development

Run the same checks as CI:

```bash
shellcheck --shell=bash smart-window-name.tmux scripts/explain \
  tests/integration/run.sh
for f in smart-window-name.tmux scripts/explain tests/integration/run.sh; do bash -n "$f"; done
tests/integration/run.sh
```

The integration test owns a throwaway tmux socket under `~/tmp`. It covers
semantic and generic titles, agent path fallback, custom options, automatic and
manual names, active-pane changes, and the explanation command.

See [CONTRIBUTING.md](CONTRIBUTING.md) for the naming invariants and contribution
workflow.
