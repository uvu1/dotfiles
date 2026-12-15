{
  model = "gpt-6.2-sol";
  model_reasoning_effort = "medium";
  approval_policy = "on-request";
  approvals_reviewer = "auto_review";
  sandbox_mode = "workspace-write";
  features = {
    hooks = true;
    default_mode_request_user_input = true;
  };
  tui = {
    status_line = [ "model-with-reasoning" "project-name" "git-branch" "five-hour-limit" "weekly-limit" "context-remaining" ];
    status_line_use_colors = true;
  };
  marketplaces = {
    wakatime = {
      source_type = "git";
      source = "https://github.com/wakatime/codex-cli-wakatime.git";
    };
  };
  plugins = {
    "codex-cli-wakatime@wakatime" = {
      enabled = true;
    };
  };
}
