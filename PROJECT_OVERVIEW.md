# Project Overview

## Goal

`gen-fake-tree` creates deterministic fake filesystem trees from a seed. The same seed and options must produce byte-identical trees, enabling stable test fixtures for compression, backup, parity, and validation tooling.

## Scope

- Generate nested directories and mixed file types.
- Enforce configurable limits (`--max-files`, `--max-size`, `--max-depth`).
- Emit a manifest with per-file size and xxh64.
- Stay portable across Linux and macOS through a Nix-managed toolchain.
- Migrate behavior incrementally to Zig core modules while preserving CLI parity.
- Allow opt-in Zig-backed argument parsing paths while retaining Lua fallback safety.

## Terminology

- Deterministic: same input seed/options => same output bytes.
- Plan-Then-Execute: first compute structure/content plan from PRNG, then materialize files.
- Manifest: `.gen-fake-tree-manifest.json` summary of generated outputs.
- Hybrid migration: LuaJIT CLI remains production path while Zig modules are introduced behind parity tests.
