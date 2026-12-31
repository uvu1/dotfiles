{ config, lib, pkgs, wsl, ... }:
let
  linuxDesktop = pkgs.stdenv.isLinux && !wsl;
  settings = {
    use_fancy_tab_bar = false;
    tab_bar_at_bottom = false;
    hide_tab_bar_if_only_one_tab = false;
    show_new_tab_button_in_tab_bar = false;
    show_close_tab_button_in_tabs = false;
    tab_max_width = 32;
    initial_cols = 120;
    initial_rows = 32;
    font_size = if wsl || linuxDesktop then 14 else 18;
    font = lib.generators.mkLuaInline ("wezterm.font_with_fallback(" + lib.generators.toLua {} [
      # The Mono variant shrinks wide icons such as Starship's NixOS logo.
      { family = if linuxDesktop then "JetBrainsMono Nerd Font" else "JetBrains Mono"; weight = "Medium"; }
      (if linuxDesktop then { family = "Noto Sans CJK JP"; } else if wsl then { family = "Hiragino Maru Gothic ProN"; } else { family = "Hiragino Sans"; weight = "Medium"; })
    ] + ")");
    text_background_opacity = 0.9;
    macos_window_background_blur = 20;
    background = [
      { source.Color = "#121212"; width = "100%"; height = "100%"; opacity = if wsl then 0.99 else 0.9; }
      {
        source.File = lib.generators.mkLuaInline ''wezterm.config_dir .. "/resources/background.jpg"'';
        opacity = 0.12; vertical_align = "Middle"; horizontal_align = "Center";
      }
    ];
    default_cursor_style = "SteadyBar";
    window_content_alignment = { horizontal = "Center"; vertical = "Center"; };
    use_ime = true;
    # Request server-side decorations so KWin controls the title buttons.
    window_decorations = if linuxDesktop then "TITLE | RESIZE" else "RESIZE";
    enable_tab_bar = true;
    window_close_confirmation = "NeverPrompt";
    default_prog = if wsl
      then [ "wsl.exe" "--cd" "~" "--exec" "${config.home.homeDirectory}/.nix-profile/bin/zsh" "-il" ]
      else if linuxDesktop then [ "${pkgs.zsh}/bin/zsh" "-il" ]
      else [ "/bin/zsh" "-il" ];
  } // lib.optionalAttrs linuxDesktop {
    font_dirs = [ "${pkgs.nerd-fonts.jetbrains-mono}/share/fonts/truetype/NerdFonts/JetBrainsMono" ];
  } // (if wsl then { allow_win32_input_mode = false; } else if linuxDesktop then lib.optionalAttrs (config.home.sessionVariables ? LIBGL_ALWAYS_SOFTWARE) { front_end = "Software"; } else {
    send_composed_key_when_left_alt_is_pressed = false;
    native_macos_fullscreen_mode = true;
  });
  files = {
    "appearance.lua" = ./title.lua;
    "keybinds.lua" = pkgs.writeText "keybinds.lua" ''
      local wezterm = require("wezterm")
      local act = wezterm.action
      return function(config)
        local keys = ${lib.generators.toLua {} (import ./keys.nix {
          inherit lib wsl; prefixKey = import ../herdr/prefix.nix;
        })}
        for key, value in pairs(keys) do config[key] = value end
      end
    '';
    "resources/background.jpg" = ./background.jpg;
    "wezterm.lua" = pkgs.writeText "wezterm.lua" ''
      local wezterm = require("wezterm")
      local config = wezterm.config_builder()
      for key, value in pairs(${lib.generators.toLua {} settings}) do config[key] = value end
      wezterm.on("gui-startup", function(cmd)
        cmd = cmd or {}
        -- With --cwd alone WezTerm fills args with the default login shell.
        local shell = config.default_prog
        local cwd_only = cmd.cwd and cmd.args and
          table.concat(cmd.args, "\0") == table.concat(shell, "\0")
        if not cmd.args or cwd_only then
          cmd.args = { table.unpack(shell) }
          table.insert(cmd.args, "-c")
          table.insert(cmd.args, [[herdr; exec "$0" -il]])
        end
        local _, _, window = wezterm.mux.spawn_window(cmd)
        ${lib.optionalString (!wsl && !linuxDesktop) "window:gui_window():toggle_fullscreen()"}
      end)
      local appearance = wezterm.config_dir .. "/appearance.lua"
      local keybinds = wezterm.config_dir .. "/keybinds.lua"
      wezterm.add_to_config_reload_watch_list(appearance)
      wezterm.add_to_config_reload_watch_list(keybinds)
      dofile(appearance)(config, ${lib.boolToString wsl})
      dofile(keybinds)(config)
      return config
    '';
  };
  winDir = "/mnt/c/Users/${config.home.username}/.config/wezterm";
in
{
  xdg.configFile = lib.optionalAttrs (!wsl) (lib.mapAttrs' (name: source:
    lib.nameValuePair "wezterm/${name}" { inherit source; }) files);
  home.activation.windowsWezTerm = lib.mkIf wsl (config.lib.dag.entryAfter [ "writeBoundary" ]
    (lib.concatStrings (lib.mapAttrsToList (name: source:
      (import ../../lib/install-file.nix { inherit pkgs lib; }) source "${winDir}/${name}"
    ) files)));
}
