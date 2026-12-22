{
  description = "uvu1 development environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # Remove once the main unstable pin includes Vibe's account catalog API.
    nixpkgs-vibe.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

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

    herdr.url = "github:herdrdev/herdr/v0.9.5";

    nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    nixos-lima = {
      url = "github:nixos-lima/nixos-lima/e0e086f24b6b8b3d062ca3a1dce1655eb681c237";
      flake = false;
    };

    dotflow-src = {
      url = "github:uvu1/dotflow/v0.3.0";
      flake = false;
    };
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
      lima = profile: nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = [ profile ];
      };
    in
    {
      darwinConfigurations = {
        uvu1-mac = mac ./nix/profiles/darwin-personal.nix;
        work-mac = mac ./nix/profiles/darwin-work.nix;
      };
      nixosConfigurations = {
        lima-personal = lima ./nix/profiles/lima-personal.nix;
        lima-work = lima ./nix/profiles/lima-work.nix;
      };
      homeConfigurations = {
        "uvu1@arch-wsl" = linuxHome ./nix/profiles/wsl.nix;
        "uvu1@home-dev" = linuxHome ./nix/profiles/vm.nix;
      };

      checks.${darwinSystem} = {
        darwin-system = self.darwinConfigurations."uvu1-mac".system;
        work-mac = self.darwinConfigurations.work-mac.system;
      };
      checks.${linuxSystem} = {
        home-activation = self.homeConfigurations."uvu1@arch-wsl".activationPackage;
        home-dev-home-activation = self.homeConfigurations."uvu1@home-dev".activationPackage;
      };
    };
}
