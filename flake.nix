{
  description = "uvu1 development environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    neovim-nightly-overlay.url = "github:nix-community/neovim-nightly-overlay";

    nixvim = {
      url = "github:nix-community/nixvim/nixos-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      home-manager,
      nix-darwin,
      ...
    }:
    let
      linuxSystem = "x86_64-linux";
      darwinSystem = "aarch64-darwin";
      linuxHome = profile: home-manager.lib.homeManagerConfiguration {
        pkgs = import nixpkgs { system = linuxSystem; };
        extraSpecialArgs = { inherit inputs; workMac = false; };
        modules = [ profile ];
      };
      mac = profile: nix-darwin.lib.darwinSystem {
        system = darwinSystem;
        specialArgs = { inherit inputs; };
        modules = [
          profile
          inputs.nix-homebrew.darwinModules.nix-homebrew
          home-manager.darwinModules.home-manager
        ];
      };
    in
    {
      darwinConfigurations = {
        uvu1-mac = mac ./nix/profiles/darwin-personal.nix;
        work-mac = mac ./nix/profiles/darwin-work.nix;
      };
      homeConfigurations = {
        "uvu1@arch-wsl" = linuxHome ./nix/profiles/wsl.nix;
        "dev@pve-dev" = linuxHome ./nix/profiles/vm.nix;
      };

      checks.${darwinSystem} = {
        darwin-system = self.darwinConfigurations."uvu1-mac".system;
        work-mac = self.darwinConfigurations.work-mac.system;
      };
      checks.${linuxSystem} = {
        home-activation = self.homeConfigurations."uvu1@arch-wsl".activationPackage;
        pve-dev-home-activation = self.homeConfigurations."dev@pve-dev".activationPackage;
      };
    };
}
