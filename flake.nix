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

    herdr.url = "github:herdrdev/herdr/v0.9.5";

    pi = {
      url = "github:earendil-works/pi/stable";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.nixpkgs-darwin-x64.follows = "nixpkgs";
    };

    nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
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
      nixosConfigurations.nixos-wsl = nixpkgs.lib.nixosSystem {
        system = linuxSystem;
        modules = [
          inputs.nixos-wsl.nixosModules.default
          home-manager.nixosModules.home-manager
          ./nix/hosts/nixos-wsl
          {
            home-manager.extraSpecialArgs = { inherit inputs; };
            home-manager.useGlobalPkgs = true;
            home-manager.users.uvu1 = ./nix/profiles/wsl.nix;
          }
        ];
      };
      nixosConfigurations.home-dev = nixpkgs.lib.nixosSystem {
        system = linuxSystem;
        modules = [
          inputs.disko.nixosModules.disko
          home-manager.nixosModules.home-manager
          ./nix/hosts/home-dev
          {
            home-manager.extraSpecialArgs = { inherit inputs; };
            home-manager.useGlobalPkgs = true;
            home-manager.users.uvu1 = ./nix/profiles/vm.nix;
          }
        ];
      };

      nixosConfigurations.hyperv-desktop = nixpkgs.lib.nixosSystem {
        system = linuxSystem;
        modules = [
          home-manager.nixosModules.home-manager
          ./nix/hosts/hyperv-desktop
          {
            home-manager.extraSpecialArgs = { inherit inputs; };
            home-manager.useGlobalPkgs = true;
            home-manager.users.uvu1 = ./nix/profiles/hyperv-desktop.nix;
          }
        ];
      };

      nixosConfigurations.native-desktop = nixpkgs.lib.nixosSystem {
        system = linuxSystem;
        modules = [
          home-manager.nixosModules.home-manager
          ./nix/hosts/native-desktop
          {
            home-manager.extraSpecialArgs = { inherit inputs; };
            home-manager.useGlobalPkgs = true;
            home-manager.users.uvu1 = ./nix/profiles/native-desktop.nix;
          }
        ];
      };
      packages.${linuxSystem}.native-live = (nixpkgs.lib.nixosSystem {
        system = linuxSystem;
        modules = [ ./nix/hosts/native-desktop/live.nix ];
      }).config.system.build.isoImage;

      checks.${darwinSystem} = {
        darwin-system = self.darwinConfigurations."uvu1-mac".system;
        work-mac = self.darwinConfigurations.work-mac.system;
      };
      checks.${linuxSystem} = {
        nixos-wsl = self.nixosConfigurations.nixos-wsl.config.system.build.toplevel;
        native-desktop = self.nixosConfigurations.native-desktop.config.system.build.toplevel;
        hyperv-desktop = self.nixosConfigurations.hyperv-desktop.config.system.build.toplevel;
        home-dev = self.nixosConfigurations.home-dev.config.system.build.toplevel;
      };
    };
}
