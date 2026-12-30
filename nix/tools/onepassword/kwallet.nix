{ config, pkgs, osConfig, ... }:
let
  gpg = osConfig.programs.gnupg.package;
  helper = pkgs.writeShellScriptBin "kwallet-gpg" ''
    exec ${pkgs.python3}/bin/python3 -I ${./kwallet.py} \
      ${gpg}/bin ${config.dotfiles.onePassword.command} ${pkgs.systemd}/bin/busctl "$@"
  '';
  session = [ "graphical-session.target" ];
  settings = "${config.xdg.configHome}/kwallet-gpg/config.json";
  walletService = action: {
    Unit = {
      Description = if action == "login" then "Unlock KWallet via 1Password" else "Refresh the KWallet GPG cache";
      ConditionPathExists = settings;
      PartOf = session;
      Requires = [ "gpg-agent.socket" ];
      Wants = [ "kwallet-onepassword.service" ];
      After = [ "gpg-agent.socket" "kwallet-onepassword.service" "plasma-workspace.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${helper}/bin/kwallet-gpg ${action}";
      TimeoutStartSec = "3min";
      LimitCORE = 0;
      UMask = "0077";
      UnsetEnvironment = [ "OP_SERVICE_ACCOUNT_TOKEN" "OP_CONNECT_HOST" "OP_CONNECT_TOKEN" ];
    };
  };
in
{
  assertions = [{
    assertion = !config.dotfiles.onePassword.serviceAccount.enable;
    message = "KWallet requires interactive 1Password desktop integration.";
  }];
  home.packages = [ helper ];

  # Only start the desktop app automatically after the user opts in locally.
  systemd.user.services.kwallet-onepassword = {
    Unit = {
      Description = "Start 1Password for KWallet cache approval";
      After = [ "plasma-workspace.target" ];
      PartOf = session;
      ConditionPathExists = settings;
    };
    Service.ExecStart = "${osConfig.programs._1password-gui.package}/bin/1password --silent";
    Install.WantedBy = session;
  };
  systemd.user.services.kwallet-gpg = walletService "login";
  systemd.user.services.kwallet-gpg-refresh = walletService "refresh";
  systemd.user.timers.kwallet-gpg = {
    Unit = { Description = "Unlock KWallet after Plasma starts"; PartOf = session; After = [ "plasma-workspace.target" ]; };
    Timer = { OnActiveSec = "5s"; AccuracySec = "1s"; };
    Install.WantedBy = session;
  };
  systemd.user.timers.kwallet-gpg-refresh = {
    Unit = { Description = "Refresh the cache without reopening a manually closed wallet"; PartOf = session; };
    Timer = { OnActiveSec = "24h"; OnUnitActiveSec = "24h"; AccuracySec = "1s"; };
    Install.WantedBy = session;
  };
}
