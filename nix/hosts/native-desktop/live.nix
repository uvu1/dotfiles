{ modulesPath, pkgs, lib, ... }:
{
  imports = [ (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix") ./nvidia.nix ];
  # Diagnostic media only. Never provision disks, enroll keys or unlock volumes on boot.
  isoImage.squashfsCompression = "zstd -Xcompression-level 3";
  boot.supportedFilesystems.zfs = lib.mkForce false;
  boot.kernelModules = [ "nvidia" "nvidia_modeset" "nvidia_drm" ];
  services.openssh.enable = lib.mkForce false;
  environment.systemPackages = with pkgs; [ efibootmgr efitools sbctl tpm2-tools sbsigntool ];
}
