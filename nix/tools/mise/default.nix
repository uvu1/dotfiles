{
  settings = {
    experimental = true;
    idiomatic_version_file_enable_tools = [ "ruby" "node" ];
    not_found_auto_install = false;
  };
  tools = {
    "github:uvu1/dotflow" = "0.2.0";
    claude = "latest";
    "aqua:openai/codex" = "latest";
    "aqua:vercel-labs/agent-browser" = "latest";
    herdr = "latest";
    "aqua:anomalyco/opencode" = "2";
  };
}
