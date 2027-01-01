{ config, inputs, lib, pkgs, unstable, ... }:
let
  packages = import ./packages.nix { inherit pkgs unstable pi; };
  manifest = lib.importJSON ./package.json;
  system = pkgs.stdenv.hostPlatform.system;
  pi = inputs.pi.packages.${system}.default;
  defaults = {
    defaultProvider = "openai-codex";
    defaultModel = "gpt-6.3-astra";
    defaultThinkingLevel = "low";
    enableInstallTelemetry = false;
    defaultTools = [ "read" "grep" "find" "ls" "edit" "write" "bash" ];
    packages = map (name: "./nix-packages/${name}") (builtins.attrNames manifest.dependencies);
  };
in {
  home.packages = [ pi unstable.mistral-vibe (pkgs.writeShellApplication {
    name = "pi-handoff";
    runtimeInputs = [ pi unstable.fzf pkgs.python3 ];
    text = ''exec python3 ${./handoff.py} "$@"'';
  }) ];
  home.file = {
    ".pi/agent/nix-packages".source = "${packages}/node_modules";
    ".pi/agent/nix-defaults.json".text = builtins.toJSON defaults;
    ".pi/agent/extensions/clear.ts".source = ./extensions/clear.ts;
    ".pi/agent/extensions/handoff.ts".source = ./extensions/handoff.ts;
    ".pi/agent/extensions/pi-starship".source = ./extensions/pi-starship;
    ".pi/agent/extensions/provider-prompt.ts".source = ./extensions/provider-prompt.ts;
    ".pi/agent/extensions/herdr-agent-state.ts".source = ./extensions/herdr-agent-state.ts;
  };

  # Pi writes changelog markers and interactive preferences to settings.json.
  home.activation.piSettings = config.lib.dag.entryAfter [ "linkGeneration" ] ''
    run ${pkgs.python3}/bin/python3 ${./sync-settings.py}
  '';
}
