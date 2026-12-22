{ config, lib, pkgs, wsl, workMac, ... }:
let
  common = { init.defaultBranch = "main"; ghq.root = "~/repo"; core = { editor = "nvim"; pager = "delta"; }; };
  personalSigner = !workMac && (pkgs.stdenv.isDarwin || wsl);
in
{
  programs.git = {
    enable = !workMac;
    settings = lib.mkMerge [
      common
      (lib.mkIf (!workMac) {
        user.name = "uvu1";
        user.email = "53385458+uvu1@users.noreply.github.com";
      })
      (lib.mkIf pkgs.stdenv.isLinux { core.sshCommand = "ssh"; })
      (lib.mkIf (personalSigner || config.programs.herdrFollowInput.enable) {
        user.signingKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKBASQWjEFevq1IhdQ2aft+weTImIFDfrjPKKOBiqL8r";
        commit.gpgSign = true;
        gpg.format = "ssh";
        # The VM uses Git's default ssh-keygen with the forwarded SSH_AUTH_SOCK.
        gpg.ssh.program = lib.mkIf personalSigner (if wsl
          then "/mnt/c/Users/uvu1/AppData/Local/Microsoft/WindowsApps/op-ssh-sign-wsl.exe"
          else "/Applications/1Password.app/Contents/MacOS/op-ssh-sign");
      })
    ];
  };
  home.packages = lib.optional workMac pkgs.git;
  xdg.configFile."dotfiles/git-common.conf" = lib.mkIf workMac {
    text = lib.generators.toGitINI common;
  };
  home.activation.workGit = lib.mkIf workMac (config.lib.dag.entryAfter [ "linkGeneration" ] ''
    (export PATH="${pkgs.git}/bin:$PATH"
     run ${pkgs.bash}/bin/bash ${./include-work-git.sh})
  '');
}
