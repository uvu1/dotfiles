# nix eval --impure --file tests/check-profiles.nix
# Inspect the evaluated Home Manager configs, without building or activating them.
let
  flake = builtins.getFlake (toString ../.);
  lib = flake.inputs.nixpkgs.lib;
  host = flake.nixosConfigurations.home-dev.config;
  desktop = flake.nixosConfigurations.fy-nix-desktop.config.home-manager.users.uvu1;
  profiles = {
    fy-nix-desktop = desktop;
    uvu1-mac = flake.darwinConfigurations.uvu1-mac.config.home-manager.users.uvu1;
    work-mac = flake.darwinConfigurations.work-mac.config.home-manager.users.user;
    home-dev = host.home-manager.users.uvu1;
    nixos-wsl = flake.nixosConfigurations.nixos-wsl.config.home-manager.users.uvu1;
  };
  personal = [ "fy-nix-desktop" "uvu1-mac" "home-dev" "nixos-wsl" ];
  desktops = [ "fy-nix-desktop" "uvu1-mac" "nixos-wsl" ];
  macs = [ "uvu1-mac" "work-mac" ];
  check = feature: expected: enabled:
    let
      actual = builtins.attrNames (lib.filterAttrs (_: enabled) profiles);
    in lib.assertMsg (actual == builtins.sort builtins.lessThan expected)
      "${feature}: expected ${builtins.toJSON expected}, got ${builtins.toJSON actual}";
in
assert lib.assertMsg (builtins.attrNames profiles == builtins.attrNames
  (flake.nixosConfigurations // flake.darwinConfigurations))
  "Update the profile matrix for every flake configuration";
assert lib.all (name: builtins.hasAttr name desktop.systemd.user.services)
  [ "spotify-start-volume" "wallpaper-engine" "obs-save-replay" ];
assert desktop.systemd.user.timers ? wallpaper-engine;
assert check "Slack autostart" [ "fy-nix-desktop" ] (c: c.xdg.configFile ? "autostart/slack.desktop");
assert lib.all (name: builtins.hasAttr "kwin/scripts/${name}/contents/code/main.js" desktop.xdg.dataFile)
  [ "login-layout" "obs-replay" "workshop-background" ];
assert lib.all (name: builtins.hasAttr name desktop.xdg.configFile)
  [ "autostart/login-layout.desktop" "autostart/obs-replay.desktop" "obs-studio/save-replay.lua" ];
assert host.networking.hostName == "fy-dev";
assert host.fileSystems."/".device == "/dev/disk/by-partlabel/disk-main-root";
assert host.boot.loader.grub.devices == [ "/dev/sda" ];
assert host.services.openssh.enable && !host.services.openssh.settings.PasswordAuthentication;
assert host.environment.etc."ssh/authorized_keys.d/uvu1".source == "/etc/nixos/key.pub";
assert check "GNU Make" (builtins.attrNames profiles) (c: lib.any (p: lib.getName p == "gnumake") c.home.packages);
assert lib.all (host: let activation = host.config.homebrew.onActivation;
  in !activation.autoUpdate && !activation.upgrade && activation.cleanup == "none")
  (builtins.attrValues flake.darwinConfigurations);
assert lib.all (name: check name personal (c: lib.any (p: lib.getName p == name) c.home.packages))
  [ "pi" "claude-code" "agent-browser" ];
assert check "Vibe account catalog" personal (c: lib.any
  (p: lib.getName p == "mistral-vibe" && lib.versionAtLeast p.version "3.2.2") c.home.packages);
assert check "Claude Code" personal (c: c.home.file ? ".claude/settings.json");
assert check "Shared skills" personal (c: c.home.file ? ".agents/skills/herdr");
assert check "Pi" personal (c: c.home.activation ? piSettings);
assert check "WakaTime" personal (c: c.home.file ? ".wakatime.cfg");
assert check "Git identity" personal (c: c.programs.git.settings ? user.email);
assert check "Git signing" personal (c: c.programs.git.settings.commit.gpgSign or false);
assert check "1Password signer" desktops (c: c.programs.git.settings ? gpg.ssh.program);
assert check "Takumi Guard" personal (c: c.home.activation ? takumiGuard);
assert check "1Password service account" [ "home-dev" ] (c: c.dotfiles.onePassword.serviceAccount.enable or false);
assert check "Herdr port forwarding" desktops (c: c.dotfiles.herdr.devPorts.enable);
assert check "Herdr agent selection" [ "home-dev" ] (c: c.dotfiles.herdr.followInput.enable);
assert check "Pi WezTerm keys" [ "home-dev" "nixos-wsl" ] (c: c.home.file ? ".pi/agent/keybindings.json");
assert check "Lima CLI" macs (c: lib.any (p: lib.getName p == "lima") c.home.packages);
true
