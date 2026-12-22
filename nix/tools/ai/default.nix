{ config, lib, pkgs, unstable, wsl, devOp, ... }:
let
  src = ./.;
  json = name: value: pkgs.writeText name (builtins.toJSON value);
  defaults = import ./defaults.nix;
  skills = destination: client: lib.mapAttrs' (name: _:
    lib.nameValuePair "${destination}/${name}" { source = src + "/skills/${client}/${name}"; }
  ) (builtins.readDir (src + "/skills/${client}"));
in
{
  _module.args.devOp = lib.mkDefault null;
  home.file = {
    ".config/ccstatusline/status.py".source = ./status.py;
    ".config/ccstatusline/settings.json".source = json "ccstatusline.json" (import ./ccstatusline.nix);
    ".claude/hooks/herdr-agent-state.sh".source = src + "/claude/hooks/herdr-agent-state.sh";
    ".codex/herdr-agent-state.sh".source = src + "/codex/herdr-agent-state.sh";
    ".claude/CLAUDE.md".source = src + "/common/AGENTS.md";
    ".codex/AGENTS.md".source = src + "/common/AGENTS.md";
    ".claude/settings.json".source = json "claude-settings.json" defaults.claude;
    ".codex/hooks.json".source = json "codex-hooks.json" defaults.hooks;
  } // skills ".agents/skills" "codex" // skills ".claude/skills" "claude";

  home.activation.aiDefaults = config.lib.dag.entryAfter [ "linkGeneration" ] ''
    run ${unstable.python314}/bin/python3 ${./sync-ai-config.py} \
      --defaults ${json "ai-defaults.json" defaults}
  '';
  home.activation.takumiGuard = lib.mkIf (wsl || pkgs.stdenv.isDarwin || devOp != null)
    (config.lib.dag.entryAfter [ "linkGeneration" ] ''
      (export PATH="${lib.makeBinPath [ unstable.nodejs_24 unstable.ruby_4_0 unstable.go pkgs.coreutils pkgs.gnugrep ]}:$HOME/.local/bin:$newGenPath/home-path/bin:$PATH"
       ${lib.optionalString (devOp != null) "export TAKUMI_OP_BIN=${devOp}"}
       run ${pkgs.bash}/bin/bash ${../takumi-guard/sync-takumi-guard.sh})
    '');
}
