{ stdenvNoCC, fetchurl }:
stdenvNoCC.mkDerivation rec {
  pname = "tailmux";
  version = "2.2.0";
  src = fetchurl {
    url = "https://github.com/growlyx/tailmux/releases/download/v${version}/tailmux_${version}_linux_amd64.tar.gz";
    sha256 = "1f0760aa53c80941861c1f3fa232cca777fad7f688b06dc50e4d482e25d8f8d3";
  };
  sourceRoot = ".";
  installPhase = ''install -Dm755 tailmux "$out/bin/tailmux"'';
}
