{ config, lib, ... }:
{
  nixpkgs.config.allowUnfreePredicate = p: lib.hasPrefix "nvidia-" (lib.getName p);
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.graphics.enable = true;
  hardware.nvidia = {
    open = true;
    modesetting.enable = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };
}
