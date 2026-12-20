{ config, inputs, lib, pkgs, unstable, workMac, wsl, ... }:
let
  src = ./.;
  vibe = inputs.nixpkgs-vibe.legacyPackages.${pkgs.stdenv.hostPlatform.system}.mistral-vibe;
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
  home.file = lib.optionalAttrs wsl {
    # Pi's Mistral Vibe tether uses both ACP and the app server.
    ".local/bin/vibe".source = "${vibe}/bin/vibe";
    ".local/bin/vibe-acp".source = "${vibe}/bin/vibe-acp";
    ".local/bin/vibe-app-server".source = "${vibe}/bin/vibe-app-server";
  } // {
    # WezTerm sends ESC CR for Shift+Enter, which Pi reads as Alt+Enter in legacy mode.
    ".pi/agent/keybindings.json" = lib.mkIf wsl {
      source = json "pi-keybindings.json" {
        "tui.input.newLine" = [ "shift+enter" "ctrl+j" "alt+enter" ];
      };
    };
    ".config/ccstatusline/status.py".source = ./status.py;
    ".config/ccstatusline/settings.json".source = json "ccstatusline.json" (import ./ccstatusline.nix);
    ".claude/hooks/herdr-agent-state.sh".source = src + "/claude/hooks/herdr-agent-state.sh";
    ".codex/herdr-agent-state.sh".source = src + "/codex/herdr-agent-state.sh";
  } // lib.optionalAttrs (!workMac) ({
    ".claude/CLAUDE.md".source = src + "/common/AGENTS.md";
    ".codex/AGENTS.md".source = src + "/common/AGENTS.md";
    ".claude/settings.json".source = json "claude-settings.json" defaults.claude;
    ".codex/hooks.json".source = json "codex-hooks.json" defaults.hooks;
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
