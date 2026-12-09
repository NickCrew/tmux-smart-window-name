# Tests

Run the integration suite from the repository root:

```sh
./tests/integration/run.sh
```

The suite uses an isolated tmux server to verify plugin loading, default and
configured name selection, Unicode-safe display-cell truncation, automatic and
manual renaming, multi-pane behavior, invalid configuration handling, and the
explain command.
