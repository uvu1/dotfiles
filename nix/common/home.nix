# Select modules before Home Manager evaluates their options.
{ isPersonal, wsl ? false }:
{ inputs, lib, pkgs, unstable, ... }:
let
  # 共通の日常 CLI。
  # yq は yq-go（pkgs.yq は別物の Python 実装）、delta は git-delta ではなく delta、
  # ykman は yubikey-manager。
  cliTools = [
    unstable.bat
    unstable.delta
    (pkgs.callPackage ../tools/dotflow/package.nix { src = inputs.dotflow-src; })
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
  imports = [
    ./development.nix
    ../tools/containers
    ../tools/shell
    ../tools/tmux
    ../tools/herdr
    ../tools/git
    ../tools/neovim
  ] ++ lib.optionals isPersonal [
    ../tools/ai
    ../tools/pi
    ../tools/wakatime
  ];

  _module.args = {
    inherit isPersonal wsl;
    unstable = import inputs.nixpkgs-unstable {
      system = pkgs.stdenv.hostPlatform.system;
      config.allowUnfreePredicate = p: isPersonal && lib.elem (lib.getName p) [ "1password-cli" "claude-code" ];
    };
  };

  home.stateVersion = "26.05";

  home.packages = [
    pkgs.curl
    unstable.mise
    pkgs.sheldon
    pkgs.zsh
  ]
  ++ cliTools
  ++ lib.optional (!wsl) unstable.yubikey-manager
  ++ lib.optionals pkgs.stdenv.isLinux [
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
