{ config, lib, unstable, ... }:
let
  tmux = lib.getExe unstable.tmux;
in
{
  home.activation.reloadTmux = config.lib.dag.entryAfter [ "linkGeneration" ] ''
    if [[ ! -v DRY_RUN ]] && ${tmux} -N has-session 2>/dev/null; then
      ${tmux} -N source-file "${config.xdg.configHome}/tmux/tmux.conf" ||
        echo "warning: tmux の設定を再読み込みできませんでした" >&2
    fi
  '';

  xdg.configFile."tmux/tmux.conf".text = ''
    set -g prefix C-t
    set -g status-style bg=default,fg=default
    set -g message-style 'bg=yellow,fg=black,align=right,width=50%'
    set -g message-command-style 'bg=black,fg=yellow,align=right,width=50%'
    unbind C-b
    bind C-t send-prefix
    set -g base-index 1
    set -g renumber-windows on
    bind t new-window -c "#{pane_current_path}"
    bind w confirm-before -p "Close window #I (#W)? (y/n)" kill-window
    bind / split-window -h -c "#{pane_current_path}"
    bind - split-window -v -c "#{pane_current_path}"
  '';
}
