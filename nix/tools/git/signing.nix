{ lib, pkgs, wsl, ... }:
{
  programs.git.settings = {
    user.signingKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKBASQWjEFevq1IhdQ2aft+weTImIFDfrjPKKOBiqL8r";
    commit.gpgSign = true;
    gpg.format = "ssh";
    # On the VM, leave Git's default ssh-keygen in place for the forwarded agent.
    gpg.ssh.program = lib.mkIf (wsl || pkgs.stdenv.isDarwin) (
      if wsl then "/mnt/c/Users/uvu1/AppData/Local/Microsoft/WindowsApps/op-ssh-sign-wsl.exe"
      else "/Applications/1Password.app/Contents/MacOS/op-ssh-sign"
    );
  };
}
