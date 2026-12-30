{
  imports = [
    (import ../common/home.nix { isPersonal = true; })
    ../tools/wezterm
    ../tools/hyprland
  ];
  home.username = "uvu1";
  home.homeDirectory = "/home/uvu1";
}
