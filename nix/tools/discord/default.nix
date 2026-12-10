{ pkgs, ... }:
let
  # lazy-lock.json の cord.nvim と同じ版の RPC サーバーを使う。
  cordServer = let
    system = pkgs.stdenv.hostPlatform.system;
    hashes = {
      x86_64-linux = "bb3d52b7dab29f1f49dc5efa81ec58b00e728adafc43fa6ff88faf94efa24b3b";
      aarch64-darwin = "5cf183301c7880f626539172835c7c1b491838af309433467d79a629338e72ff";
    };
    binary = pkgs.fetchurl {
      url = "https://github.com/vyfor/cord.nvim/releases/download/v2.3.29/${system}-cord";
      sha256 = hashes.${system};
    };
  in pkgs.runCommand "cord-2.3.29" {} ''
    install -Dm755 ${binary} "$out/bin/cord"
  '';
in
{
  home.packages = [ cordServer ];
}
