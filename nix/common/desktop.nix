{ pkgs, ... }:
{
  networking.networkmanager.enable = true;
  time.timeZone = "Asia/Tokyo";
  users.users.uvu1 = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" ];
    shell = pkgs.zsh;
  };
  services.keyd = {
    enable = true;
    keyboards.default = { ids = [ "*" ]; settings.main.capslock = "insert"; };
  };
  programs.zsh.enable = true;
  programs.hyprland.enable = true;
  hardware.graphics.enable = true;
  security.polkit.enable = true;
  services.dbus.enable = true;
  services.upower.enable = true;
  services.pipewire = { enable = true; pulse.enable = true; };
  fonts.packages = [ pkgs.jetbrains-mono pkgs.noto-fonts-cjk-sans ];
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      addons = [ pkgs.fcitx5-mozc ];
      waylandFrontend = true;
      settings = {
        globalOptions."Hotkey/TriggerKeys"."0" = "Insert";
        inputMethod = {
          "Groups/0" = { Name = "Default"; "Default Layout" = "us"; DefaultIM = "mozc"; };
          "Groups/0/Items/0".Name = "keyboard-us";
          "Groups/0/Items/1".Name = "mozc";
          GroupOrder."0" = "Default";
        };
      };
    };
  };
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  system.stateVersion = "26.05";
}
