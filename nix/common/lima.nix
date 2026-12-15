{ hostname, username, workMac }:
{ inputs, lib, pkgs, ... }:
{
  imports = [
    "${inputs.nixos-lima}/lima.nix"
    inputs.home-manager.nixosModules.home-manager
  ];

  nixpkgs.hostPlatform = "aarch64-linux";
  networking.hostName = hostname;

  programs.zsh.enable = true;
  users.users.${username} = {
    isNormalUser = true;
    uid = 1000;
    home = "/home/${username}";
    extraGroups = [ "wheel" ];
    shell = pkgs.zsh;
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    extraSpecialArgs = { inherit inputs workMac; wsl = false; };
    users.${username} = {
      imports = [ ./home.nix ] ++ lib.optional (!workMac) ../tools/wakatime;
      dotfiles.containers.compose.enable = false;
    };
  };
}
