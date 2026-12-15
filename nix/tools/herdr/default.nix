{ config, pkgs, lib, unstable, ... }:
let
  toml = pkgs.formats.toml {};
in
{
  home.activation.herdrSettings = config.lib.dag.entryAfter [ "linkGeneration" ] (
    (import ../../lib/install-file.nix { inherit pkgs lib; })
      (toml.generate "herdr.toml" (import ./settings.nix { prefixKey = import ./prefix.nix; }))
      "${config.xdg.configHome}/herdr/config.toml"
  );
  xdg.configFile."herdr/scripts".source = ./scripts;

  # ファイルが同じでも、起動中のサーバーが古い設定を保持している場合がある。
  home.activation.reloadHerdr = config.lib.dag.entryAfter [ "herdrSettings" ] ''
    if [[ ! -v DRY_RUN && -S "''${HERDR_SOCKET_PATH:-${config.xdg.configHome}/herdr/herdr.sock}" ]]; then
      if ! herdrBin=$(${lib.getExe unstable.mise} -C "$HOME" which herdr); then
        echo "warning: herdr の実行ファイルが見つかりません" >&2
      elif ! "$herdrBin" server reload-config; then
        echo "warning: herdr の設定を再読み込みできませんでした" >&2
      fi
    fi
  '';
}
