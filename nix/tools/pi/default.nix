{ config, inputs, lib, pkgs, ... }:
let
  packages = import ./packages.nix { inherit pkgs; };
  manifest = lib.importJSON ./package.json;
  system = pkgs.stdenv.hostPlatform.system;
  pi = inputs.pi.packages.${system}.default;
  vibe = inputs.nixpkgs-vibe.legacyPackages.${system}.mistral-vibe;
  defaults = {
    defaultProvider = "openai-codex";
    defaultModel = "gpt-6.3-astra";
    defaultThinkingLevel = "low";
    enableInstallTelemetry = false;
    packages = map (name: "./nix-packages/${name}") (builtins.attrNames manifest.dependencies);
  };
in {
  home.packages = [ pi vibe ];
  home.file = {
    ".pi/agent/nix-packages".source = "${packages}/node_modules";
    ".pi/agent/nix-defaults.json".text = builtins.toJSON defaults;
    ".pi/agent/extensions/clear.ts".source = ./extensions/clear.ts;
    ".pi/agent/extensions/pi-starship".source = ./extensions/pi-starship;
    ".pi/agent/extensions/provider-prompt.ts".source = ./extensions/provider-prompt.ts;
    ".pi/agent/extensions/herdr-agent-state.ts".source = ./extensions/herdr-agent-state.ts;
  };

  # Pi writes changelog markers and interactive preferences to settings.json.
  home.activation.piSettings = config.lib.dag.entryAfter [ "linkGeneration" ] ''
    run ${pkgs.python3}/bin/python3 ${./sync-settings.py}
  '';
}
