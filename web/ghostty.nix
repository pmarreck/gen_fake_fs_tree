# Use the published Ghostty Web 0.4 adapter in the page and in the browser
# checks. Only the adapter belongs in the shipped HTML.
{ pkgs }:
let
  revision = "9bc6368c499c60d5c1f307ad6afacb800ba555a2";
  fetch = name: hash: pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/pmarreck/xattr_stream/${revision}/web/shared/ghostty/v1/${name}";
    inherit hash;
  };
  adapter = fetch "ghostty.mjs" "sha256-4sC0jIh7OLUTU6kNE2cW43DKs7nJf4/pnHjfZ3X5mZI=";
  frames = fetch "frames.mjs" "sha256-aIaC/F1UfAqbbsEfs9tyN+wVppqRdd6cUPbwopE0Ick=";
  check = fetch "renderer-check.mjs" "sha256-VTvg0TzjEjCL4CJZ9m3s5yh2IRkfZhgj972G3AmzjqM=";
in
{
  inherit adapter;
  notice = "Ghostty renderer v1 (xattr_stream ${revision})";
  license = fetch "LICENSE" "sha256-Iz258IS7MCPDDBtGWsLOo6GMHKr2vEVcyrMWx/IxYnY=";
  checks = pkgs.runCommand "ghostty-browser-checks" { } ''
    mkdir -p "$out"
    cp ${adapter} "$out/ghostty.mjs"
    cp ${frames} "$out/frames.mjs"
    cp ${check} "$out/renderer-check.mjs"
  '';
}
