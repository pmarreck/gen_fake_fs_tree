{
	description = "Deterministic fake filesystem tree generator (LuaJIT)";

	inputs = {
		nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
		flake-utils.url = "github:numtide/flake-utils";
	};

	outputs = { self, nixpkgs, flake-utils }:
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
					testDeps = runtimeDeps ++ [ pkgs.zig ];
				in
				{
				packages.default = pkgs.stdenvNoCC.mkDerivation {
					pname = "gen-fake-tree";
					version = "0.1.0";
					src = ./.;
					dontConfigure = true;
					dontBuild = true;
					nativeBuildInputs = [ pkgs.makeWrapper ];

					installPhase = ''
						runHook preInstall
						install -Dm755 gen-fake-tree "$out/bin/gen-fake-tree"
						install -Dm644 data/dictionary.txt "$out/bin/data/dictionary.txt"
						install -Dm755 tests/cli/gen-fake-tree_test "$out/bin/tests/cli/gen-fake-tree_test"
						patchShebangs "$out/bin/gen-fake-tree" "$out/bin/tests/cli/gen-fake-tree_test"
						wrapProgram "$out/bin/gen-fake-tree" \
							--prefix PATH : "$out/bin:${pkgs.lib.makeBinPath runtimeDeps}"
						runHook postInstall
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
						packages = testDeps ++ (with pkgs; [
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

					checkPhase = ''
						runHook preCheck
							patchShebangs ./gen-fake-tree ./test ./tests/cli/gen-fake-tree_test ./tests/unit/zig-core_test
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
			}
		) // {
			overlays.default = final: _prev: {
				gen-fake-tree = self.packages.${final.system}.default;
			};
		};
}
