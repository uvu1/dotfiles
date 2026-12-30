{ pkgs, ... }:
let
  # GPT PARTUUID of the existing Windows ESP, not a disk number or NTFS volume.
  windowsEsp = "f6a366b7-65af-4a37-a5d6-92b82a59ba7b";
in
{
  imports = [ ../../common/desktop.nix ./nvidia.nix ./uki.nix ];
  networking.hostName = "fy-nix-desktop";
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
  environment.systemPackages = with pkgs; [ sbctl efibootmgr tpm2-tools ];
  services.greetd = {
    enable = true;
    settings.default_session.command = "${pkgs.tuigreet}/bin/tuigreet --cmd start-hyprland";
  };
}
