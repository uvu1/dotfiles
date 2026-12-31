{ inputs, lib, osConfig, pkgs, ... }:
let
  zen = inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.twilight;
in
{
  imports = [
    (import ../common/home.nix { isPersonal = true; })
    ../tools/git/signing.nix
    ../tools/takumi-guard
    ../tools/ssh
    ../tools/discord
    ../tools/wezterm
    ../tools/plasma
    ../tools/spark
    ../tools/streamdeck
    ../tools/onepassword/kwallet.nix
  ];
  dotfiles.herdr.devPorts.enable = true;
  programs.git.settings.gpg.ssh.program = "${osConfig.programs._1password-gui.package}/bin/op-ssh-sign";
  dotfiles.onePassword.systemCommand = "${osConfig.security.wrapperDir}/op";
  home.sessionVariables.BROWSER = lib.getExe zen;

  # Zen's LD_LIBRARY_PATH pulls newer libraries into Slack on slack:// activation.
  # Keep the desktop ID and upstream flags, including the URL placeholder.
  xdg.dataFile."applications/slack.desktop".source = pkgs.runCommand "slack.desktop" { } ''
    substitute ${pkgs.slack}/share/applications/slack.desktop "$out" \
      --replace-fail 'Exec=${pkgs.slack}/bin/slack' 'Exec=${pkgs.coreutils}/bin/env -u LD_LIBRARY_PATH ${pkgs.slack}/bin/slack'
  '';
  # Set volume once per Spotify process, not on each track or playback change.
  systemd.user.services.spotify-start-volume = {
    Unit = {
      Description = "Set Spotify volume to 25% on startup";
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Restart = "on-failure";
      ExecStart = toString (pkgs.writeShellScript "spotify-start-volume" ''
        set -o pipefail
        export LC_ALL=C
        name=org.mpris.MediaPlayer2.spotify
        path=/org/mpris/MediaPlayer2
        ${pkgs.coreutils}/bin/stdbuf -oL ${lib.getExe' pkgs.glib "gdbus"} monitor \
          --session --dest "$name" --object-path "$path" |
        while IFS= read -r line; do
          [[ $line == "The name $name is owned by :"* ]] || continue
          owner=''${line##* }
          for attempt in {1..10}; do
            ${pkgs.systemd}/bin/busctl --user --timeout=1s set-property \
              "$owner" "$path" org.mpris.MediaPlayer2.Player Volume d 0.25 && break
            ${pkgs.coreutils}/bin/sleep 0.3
          done
        done
      '');
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
  systemd.user.services.wallpaper-engine = {
    Unit = {
      Description = "Workshop wallpaper on DP-2";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" "xdg-desktop-autostart.target" ];
      ConditionPathExists = "%h/.config/wallpaper-engine.env";
    };
    Service = {
      EnvironmentFile = "%h/.config/wallpaper-engine.env";
      ExecStart = "${lib.getExe pkgs.linux-wallpaperengine} --fps 30 --silent --screen-root DP-2 --bg \${WORKSHOP_ID}";
    };
  };
  # Plasma and the engine share KWin's desktop layer. Map the engine last.
  systemd.user.timers.wallpaper-engine = {
    Unit = {
      Description = "Wait for Plasma desktop surfaces before starting the wallpaper";
      PartOf = [ "graphical-session.target" ];
    };
    Timer = { OnActiveSec = "8s"; AccuracySec = "1s"; };
    Install.WantedBy = [ "graphical-session.target" ];
  };
  home.packages = with pkgs; [
    linux-wallpaperengine
    zen
    firefox-devedition
    wezterm
    discord-canary
    kdePackages.kleopatra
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
    obsidian
    slack
    spotify
    zoom-us
    tailscale
    (stdenvNoCC.mkDerivation rec {
      pname = "tailmux";
      version = "2.2.0";
      src = fetchurl {
        url = "https://github.com/growlyx/tailmux/releases/download/v${version}/tailmux_${version}_linux_amd64.tar.gz";
        sha256 = "1f0760aa53c80941861c1f3fa232cca777fad7f688b06dc50e4d482e25d8f8d3";
      };
      sourceRoot = ".";
      installPhase = ''install -Dm755 tailmux "$out/bin/tailmux"'';
    })
  ];
  programs.plasma.configFile."ksmserverrc".General.loginMode = "emptySession";
  programs.plasma.configFile."kwinrc".Plugins."login-layoutEnabled" = true;
  xdg.dataFile."kwin/scripts/login-layout/metadata.json".text = builtins.toJSON {
    KPlugin = { Id = "login-layout"; Name = "Login layout"; Version = "1.0"; };
    X-Plasma-API = "javascript";
    KPackageStructure = "KWin/Script";
  };
  xdg.dataFile."kwin/scripts/login-layout/contents/code/main.js".text = ''
    // Match the first main window only, including apps already mapped at startup.
    const pending = new Map([
      ["zen-twilight", ["DP-1", 0]],
      ["discord-canary", ["DP-1", 1, 0]],
      ["slack", ["DP-1", 1, 1]],
      ["org.wezfurlong.wezterm", ["DP-2", 0]],
    ]);
    const timers = new Set();
    function place(w) {
      if (!w.normalWindow || w.transient || !pending.has(w.resourceClass)) return;
      const [port, index, half] = pending.get(w.resourceClass);
      const output = workspace.screens.find(s => s.name === port);
      const desktop = workspace.desktops[index];
      if (!output || !desktop) return;
      pending.delete(w.resourceClass);
      workspace.sendClientToScreen(w, output);
      w.desktops = [desktop];
      if (half !== undefined) {
        w.setMaximize(false, false);
        // Wait for the Wayland output change and unmaximize to settle.
        const timer = new QTimer();
        timers.add(timer);
        timer.singleShot = true;
        timer.timeout.connect(() => {
          timers.delete(timer);
          if (!workspace.windowList().includes(w) || w.output !== output) return;
          const area = workspace.clientArea(KWin.MaximizeArea, w);
          const width = area.width / 2;
          w.frameGeometry = { x: area.x + half * width, y: area.y, width, height: area.height };
        });
        timer.start(1000);
      }
    }
    workspace.windowAdded.connect(place);
    workspace.windowList().forEach(place);
    const expiry = new QTimer();
    expiry.singleShot = true;
    expiry.timeout.connect(() => workspace.windowAdded.disconnect(place));
    expiry.start(90000);
  '';
  xdg.configFile."autostart/login-layout.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Desktop login apps
    Exec=${pkgs.writeShellScript "login-layout" ''
      ${lib.getExe zen} --name zen-twilight &
      ${pkgs.wezterm}/bin/wezterm start --cwd "$HOME" &
      ${pkgs.discord-canary}/bin/DiscordCanary &
      ${pkgs.coreutils}/bin/env -u LD_LIBRARY_PATH ${pkgs.slack}/bin/slack &
      wait
    ''}
  '';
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
  xdg.dataFile."kwin/scripts/obs-replay/contents/code/main.js".text = ''
    registerShortcut("Save OBS Replay", "Save OBS Replay", "Alt+Shift+R", () => {
      callDBus("org.freedesktop.systemd1", "/org/freedesktop/systemd1",
        "org.freedesktop.systemd1.Manager", "StartUnit", "obs-save-replay.service", "replace");
    });
  '';
  systemd.user.services.obs-save-replay = {
    Unit.Description = "Request an OBS replay save";
    Service = { Type = "oneshot"; ExecStart = "${pkgs.coreutils}/bin/touch %t/obs-save-replay"; };
  };
  xdg.configFile."obs-studio/save-replay.lua".text = ''
    local obs = obslua
    local request = os.getenv("XDG_RUNTIME_DIR") .. "/obs-save-replay"
    local function check_request()
      if os.remove(request) and obs.obs_frontend_replay_buffer_active() then
        obs.obs_frontend_replay_buffer_save()
      end
    end
    function script_load(settings)
      os.remove(request)
      obs.timer_add(check_request, 200)
    end
    function script_unload()
      obs.timer_remove(check_request)
    end
  '';
  home.username = "uvu1";
  home.homeDirectory = "/home/uvu1";
}
