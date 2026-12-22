{ config, pkgs, lib, inputs, ... }:
let
  toml = pkgs.formats.toml { };
  upstream = inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default;
  followInput = config.programs.herdrFollowInput.enable;
  ports = config.programs.herdrDevPorts;
  herdr = if followInput || ports.enable then upstream.overrideAttrs (old: {
    patches = (old.patches or [])
      ++ lib.optional followInput ./follow-input.patch
      ++ lib.optional ports.enable ./forward-ports.patch;
    # Upstream's build-only fileset omits fixtures embedded by the Rust test binary.
    postPatch = (old.postPatch or "") + ''
      mkdir -p tests
      cp -r ${inputs.herdr}/tests/fixtures tests/
      cp ${inputs.herdr}/distribution/latest.json distribution/
    '' + lib.optionalString ports.enable ''
      cp ${./forward_ports.rs} src/remote/forward_ports.rs
      echo '&${builtins.toJSON ports.exclude}' > src/remote/excluded_ports.in
    '';
    doCheck = true;
    checkPhase = ''
      cargo test --offline --locked --release --bin herdr -- \
        ${lib.optionalString followInput "platform::ssh_agent::tests"} ${lib.optionalString ports.enable "remote::forward_ports::tests"}
    '';
  }) else upstream;
in
{
  options.programs.herdrFollowInput.enable = lib.mkEnableOption "select the SSH agent on Herdr pane input";

  options.programs.herdrDevPorts = {
    enable = lib.mkEnableOption "Herdr localhost forwarding for the dev SSH target";
    exclude = lib.mkOption {
      type = lib.types.listOf lib.types.port;
      default = [ ];
      description = "TCP ports to skip when connected to dev.";
    };
  };

  config = {
    home.packages = [ herdr ];
    home.activation.herdrSettings = config.lib.dag.entryAfter [ "linkGeneration" ] (
      (import ../../lib/install-file.nix { inherit pkgs lib; })
        (toml.generate "herdr.toml" (import ./settings.nix { prefixKey = import ./prefix.nix; }))
        "${config.xdg.configHome}/herdr/config.toml"
    );
    xdg.configFile."herdr/scripts".source = ./scripts;

    # ファイルが同じでも、起動中のサーバーが古い設定を保持している場合がある。
    home.activation.reloadHerdr = config.lib.dag.entryAfter [ "herdrSettings" ] ''
      if [[ ! -v DRY_RUN && -S "''${HERDR_SOCKET_PATH:-${config.xdg.configHome}/herdr/herdr.sock}" ]]; then
        if ! ${herdr}/bin/herdr server reload-config; then
          echo "warning: herdr の設定を再読み込みできませんでした" >&2
        fi
      fi
    '';
  };
}
