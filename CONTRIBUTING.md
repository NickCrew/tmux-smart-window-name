# Contributing

## Local workflow

Open a pull request from a short-lived branch.

Run the complete gate with:

```bash
shellcheck --shell=bash smart-window-name.tmux scripts/explain \
  tests/integration/run.sh
for f in smart-window-name.tmux scripts/explain tests/integration/run.sh; do bash -n "$f"; done
tests/integration/run.sh
```

The integration suite starts a tmux server on a unique socket under `~/tmp`.
Never test naming changes against a daily tmux server.

## Naming invariants

- The plugin uses native tmux formats. It starts no background process.
- A meaningful pane title wins over the current path and command.
- Leading non-alphanumeric title glyphs are removed.
- Hostname, empty, generic agent, and bare-version titles fall back safely.
- Agent-like commands may use the current directory basename. Other commands
  remain visible as commands.
- The active pane supplies the automatic name for a multi-pane window.
- A manual `rename-window` disables automatic naming for that window, which
  preserves the manual name.
- The plugin claims no key, hook, status format, or pane-border format.
- User-provided regular expressions are data inside a tmux format and are never
  evaluated by a shell.
