{ config, isPersonal, lib, pkgs, ... }:
let
  common = {
    init.defaultBranch = "main";
    ghq.root = "~/repo";
    core = {
      editor = "nvim";
      pager = "delta";
    };
  };
in
{
  programs.git = {
    enable = isPersonal;
    settings = lib.mkMerge [
      common
      (lib.mkIf isPersonal {
        user.name = "uvu1";
        user.email = "53385458+uvu1@users.noreply.github.com";
      })
      (lib.mkIf pkgs.stdenv.isLinux { core.sshCommand = "ssh"; })
    ];
  };

  # Keep the workplace's Git identity and signing settings outside Home Manager.
  home.packages = lib.optional (!isPersonal) pkgs.git;
  xdg.configFile."dotfiles/git-common.conf" = lib.mkIf (!isPersonal) {
    text = lib.generators.toGitINI common;
  };
  home.activation.workGit = lib.mkIf (!isPersonal) (config.lib.dag.entryAfter [ "linkGeneration" ] ''
    (export PATH="${pkgs.git}/bin:$PATH"
     run ${pkgs.bash}/bin/bash ${./include-work-git.sh})
  '');
}
