{
  "$schema" = "https://starship.rs/config-schema.json";
  add_newline = true;
  format = "$os  in $directory$username$git_branch$git_status$git_state$python$nodejs$rust$golang$lua$cpp$cmd_duration$time\n$character";
  os = {
    disabled = false;
    style = "bold green";
    format = "$symbol";
    symbols = {
      Windows = "";
      Arch = "󰣇";
      Macos = "";
      NixOS = "";
      Ubuntu = "";
    };
  };
  username = {
    format = "as [$user]($style) ";
    disabled = false;
    show_always = true;
    style_user = "white bold";
    style_root = "red bold";
  };
  directory = {
    style = "blue";
    format = "[$path]($style) ";
  };
  git_branch = {
    format = "[on $branch]($style) ";
    style = "purple";
  };
  git_status = {
    style = "cyan";
    format = "([$all_status$ahead_behind]($style) )";
  };
  git_state = {
    style = "yellow";
    format = "[$state( $progress_current/$progress_total)]($style) ";
  };
  time = {
    disabled = false;
    format = "at [$time]($style)";
    time_format = "%H:%M";
  };
  character = {
    success_symbol = "[❯](green)";
    error_symbol = "[❯](red)";
  };
}
