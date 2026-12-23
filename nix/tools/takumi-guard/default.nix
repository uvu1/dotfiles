{ config, lib, pkgs, unstable, ... }:
let
  op = config.dotfiles.onePassword;
  tools = [
    unstable.nodejs_24
    unstable.ruby_4_0
    unstable.go
    pkgs.coreutils
    pkgs.gnugrep
  ];
in
{
  imports = [ ../onepassword ];

  home.activation.takumiGuard = config.lib.dag.entryAfter [ "linkGeneration" ] ''
    (export PATH="${lib.makeBinPath tools}:$HOME/.local/bin:$newGenPath/home-path/bin:$PATH"
     ${lib.optionalString op.serviceAccount.enable "export TAKUMI_OP_BIN=${op.command}"}
     run ${pkgs.bash}/bin/bash ${./sync-takumi-guard.sh})
  '';
}
