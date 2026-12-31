{ config, displays, pkgs, ... }:
{
  programs.plasma.configFile."ksmserverrc".General.loginMode = "emptySession";
  programs.plasma.configFile."kwinrc".Plugins."login-layoutEnabled" = true;
  xdg.dataFile."kwin/scripts/login-layout/metadata.json".text = builtins.toJSON {
    KPlugin = { Id = "login-layout"; Name = "Login layout"; Version = "1.0"; };
    X-Plasma-API = "javascript";
    KPackageStructure = "KWin/Script";
  };
  xdg.dataFile."kwin/scripts/login-layout/contents/code/main.js".text = ''
    const displays = ${builtins.toJSON displays};
    ${builtins.readFile ./login-layout.js}
  '';
  xdg.configFile."autostart/login-layout.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Desktop login apps
    Exec=${pkgs.writeShellScript "login-layout" ''
      ${config.home.sessionVariables.BROWSER} --name zen-twilight &
      ${pkgs.wezterm}/bin/wezterm start --cwd "$HOME" &
      ${pkgs.discord-canary}/bin/DiscordCanary &
      wait
    ''}
  '';
}
