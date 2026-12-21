# The planner's verification loop, offline in the Nix sandbox: elm-format,
# elm-test-rs and elm-review. default.nix is the production build; a project
# flake exposes both as checks so `nix flake check` runs everything.
{ pkgs ? import <nixpkgs> { } }:
let
  inherit (pkgs) elmPackages;
  elm = elmPackages.elm;
  editor = import ./editor.nix { inherit pkgs; };
in
pkgs.stdenvNoCC.mkDerivation {
  name = "tree-planner-checks";
  src = pkgs.lib.fileset.toSource {
    root = ./.;
    fileset = pkgs.lib.fileset.unions [ ./elm.json ./src ./tests ./review/elm.json ./review/src ];
  };
  nativeBuildInputs = [ elm elmPackages.elm-format elmPackages.elm-test-rs elmPackages.elm-review pkgs.nodejs ];
  postPatch = editor.install;
  buildPhase = import ./nix/elm-home.nix {
    inherit pkgs elm;
    projects = [
      { elmJson = ./elm.json; sources = import ./elm-srcs.nix; }
      { elmJson = ./review/elm.json; sources = import ./review/elm-srcs.nix; }
    ];
    # elm-test-rs compiles its runner from this package; see the file.
    extraSources = [ (import ./nix/test-runner-srcs.nix) ];
    # elm-review 2.13.4 builds its own parseElm application with elm/json
    # 1.1.3. Keep it alongside the planner's 1.1.4 in the offline registry.
    parserPackages."elm/json" = {
      version = "1.1.3";
      sha256 = "sha256-0GNfMxN+StP8Mj+WuigORdxBr6UQdsU9nwT9ksLPXE4=";
    };
  } + ''
    export HOME="$TMPDIR"
    export GHCRTS="-N2" RAYON_NUM_THREADS=2
    elm-format --validate src tests review/src
    elm-test-rs --workers 1 --offline --compiler "$(command -v elm)"
    elm-review --offline --compiler "$(command -v elm)"
  '';
  installPhase = "touch $out";
}
