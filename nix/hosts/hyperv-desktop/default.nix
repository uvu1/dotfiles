{
  imports = [ ../../common/desktop.nix ];
  virtualisation.hypervGuest.enable = true;
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  fileSystems = {
    "/" = {
      device = "/dev/disk/by-label/HVROOT";
      fsType = "btrfs";
      options = [ "compress=zstd" ];
    };
    "/boot" = {
      device = "/dev/disk/by-label/HVEFI";
      fsType = "vfat";
      options = [ "umask=0077" ];
    };
  };
  networking.hostName = "hyperv-desktop";
  # Basic VMConnect has no physical GPU passthrough.
  environment.sessionVariables = {
    LIBGL_ALWAYS_SOFTWARE = "1";
    AQ_NO_ATOMIC = "1";
  };
}
