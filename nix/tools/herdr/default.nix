{ config, pkgs, lib, inputs, ... }:
let
  toml = pkgs.formats.toml { };
  herdr = import ./package.nix {
    inherit lib;
    inherit (pkgs.stdenv.hostPlatform) system;
    inherit (config.dotfiles.herdr) followInput devPorts;
    upstream = inputs.herdr;
  };
in
{
  options.dotfiles.herdr = {
    followInput.enable = lib.mkEnableOption "SSH agent selection on Herdr pane input";
    devPorts.enable = lib.mkEnableOption "Herdr localhost forwarding for the dev SSH target";
    devPorts.exclude = lib.mkOption {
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
