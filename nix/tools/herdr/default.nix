{ config, pkgs, lib, ... }:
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
}
