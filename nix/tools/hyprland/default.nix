{ inputs, pkgs, config, lib, ... }:
let
  zen = inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.twilight;
  defaults = pkgs.writeText "noctalia-initial.json" (builtins.toJSON {
    bar.position = "top";
    dock = {
      enabled = true;
      position = "bottom";
      dockType = "floating";
      showLauncherIcon = true;
    };
  });
in
{
  home.packages = [ pkgs.wezterm pkgs.noctalia-shell zen ];
  home.sessionVariables.BROWSER = lib.getExe zen;
  xdg.configFile."hypr/hyprland.lua".source = ./hyprland.lua;
  # Noctalia writes its own settings; only seed an empty profile.
  home.activation.seedNoctalia = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    settings=${lib.escapeShellArg config.xdg.configHome}/noctalia/settings.json
    if [ ! -e "$settings" ]; then
      run install -Dm600 ${defaults} "$settings"
    fi
  '';
}
