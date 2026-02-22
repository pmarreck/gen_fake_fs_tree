# RULES

- `./test` is the canonical full test command and must remain green before commits.
- Keep deterministic behavior as a non-negotiable contract.
- Do not introduce absolute machine-specific paths in runtime logic.
- Keep dictionary availability deterministic (`data/dictionary.txt` is required in repo/package).
- CI must exercise the same top-level commands developers run locally.
