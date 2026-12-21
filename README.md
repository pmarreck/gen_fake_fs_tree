# gen-fake-tree

Reproduce a file search or backup bug without sharing your files. Give
the `gen-fake-tree` CLI a seed, file count, depth and byte budget. From
a checkout, try seed `2159` for two logs at different depths and a space
in one filename.

```sh
nix run . -- --seed 2159 --path ./fixture \
  --max-files 4 --max-depth 2 --max-size 64K
```

```text
Done: 4 files, 12.1K total
```

[Try the interactive tree planner](https://pmarreck.github.io/gen_fake_fs_tree/README.html)
to edit the seed, preview paths and save a path list or a compressed .7z archive.
The browser demo allows up to 100 files, 5 levels and 1,024 KiB. The CLI
defaults to 100 files. Set `--max-files` higher for larger trees and increase
`--max-size` if you hit the byte budget first.

<!-- guide -->

## Check the result

The CLI mixes text, source, binary and image files. Use a fresh output directory for each run. The CLI can overwrite matching
paths and leaves unrelated files in place. In this example the four files
total 12,351 bytes. The extra `.gen-fake-tree-manifest.json` records each
path, type, size and xxh64 checksum. Image encoding can change final sizes,
so treat the size limit as a planning budget.

Run `glob 'fixture/**/*.log'` with the glob CLI. It should find both paths.

```text
fixture/pah/honking_Bernese.log
fixture/pah/mashed/hoaxing_saddens gondola.log
```

## Share a fixture

Choose **Save .7z** to download the displayed tree. The browser generates
the files and compresses them locally with [z7z](https://github.com/pmarreck/z7z)
using LZMA2. Extract the archive to get a `fixture/` directory with all
the planned files, empty directories and a checksum manifest. You can
cancel compression or reset the example.

PNG and JPEG XL use lossless browser encoders. Encoded byte counts and
checksums can differ from the CLI. The archive keeps every planned path,
even when image encoding takes the result over the planning budget.

For name and traversal tests, **Save paths** writes one relative path per
line. Keep spaces literal, use `/` between components and end directory names with `/`.
The root and manifest are implicit. Here is the complete path list for
the example, including directories.

```text
pah/
pah/mashed/
pah/mashed/hoaxing_saddens gondola.log
pah/allegoric.md
equivocal.json
pah/honking_Bernese.log
```

A test harness can create each directory and use empty files for the
remaining entries. Point FSearch at that directory to index it, expand
patterns with glob or inspect the layout with dirtree.

## Build and test

Run `nix build` for the CLI and `nix develop -c ./test` for the full suite.
Run `nix build .#pages -o result-pages` and open `result-pages/README.html`
for the offline demo. The browser runs the Zig planner and archive writer
in WebAssembly with the bundled dictionary.

Both Pages URLs use the same Elm application. Enter four numbers at the
prompt or paste a command such as
`gen-fake-tree --seed 0x269 --max-files 9 --max-depth 3 --max-size 123K`.
Press Enter to run it. The browser uses the example limits for omitted
options and writes only to a virtual `./fixture` directory. Type `help`
for the supported flags or `reset` to start over.

The suite checks formatting, Elm tests, elm-review, native planner parity
and independent archive extraction. For the browser release check, install
Chromium and run `nix develop -c node tests/browser/guide.mjs result-pages`
after building Pages. Set `CHROMIUM` to the browser executable if needed.
