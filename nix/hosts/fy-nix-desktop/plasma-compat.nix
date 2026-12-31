{ inputs, linuxSystem, ... }:
{
  # Plasma 6.8 no longer ships kwin-x11, required by the stable module.
  disabledModules = [
    "services/desktop-managers/plasma6.nix"
  ];
  imports = [
    "${inputs.nixpkgs-unstable}/nixos/modules/services/desktop-managers/plasma6.nix"
  ];
  # Keep the boot stack on stable; KWin and its plugins need matching Qt/KDE.
  nixpkgs.overlays = [
    # Steam's i686 dependencies must not link against x86_64 Qt.
    (_: prev: prev.lib.optionalAttrs (prev.stdenv.hostPlatform.system == linuxSystem) {
      inherit (inputs.nixpkgs-unstable.legacyPackages.${linuxSystem})
        # pinentry-qt links KDE GuiAddons and must match its Qt ABI.
        haruna kdePackages klassy noctalia noctalia-greeter pinentry-qt whitesur-icon-theme;
      # Keep Fcitx and its GTK input module on the system GLib ABI.
      inherit (inputs.nixpkgs.legacyPackages.${linuxSystem}) libsForQt5 qt6 qt6Packages fcitx5-mozc;
    })
  ];
}
