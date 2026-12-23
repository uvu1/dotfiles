{ pkgs, ... }:
let
  toml = pkgs.formats.toml { };
in
{
  xdg.configFile."mise/config.toml".source = toml.generate "mise.toml" {
    settings = {
      experimental = true;
      idiomatic_version_file_enable_tools = [ "ruby" "node" ];
      not_found_auto_install = false;
    };
  };
}
