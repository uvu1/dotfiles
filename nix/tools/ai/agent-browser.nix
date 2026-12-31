{ lib, stdenvNoCC, fetchurl, fetchFromGitHub, autoPatchelfHook, makeWrapper, stdenv, which }:
let
  inherit (lib.importJSON ./agent-browser.json) version assets sourceHash;
  target = {
    x86_64-linux = "linux-x64";
    aarch64-darwin = "darwin-arm64";
  }.${stdenv.hostPlatform.system};
  # The standalone executable looks for both skill directories next to bin/.
  skills = fetchFromGitHub {
    owner = "vercel-labs";
    repo = "agent-browser";
    tag = "v${version}";
    hash = sourceHash;
  };
in
stdenvNoCC.mkDerivation {
  pname = "agent-browser";
  inherit version;
  src = fetchurl {
    url = "https://github.com/vercel-labs/agent-browser/releases/download/v${version}/agent-browser-${target}";
    hash = assets.${target};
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
