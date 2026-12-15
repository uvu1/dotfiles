{ inputs, lib, pkgs, ... }:
let
  toml = pkgs.formats.toml { };
  bootstrapTools = (builtins.fromTOML (builtins.readFile ../../../mise/mise.toml)).tools;
  # v0.3.0 の GitHub Release には Linux aarch64 のバイナリがない。
  dotflowFromNix = pkgs.stdenv.hostPlatform.system == "aarch64-linux";
  dotflow = pkgs.rustPlatform.buildRustPackage {
    pname = "dotflow";
    version = bootstrapTools."github:uvu1/dotflow";
    src = inputs.dotflow-src;
    cargoLock.lockFile = "${inputs.dotflow-src}/Cargo.lock";
    nativeCheckInputs = [ pkgs.gitMinimal ];
  };
in
{
  home.packages = lib.optional dotflowFromNix dotflow;

  xdg.configFile."mise/config.toml".source = toml.generate "mise.toml" {
    settings = {
      experimental = true;
      idiomatic_version_file_enable_tools = [ "ruby" "node" ];
      not_found_auto_install = false;
    };
    tools = (lib.optionalAttrs (!dotflowFromNix) bootstrapTools) // {
      claude = "latest";
      "aqua:openai/codex" = "latest";
      "aqua:vercel-labs/agent-browser" = "latest";
      herdr = "latest";
      "aqua:anomalyco/opencode" = "2";
    };
  };
}
