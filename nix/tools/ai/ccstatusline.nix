let
  separator = id: { inherit id; type = "separator"; character = " · "; };
in
{
  version = 4;
  lines = [
    [
      {
        id = "model";
        type = "model";
        metadata.label = "󰚩 ";
        color = "green";
      }
      (separator "before-effort")
      {
        id = "effort";
        type = "thinking-effort";
        rawValue = true;
        color = "cyan";
      }
      (separator "before-project")
      {
        id = "project";
        type = "custom-command";
        commandPath = ''root=$(git rev-parse --show-toplevel 2>/dev/null || pwd); printf ' %s' "$(basename "$root")"'';
        color = "blue";
      }
      (separator "before-branch")
      {
        id = "branch";
        type = "git-branch";
        character = "";
        metadata.hide = "no-git";
        color = "magenta";
      }
    ]
  ];
}
