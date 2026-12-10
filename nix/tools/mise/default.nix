{
  settings = {
    experimental = true;
    idiomatic_version_file_enable_tools = [ "ruby" "node" ];
    not_found_auto_install = false;
  };
  tools = {
    inherit ((builtins.fromTOML (builtins.readFile ../../../mise/mise.toml)).tools) "github:uvu1/dotflow";
    claude = "latest";
    "aqua:openai/codex" = "latest";
    "aqua:vercel-labs/agent-browser" = "latest";
    herdr = "latest";
    "aqua:anomalyco/opencode" = "2";
  };
}
