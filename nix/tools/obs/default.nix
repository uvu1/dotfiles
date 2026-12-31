{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # OBS and its NVENC probe dlopen the host NVIDIA driver.
    (symlinkJoin {
      name = "obs-studio-nvenc";
      paths = [ obs-studio ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = ''
        wrapProgram "$out/bin/obs" \
          --prefix LD_LIBRARY_PATH : /run/opengl-driver/lib \
          --add-flags --startreplaybuffer
      '';
    })
  ];
  # Minimize only on login, not when launched manually.
  xdg.configFile."autostart/obs-replay.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=OBS Replay Buffer
    Exec=${pkgs.coreutils}/bin/env LD_LIBRARY_PATH=/run/opengl-driver/lib ${pkgs.obs-studio}/bin/obs --minimize-to-tray --startreplaybuffer
  '';
  # Wayland does not forward unfocused keystrokes to OBS.
  xdg.dataFile."kwin/scripts/obs-replay/metadata.json".text = builtins.toJSON {
    KPlugin = { Id = "obs-replay"; Name = "Save OBS replay"; Version = "1.0"; };
    X-Plasma-API = "javascript";
    KPackageStructure = "KWin/Script";
  };
  programs.plasma.configFile."kwinrc".Plugins."obs-replayEnabled" = true;
  xdg.dataFile."kwin/scripts/obs-replay/contents/code/main.js".source = ./replay.js;
  systemd.user.services.obs-save-replay = {
    Unit.Description = "Request an OBS replay save";
    Service = { Type = "oneshot"; ExecStart = "${pkgs.coreutils}/bin/touch %t/obs-save-replay"; };
  };
  xdg.configFile."obs-studio/save-replay.lua".source = ./save-replay.lua;
}
