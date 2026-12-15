{ config, lib, pkgs, unstable, workMac, wsl, ... }:
let
  src = ./.;
  json = name: value: pkgs.writeText name (builtins.toJSON value);
  defaults = import ./defaults.nix;
  syncDefaults = if workMac then {
    inherit (defaults) hooks;
    claude = { inherit (defaults.claude) hooks statusLine; };
    codex = {
      features.hooks = true;
      tui = { inherit (defaults.codex.tui) status_line status_line_use_colors; };
    };
  } else defaults;
  skills = destination: client: lib.mapAttrs' (name: _:
    lib.nameValuePair "${destination}/${name}" { source = src + "/skills/${client}/${name}"; }
  ) (builtins.readDir (src + "/skills/${client}"));
in
{
  home.file = {
    ".config/ccstatusline/status.py".source = ./status.py;
    ".config/ccstatusline/settings.json".source = json "ccstatusline.json" (import ./ccstatusline.nix);
    ".claude/hooks/herdr-agent-state.sh".source = src + "/claude/hooks/herdr-agent-state.sh";
    ".codex/herdr-agent-state.sh".source = src + "/codex/herdr-agent-state.sh";
  } // lib.optionalAttrs (!workMac) ({
    ".claude/CLAUDE.md".source = src + "/common/AGENTS.md";
    ".codex/AGENTS.md".source = src + "/common/AGENTS.md";
    ".claude/settings.json".source = json "claude-settings.json" defaults.claude;
    ".codex/hooks.json".source = json "codex-hooks.json" defaults.hooks;
    ".config/opencode/opencode.json".source = json "opencode.json" (import ./opencode.nix);
  } // skills ".agents/skills" "codex" // skills ".claude/skills" "claude");

  home.activation.aiDefaults = config.lib.dag.entryAfter [ "linkGeneration" ] ''
    run ${unstable.python314}/bin/python3 ${./sync-ai-config.py} \
      --defaults ${json "ai-defaults.json" syncDefaults} ${lib.optionalString workMac "--work"}
  '';
  home.activation.takumiGuard = lib.mkIf (!workMac && (wsl || pkgs.stdenv.isDarwin))
    (config.lib.dag.entryAfter [ "linkGeneration" ] ''
      (export PATH="${lib.makeBinPath [ unstable.nodejs_24 unstable.ruby_4_0 unstable.go pkgs.coreutils pkgs.gnugrep ]}:$HOME/.local/bin:$newGenPath/home-path/bin:$PATH"
       run ${pkgs.bash}/bin/bash ${../takumi-guard/sync-takumi-guard.sh})
    '');
}
