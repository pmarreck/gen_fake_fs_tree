{
	description = "Deterministic fake filesystem tree generator (LuaJIT)";

	inputs = {
		nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
		flake-utils.url = "github:numtide/flake-utils";
		zig-overlay = {
			url = "github:mitchellh/zig-overlay/290ee50a903c5a301ebc71b7c94491f0db7d6917";
			inputs.nixpkgs.follows = "nixpkgs";
		};
	};

	outputs = { self, nixpkgs, flake-utils, zig-overlay }:
		let
			supportedSystems = [
				"x86_64-linux"
				"aarch64-linux"
				"x86_64-darwin"
				"aarch64-darwin"
			];
		in
		flake-utils.lib.eachSystem supportedSystems (
			system:
			let
				pkgs = import nixpkgs { inherit system; };
				runtimeDeps = with pkgs; [
					bash
					coreutils
					diffutils
					file
					findutils
					ffmpeg
					gawk
					gnugrep
					gnused
					libjxl
					luajit
					xxHash
				];
				testDeps = runtimeDeps ++ [ pkgs.zig pkgs.nodejs pkgs._7zz ];
				pages = import ./web/pages.nix {
					inherit pkgs self;
					archiveZig = zig-overlay.packages.${system}."0.16.0";
				};
			in
			{
				packages.pages = pages;
				packages.frontend = import ./web/elm { inherit pkgs; };
				checks.frontend = self.packages.${system}.frontend;
				checks.elm = import ./web/elm/checks.nix { inherit pkgs; };
				packages.default = pkgs.stdenvNoCC.mkDerivation {
					pname = "gen-fake-tree";
					version = "0.1.0";
					src = ./.;
					dontConfigure = true;
					dontBuild = true;
					doInstallCheck = true;
					nativeBuildInputs = [ pkgs.makeWrapper pkgs.zig ];

					installPhase = ''
						runHook preInstall
						install -Dm755 gen-fake-tree "$out/bin/gen-fake-tree"
						install -Dm644 data/dictionary.txt "$out/bin/data/dictionary.txt"
						install -Dm755 tests/cli/gen-fake-tree_test "$out/bin/tests/cli/gen-fake-tree_test"
						export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/zig-global-cache"
						export ZIG_LOCAL_CACHE_DIR="$TMPDIR/zig-local-cache"
						mkdir -p "$ZIG_GLOBAL_CACHE_DIR" "$ZIG_LOCAL_CACHE_DIR"
						zig build-exe -O ReleaseFast \
							--dep core \
							-Mmain=src/zig_parse_bridge.zig \
							-Mcore=src/core.zig \
							-femit-bin="$out/bin/gen-fake-tree-zig-parse"
						patchShebangs "$out/bin/gen-fake-tree" "$out/bin/tests/cli/gen-fake-tree_test"
						wrapProgram "$out/bin/gen-fake-tree" \
							--prefix PATH : "$out/bin:${pkgs.lib.makeBinPath runtimeDeps}"
						runHook postInstall
					'';

					installCheckPhase = ''
						test -x "$out/bin/gen-fake-tree-zig-parse"
						"$out/bin/gen-fake-tree-zig-parse" seed 0x2a | grep -qx '42'
						"$out/bin/gen-fake-tree-zig-parse" size 1K | grep -qx '1024'
					'';
				};

				apps.default = {
					type = "app";
					program = "${self.packages.${system}.default}/bin/gen-fake-tree";
					meta = {
						description = "Deterministic fake filesystem tree generator";
					};
				};

				devShells.default = pkgs.mkShell {
					TREE_RENDERER_CHECK = "${(import ./web/ghostty.nix { inherit pkgs; }).checks}/renderer-check.mjs";
					packages = testDeps ++ (with pkgs; [
						elmPackages.elm
						elmPackages.elm-format
						elmPackages.elm-test-rs
						elmPackages.elm-review
						elm2nix
						hyperfine
						nixpkgs-fmt
					]);
				};

				checks.test = pkgs.stdenvNoCC.mkDerivation {
					pname = "gen-fake-tree-test";
					version = "0.1.0";
					src = ./.;
					dontConfigure = true;
					dontBuild = true;
					nativeBuildInputs = testDeps;
					doCheck = true;
					TREE_PAGES = pages;
					TREE_ELM_CHECK = self.checks.${system}.elm;

					checkPhase = ''
						runHook preCheck
						patchShebangs ./gen-fake-tree ./gen-fake-tree-zig-parse ./test ./big_o ./tests
						export HOME="$TMPDIR/home"
						mkdir -p "$HOME"
						export PATH="$PWD:${pkgs.lib.makeBinPath testDeps}:$PATH"
						./test
						runHook postCheck
					'';

					installPhase = ''
						mkdir -p "$out"
						echo "ok" > "$out/result"
					'';
				};

				checks.package = self.packages.${system}.default;
			}
		) // {
			overlays.default = final: _prev: {
				gen-fake-tree = self.packages.${final.system}.default;
			};
		};
}
