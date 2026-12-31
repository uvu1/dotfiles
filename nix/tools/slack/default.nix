{ pkgs, ... }:
let
  launch = "${pkgs.coreutils}/bin/env -u LD_LIBRARY_PATH ${pkgs.slack}/bin/slack";
in
{
  home.packages = [ pkgs.slack ];
  # Zen's LD_LIBRARY_PATH pulls newer libraries into Slack on slack:// activation.
  # Keep the desktop ID and upstream flags, including the URL placeholder.
  xdg.dataFile."applications/slack.desktop".source = pkgs.runCommand "slack.desktop" { } ''
    substitute ${pkgs.slack}/share/applications/slack.desktop "$out" \
      --replace-fail 'Exec=${pkgs.slack}/bin/slack' 'Exec=${launch}'
  '';
  xdg.configFile."autostart/slack.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Slack
    Exec=${launch}
  '';
}
