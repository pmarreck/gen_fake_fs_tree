{ pkgs, archiveZig }:
let
  z7z = pkgs.fetchurl {
    url = "https://codeload.github.com/pmarreck/z7z/tar.gz/da4b1a70c8805bf7418ebebfa961805a9cb2177d";
    hash = "sha256-Oa7v5hdZwDqMOV09fwkfS6oDWu6N7Q3uI/IGOmjZYgM=";
  };
  bzip = pkgs.fetchurl {
    url = "https://codeload.github.com/pmarreck/bzip2z/tar.gz/e63e5032a5538cc58ab149a2a2eb5759b5a91cea";
    hash = "sha256-xMkN1m12Qc/ai12Ab+joHDQ4zdVFfTy6mk9HiL6FRbA=";
  };
in pkgs.runCommand "tree-z7z-wasm" {
  nativeBuildInputs = [ archiveZig ];
} ''
  export HOME="$TMPDIR" ZIG_GLOBAL_CACHE_DIR="$TMPDIR/cache"
  mkdir -p "$out" z7z bzip
  tar xzf ${z7z} -C z7z --strip-components=1
  tar xzf ${bzip} -C bzip --strip-components=1
  cp z7z/LICENSE "$out/z7z-LICENSE"
  cp bzip/LICENSE "$out/bzip2z-LICENSE"
  cp ${./limits.zig} limits.zig
  cp ${./archive.zig} archive.zig
  zig build-exe -target wasm32-freestanding -O ReleaseSmall -fsingle-threaded \
    -fno-entry -rdynamic -fstrip --stack 2097152 --max-memory=50331648 \
    --dep archive -Mroot=archive.zig --dep bzip2z -Marchive=z7z/src/archive.zig \
    -Mbzip2z=bzip/src/lib.zig -femit-bin="$out/z7z.wasm"
''
