{ inputs, lib, pkgs, unstable, workMac, wsl, ... }:
let
  # npm の公式配布物は依存を同梱している。実行する Node も固定する。
  ccstatusline = pkgs.stdenvNoCC.mkDerivation rec {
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
  };

  # 共通の日常 CLI。
  # yq は yq-go（pkgs.yq は別物の Python 実装）、delta は git-delta ではなく delta、
  # ykman は yubikey-manager。
  cliTools = lib.optional (!workMac) ccstatusline ++ [
    unstable.bat
    unstable.delta
    unstable.eza
    unstable.fd
    unstable.fzf
    unstable.gh
    unstable.ghq
    unstable.jq
    unstable.lazygit
    unstable.openssh
    unstable.ripgrep
    unstable.starship
    unstable.tmux
    unstable.tree-sitter
    unstable.yq-go
    unstable.zoxide
  ];
in
{
  imports = [ ./development.nix ../tools/containers ../tools/shell ../tools/tmux ../tools/herdr ../tools/git ../tools/neovim ]
    ++ lib.optionals (!workMac) [ ../tools/ai ../tools/pi ];
  _module.args.unstable = import inputs.nixpkgs-unstable {
    system = pkgs.stdenv.hostPlatform.system;
    config.allowUnfreePredicate = p: lib.getName p == "1password-cli";
  };
  home.stateVersion = "26.05";

  home.packages = [
    pkgs.curl
    unstable.mise
    pkgs.sheldon
    pkgs.zsh
  ] ++ cliTools ++ lib.optional (!wsl) unstable.yubikey-manager ++ lib.optionals pkgs.stdenv.isLinux [
    pkgs.gcc
    pkgs.wl-clipboard
  ];

  # プロジェクトの .envrc から flake devshell を自動で読み込む。
  # nix-direnv は devshell を GC root に登録し、再入時の再評価と
  # nix store GC による巻き添え削除（texlive 等の大きな closure）を防ぐ。
  # programs.zsh 未使用で HM の zsh integration が .zshrc に届かないため、
  # hook は nix/tools/shell/sheldon.nix 側で入れる。
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    enableZshIntegration = false;
  };

  programs.home-manager.enable = true;
}
