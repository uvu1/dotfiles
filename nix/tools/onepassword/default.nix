{ config, lib, pkgs, unstable, wsl, ... }:
let
  cfg = config.dotfiles.onePassword;
  # Only the op subprocess receives the VM's service account token.
  devOp = pkgs.writeShellScript "dev-op" ''
    tokenFile="$HOME/.config/op/dev-apikeys.token"
    [[ -s "$tokenFile" ]] || exit 1
    OP_SERVICE_ACCOUNT_TOKEN=$(<"$tokenFile") || exit 1
    [[ "$OP_SERVICE_ACCOUNT_TOKEN" == ops_* ]] || exit 1
    export OP_SERVICE_ACCOUNT_TOKEN
    exec ${unstable._1password-cli}/bin/op "$@"
  '';
in
{
  options.dotfiles.onePassword = {
    serviceAccount.enable = lib.mkEnableOption "the dev-apikeys service account instead of desktop sign-in";
    systemCommand = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "NixOS desktop integration wrapper, when provided by the host.";
    };
    command = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      description = "Executable for non-interactive 1Password reads on this host.";
    };
  };

  config = {
    home.packages = lib.optional (!wsl && cfg.systemCommand == null) unstable._1password-cli;
    dotfiles.onePassword.command =
      if cfg.serviceAccount.enable then "${devOp}"
      else if cfg.systemCommand != null then cfg.systemCommand
      else if wsl then "${config.home.homeDirectory}/.local/bin/op.exe"
      else "${unstable._1password-cli}/bin/op";
  };
}
