{ config, inputs, linuxSystem, pkgs, ... }:
let
  displays = import ./displays.nix;
  sky = import ../../tools/plasma/sky-palette.nix;
  greeterConfig = (pkgs.formats.toml { }).generate "greeter.toml" {
    session.default = "plasma";
    user.default = "uvu1";
    keyboard.layout = "us";
    output.name = displays.secondary;
    clock = { time_format = "%H:%M"; date_format = "%A, %B %d"; };
    appearance = {
      scheme = "Synced";
      theme_mode = "dark";
      # Greeter 1.7 uses the old names for these two palette roles.
      palette = removeAttrs sky [ "surface_container" "outline_variant" ] // {
        surface_variant = sky.surface_container;
        outline = sky.outline_variant;
        shadow = sky.surface;
      };
    };
  };
  # GPT PARTUUID of the existing Windows ESP, not a disk number or NTFS volume.
  windowsEsp = "f6a366b7-65af-4a37-a5d6-92b82a59ba7b";
in
{
  imports = [ ../../common/desktop.nix ./nvidia.nix ./uki.nix ./plasma-compat.nix ];
  home-manager.extraSpecialArgs = { inherit displays; };
  networking.hostName = "fy-nix-desktop";
  nixpkgs.config.allowUnfreePackages = [ "1password" "discord-canary" "obsidian" "slack" "spark-mail" "spotify" "zoom" "steam" "steam-unwrapped" ];
  i18n.extraLocales = [ "ja_JP.UTF-8/UTF-8" ];
  security.rtkit.enable = true;
  programs.nix-ld.enable = true;
  programs.steam.enable = true;
  # The NixOS module installs the BrowserSupport wrapper used by native messaging.
  programs._1password-gui.enable = true;
  # The desktop app checks the effective group of the NixOS setgid op wrapper.
  programs._1password.enable = true;
  # Keep the personal CLI pin when moving op from Home Manager to NixOS.
  programs._1password.package = (import inputs.nixpkgs-unstable {
    system = linuxSystem;
    config.allowUnfreePackages = [ "1password-cli" ];
  })._1password-cli;
  environment.etc."1password/custom_allowed_browsers" = {
    text = ''
      zen
      firefox-devedition
    '';
    mode = "0644";
  };
  # Create the OpenPGP key and GPG-backed wallet interactively, never in Nix.
  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = false;
    pinentryPackage = pkgs.pinentry-qt;
    settings = {
      # Presets ignore the idle TTL; ordinary entries still expire after 10 min idle.
      allow-preset-passphrase = "";
      default-cache-ttl = 600;
      max-cache-ttl = 86400;
    };
  };
  # Give the active desktop access to this Deck and NVIDIA display buses only.
  # hardware.i2c.enable would also expose motherboard SMBus adapters.
  boot.kernelModules = [ "i2c-dev" ];
  services.udev.packages = [
    (pkgs.writeTextFile {
      name = "desktop-controls-udev";
      destination = "/etc/udev/rules.d/70-desktop-controls.rules";
      text = ''
        SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="0fd9", ATTR{idProduct}=="0080", TAG+="uaccess"
        SUBSYSTEM=="i2c-dev", KERNEL=="i2c-[0-9]*", ATTRS{name}=="NVIDIA i2c adapter *", TAG+="uaccess"
      '';
    })
  ];
  hardware.cpu.amd.updateMicrocode = true;
  hardware.enableRedistributableFirmware = true;
  systemd.tpm2.pcrphases.enable = true;
  boot.initrd = {
    systemd.enable = true;
    # Match the enter-initrd policy signed by uki.py before unlocking cryptroot.
    systemd.tpm2.pcrphases.enable = true;
    luks.devices.cryptroot.crypttabExtraOpts = [ "tpm2-device=auto" ];
    availableKernelModules = [ "nvme" "xhci_pci" "usbhid" "hid_generic" "usb_storage" "sd_mod" ];
    # A recovery passphrase must work before enrolling any TPM token.
    luks.devices.cryptroot.device = "/dev/disk/by-partlabel/NIXOS-LUKS";
  };
  fileSystems = {
    "/" = {
      device = "/dev/mapper/cryptroot";
      fsType = "btrfs";
      options = [ "compress=zstd" ];
    };
    "/boot" = {
      device = "/dev/disk/by-partlabel/NIXOS-ESP";
      fsType = "vfat";
      options = [ "umask=0077" ];
    };
  };
  boot.loader = {
    timeout = 5;
    efi.canTouchEfiVariables = false;
    limine = {
      enable = true;
      efiSupport = true;
      efiInstallAsRemovable = true;
      maxGenerations = 8;
      secureBoot = {
        enable = true;
        autoGenerateKeys = false;
        autoEnrollKeys.enable = false;
      };
      extraEntries = ''
        /Windows 11
          protocol: efi
          path: guid(${windowsEsp}):/EFI/Microsoft/Boot/bootmgfw.efi
      '';
    };
  };
  environment.systemPackages = with pkgs; [ sbctl efibootmgr tpm2-tools klassy whitesur-icon-theme ];
  fonts.packages = [ pkgs.inter ];
  fonts.fontconfig.defaultFonts.sansSerif = [ "Inter" "Noto Sans CJK JP" ];
  services.desktopManager.plasma6.enable = true;
  services.displayManager.defaultSession = "plasma";
  # Use stable greetd/PAM; the unstable greeter module needs newer Polkit options.
  services.accounts-daemon.enable = true;
  services.greetd = {
    enable = true;
    settings.default_session.command = pkgs.writeShellScript "start-noctalia-greeter" ''
      export XDG_DATA_DIRS="${config.services.displayManager.sessionData.desktops}/share:''${XDG_DATA_DIRS:-/run/current-system/sw/share}"
      exec ${pkgs.noctalia-greeter}/bin/noctalia-greeter-session
    '';
  };
  systemd.tmpfiles.rules = [
    "d /var/lib/noctalia-greeter 0750 greeter greeter -"
    "L+ /var/lib/noctalia-greeter/greeter.toml - - - - ${greeterConfig}"
  ];
}
