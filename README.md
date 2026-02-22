# gen-fake-tree

Deterministic fake directory hierarchy generator for testing compression, validation, and parity workflows.

## Quick start

```bash
nix develop -c ./test
nix run . -- --seed 0xDEADBEEF --path ./tmp/tree --max-files 50 --max-size 10M --max-depth 4
```

## Repo layout

- `gen-fake-tree`: LuaJIT CLI entrypoint.
- `data/dictionary.txt`: source wordlist used for path and content generation.
- `tests/cli/gen-fake-tree_test`: CLI test suite.
- `test`: aggregate test runner.
- `flake.nix`: package, dev shell, and checks.
