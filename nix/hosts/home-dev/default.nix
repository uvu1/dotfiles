{ modulesPath, pkgs, ... }:
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  # Existing BIOS/GPT guest. A normal switch never partitions or formats disks.
  disko.devices.disk.main = {
    device = "/dev/sda";
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        boot = { size = "1M"; type = "EF02"; };
        root = {
          size = "100%";
          content = { type = "filesystem"; format = "ext4"; mountpoint = "/"; };
        };
      };
    };
  };
  boot.loader.grub.enable = true;
  networking.hostName = "home-dev";
  networking.dhcpcd.extraConfig = "clientid";
  services.qemuGuest.enable = true;
  time.timeZone = "Asia/Tokyo";

  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
  };
  # Only this account trusts the host-local public key. Keep ~/.ssh/authorized_keys too.
  environment.etc."ssh/authorized_keys.d/uvu1".source = "/etc/nixos/key.pub";
  users.users.uvu1 = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    shell = pkgs.zsh;
  };
  security.sudo.wheelNeedsPassword = false;
  programs.zsh.enable = true;
  programs.nix-ld.enable = true;
  environment.variables.BROWSER = "xdg-open";
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  system.stateVersion = "26.05";
}
