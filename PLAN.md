# Plan

- [x] Port text content generation core to Zig (`generateTextContent`) with Lua-reference fixtures and truncation parity checks. (completed 2026-02-22 08:46 EST)
- [x] Port file-spec planning core to Zig (`planFiles`: category/extension/path/target_size) with Lua-reference parity vectors. (completed 2026-02-22 08:43 EST)
- [x] Port name and directory planning core to Zig (`generateFilename`, `generateDirname`, `planDirectoryStructure`) with Lua-reference parity tests. (completed 2026-02-22 08:37 EST)
- [x] Port PCG32 core (`nextU32`, `range`, `uniform`) to Zig with Lua-reference parity vectors. (completed 2026-02-22 08:31 EST)
- [x] Add Lua-vs-Zig parse parity integration harness over a seed/size matrix and include it in `./test`. (completed 2026-02-22 08:19 EST)
- [x] Add CLI coverage for default `gen-fake-tree-zig-parse` path and package/install a compiled helper binary with flake package checks. (completed 2026-02-22 01:14 EST)
- [x] Route `--seed` and `--max-size` through optional Zig parse backend (`GEN_FAKE_TREE_PARSE_BACKEND=zig`) with Lua fallback, covered by CLI tests. (completed 2026-02-22 01:06 EST)
- [x] Add Zig trim/classifier primitives (`trimAsciiWhitespace`, `isDecimalDigits`, `isHexDigits`) with failing-first set-based tests. (completed 2026-02-22 00:55 EST)
- [x] Add Zig `u64_to_hex` parity helper with failing-first tests (`0x` prefix, lowercase, no leading zeros). (completed 2026-02-22 00:44 EST)
- [x] Add Zig `parseSeed` core behavior with failing-first parity tests (decimal, 0x-hex, bare-hex, invalid input). (completed 2026-02-22 00:35 EST)
- [x] Add first Zig core module with parity behavior (`parseSize`) behind tests, keeping LuaJIT CLI unchanged. (completed 2026-02-22 00:31 EST)
- [x] Wire Zig unit tests into `./test` and flake check inputs. (completed 2026-02-22 00:31 EST)
- [x] Document the hybrid LuaJIT+Zig architecture in `CODE_MINIMAP.md` and `PROJECT_OVERVIEW.md`. (completed 2026-02-22 00:31 EST)
- [x] Add Nix flake package/dev shell/checks and top-level `./test`, `./build`, `./bm`, `./fuzz` scripts. (completed 2026-02-22 00:00 EST)
- [x] Add Garnix + GitHub CI wired to flake checks and `./test`. (completed 2026-02-22 00:00 EST)

## Documentation

- [x] Publish and verify an interactive README with a bounded WebAssembly tree planner and portable fixtures. (impact: 5, exposure: 10, upfront: 5, carrying: 2, id: 01a293cafa937e91b18c6e10e18d8fbe, done: 2026-12-20T09:31:35.889906822-05:00)
- [x] Save a generated fixture including file contents and manifest as an in-browser z7z archive. (impact: 5, exposure: 5, upfront: 5, carrying: 2, id: 01a293fcd68b769b83967e6b43b6376a, done: 2026-12-20T10:13:35.099941007-05:00)
- [x] Show one Ghostty block cursor that blinks only while the prompt has keyboard focus. (impact: 5, exposure: 10, upfront: 2, carrying: 1, id: 01a29484c4b375fc99013ac6afd581f3, done: 2026-12-20T13:40:24.247763298-05:00)
- [x] Migrate the shared index.html and README.html planner, prompt and exports to Elm with offline Nix checks and browser coverage. (impact: 5, exposure: 10, upfront: 8, carrying: 3, id: 01a294db527471759d49aeb6d49a709b, done: 2026-12-20T15:21:15.464345414-05:00)
- [x] Adopt the shared xattr_stream Ghostty renderer and cursor pulse after their publisher provides a tested revision and license. (impact: 5, exposure: 5, upfront: 2, carrying: 1, id: 01a294f38e5779fb9a158193ffb287e8, done: 2026-12-20T19:54:43.452539424-05:00)
- [x] Use the published LineEditor v1 in the Elm planner and distribute its MIT notice. (impact: 5, exposure: 5, upfront: 2, carrying: 1, id: 01a295bb776b75debc0e127ee85235a0, done: 2026-12-20T19:40:02.473613952-05:00)
- [x] Raise the demo file cap to 100 and show how to generate larger trees with the CLI. (impact: 5, exposure: 5, upfront: 2, carrying: 1, id: 01a2960be07e727ead0771660cff4c2c, done: 2026-12-20T19:42:32.754270280-05:00)
