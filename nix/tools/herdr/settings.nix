{ prefixKey }:
{
  onboarding = false;
  keys = {
    prefix = "ctrl+${prefixKey}";
    focus_pane_left = "prefix+h";
    focus_pane_down = "prefix+j";
    focus_pane_up = "prefix+k";
    focus_pane_right = "prefix+l";
    zoom = "prefix+z";
    close_pane = "prefix+x";
    resize_mode = "prefix+r";
    split_vertical = "prefix+/";
    split_horizontal = "prefix+minus";
    goto = "prefix+space";
    settings = "prefix+c";
    new_tab = [ "prefix+t" "ctrl+shift+t" ];
    close_tab = [ "prefix+shift+x" "ctrl+shift+w" ];
    workspace_picker = "prefix+w";
    new_workspace = "prefix+shift+w";
    rename_workspace = "prefix+shift+e";
    previous_workspace = "prefix+[";
    next_workspace = "prefix+]";
    previous_agent = "prefix+{";
    next_agent = "prefix+}";
    copy_mode = [ "prefix+v" "ctrl+shift+x" ];
    command = [
      {
        key = "prefix+y";
        type = "shell";
        command = "~/.config/herdr/scripts/copy-last-output.sh";
        description = "copy last command output";
      }
      {
        key = "prefix+s";
        type = "popup";
        command = "direction=$(printf \"%s\\n\" left down up right | fzf --prompt=\"swap> \") && \"\${HERDR_BIN_PATH:-herdr}\" pane swap --pane \"$HERDR_ACTIVE_PANE_ID\" --direction \"$direction\"";
        description = "swap pane in the selected direction";
      }
      {
        key = "prefix+g";
        type = "popup";
        command = "~/.config/herdr/scripts/ghq-workspace.sh";
        description = "open ghq repository as workspace";
        width = "80%";
        height = "80%";
      }
    ];
  };
  ui = {
    toast = {
      delivery = "system";
    };
    status_indicators = "symbols";
  };
}
