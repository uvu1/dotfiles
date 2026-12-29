{
  imports = [
    (import ../common/home.nix { isPersonal = true; })
    ../tools/wezterm
    ../tools/hyprland
  ];
  home.sessionVariables.LIBGL_ALWAYS_SOFTWARE = "1";
  home.username = "uvu1";
  home.homeDirectory = "/home/uvu1";
}
