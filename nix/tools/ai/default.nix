{ lib, pkgs, unstable, ... }:
let
  json = name: value: pkgs.writeText name (builtins.toJSON value);
  skills = destination: directory: lib.mapAttrs' (name: _:
    lib.nameValuePair "${destination}/${name}" { source = directory + "/${name}"; }
  ) (builtins.readDir directory);
in
{
  home.packages = [
    unstable.claude-code
    (pkgs.callPackage ./agent-browser.nix { })
    (import ./ccstatusline-package.nix { inherit pkgs unstable; })
  ];

  home.file = {
    ".config/ccstatusline/status.py".source = ./status.py;
    ".config/ccstatusline/settings.json".source = json "ccstatusline.json" (import ./ccstatusline.nix);
    ".claude/hooks/herdr-agent-state.sh".source = ./claude/hooks/herdr-agent-state.sh;
    ".claude/CLAUDE.md".source = ./common/AGENTS.md;
    ".claude/settings.json".source = json "claude-settings.json" (import ./claude.nix);
  }
  // skills ".agents/skills" ./skills/common
  // skills ".claude/skills" ./skills/common
  // skills ".claude/skills" ./skills/claude;
}
