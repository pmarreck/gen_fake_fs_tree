# Code Minimap

## Root

- `gen-fake-tree`
  - LuaJIT CLI.
  - Implements seed parsing, PCG32 PRNG, file/dir planning, content generation, xxh64 hashing, manifest writing, and CLI arg handling.
  - Supports optional Zig-backed parse backend for `--seed` and `--max-size` via `GEN_FAKE_TREE_PARSE_BACKEND=zig` (`GEN_FAKE_TREE_ZIG_PARSE_CMD` override), with Lua fallback.
  - `--test` runs colocated test scripts with repo/local-path-first resolution.

- `gen-fake-tree-zig-parse`
  - Bash entrypoint that runs Zig parse bridge (`src/zig_parse_bridge.zig`) for `seed`/`size` parsing.

- `test`
  - Bash aggregate test runner.
  - Discovers `_test` scripts under `tests/unit`, `tests/integration`, and `tests/cli` and returns aggregated failure code.

- `build`
  - Bash build entrypoint.
  - Runs `nix build .#default`; optional `--test` runs `nix develop -c ./test`.

- `bm`
  - Placeholder benchmark runner entrypoint.

- `fuzz`
  - Placeholder fuzz runner entrypoint.

- `flake.nix`
  - Defines package, app, dev shell, and checks across Linux/macOS systems.
  - Package build compiles and installs `gen-fake-tree-zig-parse` binary and validates it in `checks.package`.

- `flake.lock`
  - Pins flake inputs (`nixpkgs`, `flake-utils`, `systems`) for reproducible CI and local dev environments.

- `.garnix.yml`
  - Garnix attribute list to build/check on Linux/macOS architectures.

- `.github/workflows/ci.yml`
  - GitHub Actions workflow running flake checks, tests, and build on ubuntu/macos.

- `README.md`
  - Usage quick-start and layout summary.

- `PROJECT_OVERVIEW.md`
  - High-level product goals and terms.

- `RULES.md`
  - Repo guardrails.

- `PLAN.md`
  - Current work checklist and status.

## Data

- `data/dictionary.txt`
  - Wordlist used for deterministic names and text/source content generation.

## Tests

- `tests/unit/zig-core_test`
  - Bash wrapper that runs Zig unit tests for core modules.

- `tests/unit/zig_core_tests.zig`
  - Parity-oriented unit tests for Zig core behavior (`parseSize`, `parseSeed`, `u64ToHexLower`, PCG32 sequences/distributions, name/directory planning paths, file-spec planning vectors, and text-content fixtures).

- `tests/cli/gen-fake-tree_test`
  - End-to-end CLI behavior checks (flags, determinism, constraints, manifest integrity, Zig parse backend invocation/default path).

- `tests/unit/.gitkeep`
  - Placeholder for future unit tests.

- `tests/integration/.gitkeep`
  - Keeps the integration test directory tracked when minimal checkouts omit additional files.

- `tests/integration/lua_zig_parse_parity_test`
  - Integration parity harness that compares full generated trees between Lua-default mode and Zig-parse mode across a deterministic seed/size matrix.

## Zig Core

- `src/core.zig`
  - Initial Zig core module.
  - Exposes deterministic parsing utilities `parseSize` and `parseSeed`.
  - Exposes reusable primitives `trimAsciiWhitespace`, `isDecimalDigits`, and `isHexDigits`.
  - Exposes deterministic formatting utility `u64ToHexLower` (Lua-parity `0x` lowercase hex output).
  - Exposes deterministic `Pcg32` RNG with `nextU32`, bounded `range`, and `uniform` methods validated against Lua reference vectors.
  - Exposes `NamePlanner` for deterministic filename generation, dirname generation, directory-structure planning, file-spec planning (`planFiles`), and text-content generation (`generateTextContent`) with owned-string lifecycle helpers.
  - Exposes typed error sets `ParseSizeError` and `ParseSeedError`.

- `src/zig_parse_bridge.zig`
  - Small Zig CLI bridge that parses `seed` or `size` input via `src/core.zig` and emits decimal output for Lua consumption.
