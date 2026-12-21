# The offline checks and production build compile the same unmodified source.
{ pkgs }:
let
  revision = "e847b1792e4ebeab56bbdd3c4432c43632c28b23";
  base = "https://raw.githubusercontent.com/pmarreck/xattr_stream/${revision}/web/shared/ghostty/v1";
  source = pkgs.fetchurl {
    url = "${base}/LineEditor.elm";
    hash = "sha256-+H6eCpHD1NW6vtiRHkPFMDZdXzPGyyDT5eCYjaQPxmc=";
  };
in
{
  install = ''
    test ! -e src/LineEditor.elm
    cp ${source} src/LineEditor.elm
  '';
  notice = "LineEditor v1 (xattr_stream ${revision})";
  license = pkgs.fetchurl {
    url = "${base}/LICENSE";
    hash = "sha256-Iz258IS7MCPDDBtGWsLOo6GMHKr2vEVcyrMWx/IxYnY=";
  };
}
