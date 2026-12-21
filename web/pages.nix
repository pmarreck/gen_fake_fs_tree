{ pkgs, self, archiveZig }:
let
  frontend = import ./elm { inherit pkgs; };
  renderer = import ./ghostty.nix { inherit pkgs; };
  archive = import ./archive.nix { inherit pkgs archiveZig; };
  jxl = pkgs.fetchurl {
    url = "https://registry.npmjs.org/@jsquash/jxl/-/jxl-1.3.0.tgz";
    hash = "sha256-c3xuR0khOkaqsaKzmu1bxSfgbwOQ06TjN+0AbDSah2s=";
  };
  jxlLicense = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/libjxl/libjxl/v0.10.3/LICENSE";
    hash = "sha256-hAWTICKlVjgMLYwnLv8VSpI/6xlyM/NIzl9zNPsKXt4=";
  };
  ghostty = pkgs.fetchurl {
    url = "https://registry.npmjs.org/ghostty-web/-/ghostty-web-0.4.0.tgz";
    hash = "sha256-kL9HO2x/Q6teUu6Y2CleBPscawe5KOl5VInfHoy4gC4=";
  };
  planner = pkgs.runCommand "tree-planner.wasm" {
    nativeBuildInputs = [ pkgs.zig ];
  } ''
    export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/zig-global-cache"
    export ZIG_LOCAL_CACHE_DIR="$TMPDIR/zig-local-cache"
    cp ${./content.zig} content.zig
    cp ${./limits.zig} limits.zig
    cp ${./planner.zig} planner.zig
    ln -s ${../data/dictionary.txt} dictionary.txt
    zig build-exe -target wasm32-freestanding -O ReleaseSmall -fno-entry -rdynamic \
      --dep core -Mroot=planner.zig -Mcore=${../src/core.zig} -femit-bin="$out"
  '';
in pkgs.runCommand "gen-fake-tree-pages" {
  nativeBuildInputs = [ pkgs.nodejs pkgs.pandoc pkgs.librsvg ];
  FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ pkgs.dejavu_fonts ]; };
  revision = self.rev or "unversioned";
  count = toString (self.revCount or 0);
} ''
  export XDG_CACHE_HOME="$TMPDIR/cache"
  tar -xzf ${ghostty} package/dist/ghostty-web.umd.cjs package/LICENSE
  mkdir jxl
  tar -xzf ${jxl} -C jxl --strip-components=1 package/LICENSE package/codec/enc/jxl_enc.js package/codec/enc/jxl_enc.wasm
  ln -s ${archive} archive
  ln -s ${jxlLicense} libjxl-LICENSE
  mkdir "$out"
  cp -r ${./.} web
  cp ${frontend}/elm.min.js elm.js
  cp ${renderer.adapter} ghostty.mjs
  echo "${renderer.notice}" > renderer-license
  cat ${renderer.license} >> renderer-license
  cp ${frontend}/licenses elm-licenses
  cp ${../README.md} README.md
  node web/generate.mjs ${planner} "$out"
  rsvg-convert web/icon.svg -w 180 -h 180 -o "$out/icon.png"
  rsvg-convert web/card.svg -o "$out/card.png"
''
