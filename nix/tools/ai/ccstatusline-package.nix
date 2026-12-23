{ pkgs, unstable }:
# npm の公式配布物は依存を同梱している。実行する Node も固定する。
pkgs.stdenvNoCC.mkDerivation rec {
  pname = "ccstatusline";
  version = "2.2.34";
  src = pkgs.fetchurl {
    url = "https://registry.npmjs.org/ccstatusline/-/ccstatusline-${version}.tgz";
    hash = "sha512-RREgeGegR19S4e8ukMzPf0E/2TZDuWTBT6iCT483TPP/7X6uqeGH16AUJEcaUsWDd9+3besf1B7ZCLyLJG81fw==";
  };
  nativeBuildInputs = [ pkgs.makeWrapper ];
  installPhase = ''
    mkdir -p "$out/lib/ccstatusline" "$out/bin"
    cp -r dist package.json "$out/lib/ccstatusline/"
    makeWrapper ${unstable.nodejs_24}/bin/node "$out/bin/ccstatusline" \
      --add-flags "$out/lib/ccstatusline/dist/ccstatusline.js"
  '';
}
