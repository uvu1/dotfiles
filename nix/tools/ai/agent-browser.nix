{ lib, stdenvNoCC, fetchurl, fetchFromGitHub, autoPatchelfHook, makeWrapper, stdenv, which }:
let
  version = "0.41.1";
  release = {
    x86_64-linux = {
      target = "linux-x64";
      hash = "sha256-KokpW2Ld1JeYapqAtS4dvkwfa9aP/eZ+qugu7CIGr2E=";
    };
    aarch64-darwin = {
      target = "darwin-arm64";
      hash = "sha256-Y7Cpe4WlS0ybKHExivdBBMKbgKvVB7U6MDFohOBihUs=";
    };
  }.${stdenv.hostPlatform.system};
  # The standalone executable looks for both skill directories next to bin/.
  skills = fetchFromGitHub {
    owner = "vercel-labs";
    repo = "agent-browser";
    tag = "v${version}";
    hash = "sha256-/YPVYdRNhOkW09WF63xhSwELNzv/D1cOvQep5taIlVQ=";
  };
in
stdenvNoCC.mkDerivation {
  pname = "agent-browser";
  inherit version;
  src = fetchurl {
    url = "https://github.com/vercel-labs/agent-browser/releases/download/v${version}/agent-browser-${release.target}";
    inherit (release) hash;
  };
  dontUnpack = true;
  dontStrip = true;
  nativeBuildInputs = [ makeWrapper ] ++ lib.optional stdenv.isLinux autoPatchelfHook;
  buildInputs = lib.optional stdenv.isLinux stdenv.cc.cc.lib;
  installPhase = ''
    install -Dm755 "$src" "$out/bin/agent-browser"
    cp -r ${skills}/skills ${skills}/skill-data "$out/"
    wrapProgram "$out/bin/agent-browser" --suffix PATH : ${lib.makeBinPath [ which ]}
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    export HOME="$TMPDIR"
    "$out/bin/agent-browser" --version | grep -F '${version}'
    "$out/bin/agent-browser" skills get core > /dev/null
  '';
}
