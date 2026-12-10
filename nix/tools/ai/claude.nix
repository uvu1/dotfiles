{
  "$schema" = "https://json.schemastore.org/claude-code-settings.json";
  attribution = {
    commit = "";
    pr = "";
  };
  permissions = {
    allow = [
      "Bash(agent-browser --version)"
      "Bash(agent-browser doctor:*)"
      "Bash(agent-browser skills:*)"
      "Bash(agent-browser open --allowed-domains localhost,127.0.0.1 http://localhost:*)"
      "Bash(agent-browser open --allowed-domains localhost,127.0.0.1 http://127.0.0.1:*)"
      "Bash(agent-browser open http://localhost:*)"
      "Bash(agent-browser open http://127.0.0.1:*)"
      "Bash(agent-browser goto http://localhost:*)"
      "Bash(agent-browser goto http://127.0.0.1:*)"
      "Bash(agent-browser screenshot:*)"
      "Bash(agent-browser snapshot:*)"
      "Bash(agent-browser wait:*)"
      "Bash(agent-browser get:*)"
      "Bash(agent-browser is:*)"
      "Bash(agent-browser click:*)"
      "Bash(agent-browser press:*)"
      "Bash(agent-browser hover:*)"
      "Bash(agent-browser scroll:*)"
      "Bash(agent-browser console:*)"
      "Bash(agent-browser errors:*)"
      "Bash(agent-browser tab:*)"
      "Bash(agent-browser close:*)"
      "Bash(herdr --skill)"
    ];
    deny = [
      "Read(./.env)"
      "Read(./.env.*)"
      "Read(./secrets/**)"
      "Read(./config/credentials.json)"
      "Read(~/.ssh/**)"
      "Read(~/.aws/credentials)"
      "Read(~/.config/gh/hosts.yml)"
      "Read(~/.codex/auth.json)"
      "Read(~/.claude.json)"
      "Bash(agent-browser chat:*)"
      "Bash(agent-browser eval:*)"
      "Bash(agent-browser cookies:*)"
      "Bash(agent-browser storage:*)"
      "Bash(agent-browser auth:*)"
      "Bash(agent-browser state:*)"
    ];
  };
  model = "opus";
  hooks = {
    SessionStart = [
      {
        matcher = "^(startup|resume|clear|compact|fork)$";
        hooks = [
          {
            type = "command";
            command = "bash ~/.claude/hooks/herdr-agent-state.sh session";
            timeout = 10;
          }
        ];
      }
    ];
  };
  statusLine = {
    type = "command";
    command = "input=$(cat); five=$(echo \"$input\" | jq -r '.rate_limits.five_hour.used_percentage // empty'); week=$(echo \"$input\" | jq -r '.rate_limits.seven_day.used_percentage // empty'); out=$(printf '[%s@%s %s]' \"$(whoami)\" \"$(hostname -s)\" \"$(basename \"$(pwd)\")\"); [ -n \"$five\" ] && out=\"$out 5h:$(printf '%.0f' \"$five\")%\"; [ -n \"$week\" ] && out=\"$out 7d:$(printf '%.0f' \"$week\")%\"; echo \"$out\"";
  };
  enabledPlugins = {
    "ruby-lsp@claude-plugins-official" = true;
    "claude-code-wakatime@wakatime" = true;
  };
  extraKnownMarketplaces = {
    wakatime = {
      source = {
        source = "github";
        repo = "wakatime/claude-code-wakatime";
      };
    };
  };
  effortLevel = "xhigh";
  modelSettings = {
    claude-opus-5 = {
      effortLevel = "xhigh";
    };
    claude-opus-5-5 = {
      effortLevel = "high";
    };
  };
  tui = "default";
  skipDangerousModePermissionPrompt = true;
  theme = "dark";
  agentPushNotifEnabled = true;
}
