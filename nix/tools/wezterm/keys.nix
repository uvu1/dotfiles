{ lib, prefixKey, wsl }:
let
  lua = lib.generators.mkLuaInline;
  bind = mods: key: action: { inherit key mods; action = lua action; };
  ctrlShift = bind "CTRL|SHIFT";
  ctrl = bind "CTRL";
  leader = bind "LEADER";
  search = ''act.Search({ CaseInSensitiveString = "" })'';
  url = "(?:https?://|mailto:|file:|ssh://|git://)[^\\s<>\"'`]+";
  copyMode = mods: key: action: bind mods key "act.CopyMode(${builtins.toJSON action})";
  tabKeys = tab: let n = toString tab; key = "phys:" + n; in [
    (leader key "act.ActivateTab(${toString (tab - 1)})")
    (ctrl key ''act.SendString(string.char(string.byte(${builtins.toJSON prefixKey}) - 96) .. "${n}")'')
  ];
in
{
  disable_default_key_bindings = true;
  leader = { key = "b"; mods = "CTRL"; timeout_milliseconds = 1000; };
  quick_select_patterns = [
    url
    ''\b[0-9a-f]{7,40}\b''
    ''\b[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+#[0-9]+\b''
    ''\b(?:issues|pull)/[0-9]+\b''
    ''[\w./~_-]+:\d+''
    ''\b(?:[0-9]{1,3}\.){3}[0-9]{1,3}:[0-9]{2,5}\b''
    ''\b[a-z0-9](?:[-a-z0-9]*[a-z0-9])?-[a-z0-9]{8,10}-[a-z0-9]{5}\b''
    ''\b[A-Za-z0-9-]+/[A-Za-z0-9-]+\b''
    ''\b[a-zA-Z0-9.-]+\.(?:dev|local|me|com|net|org|io|jp)\b''
    ''\b[A-Za-z]:\\[^\s:*?"<>|]+''
    ''\b[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[A-Za-z]+\b''
  ];
  keys = [
    (ctrlShift "p" "act.ActivateCommandPalette")
    (ctrlShift "c" ''act.CopyTo("Clipboard")'')
    (ctrlShift "v" ''act.PasteFrom("Clipboard")'')
    (ctrlShift "f" search)
    (ctrlShift "b" search)
    (ctrlShift "n" "act.SpawnWindow")
    (ctrlShift "r" "act.ReloadConfiguration")
    (ctrlShift "l" "act.ShowDebugOverlay")
    (ctrlShift "," "wezterm.action_callback(function() wezterm.open_with(wezterm.config_file) end)")
    (ctrlShift "Enter" "act.ToggleFullScreen")
    (ctrl "0" "act.ResetFontSize")
    (ctrl "=" "act.IncreaseFontSize")
    (ctrl "+" "act.IncreaseFontSize")
    (ctrl "-" "act.DecreaseFontSize")
    (ctrlShift "Space" "act.QuickSelect")
    (ctrlShift "o" ''act.QuickSelectArgs({
      label = "open URL", patterns = { ${lib.generators.toLua {} url} }, skip_action_on_paste = true,
      action = wezterm.action_callback(function(window, pane)
        wezterm.open_with(window:get_selection_text_for_pane(pane))
      end),
    })'')
    (bind "SHIFT" "Enter" (if wsl then ''act.SendString("\x1b\r")'' else ''act.SendString("\x1b[13;2u")''))
    (bind "ALT" "[" ''act.SendString("\x1b[91;3u")'')
    (bind "ALT" "]" ''act.SendString("\x1b[93;3u")'')
    (leader "t" ''act.SpawnTab("CurrentPaneDomain")'')
    (leader "w" ''act.CloseCurrentTab({ confirm = true })'')
    (bind "LEADER|CTRL" "b" ''act.SendKey({ key = "b", mods = "CTRL" })'')
  ] ++ map (key: ctrlShift key ''act.SendString("\x1b[" .. string.byte("${key}") .. ";6u")'') [ "t" "w" "x" ]
    ++ lib.concatMap tabKeys (lib.range 1 9);

  key_tables.search_mode = [
    (copyMode "NONE" "Enter" "PriorMatch")
    (copyMode "NONE" "Escape" "Close")
    (copyMode "CTRL" "n" "NextMatch")
    (copyMode "CTRL" "p" "PriorMatch")
    (copyMode "CTRL" "r" "CycleMatchType")
    (copyMode "CTRL" "u" "ClearPattern")
    (copyMode "NONE" "PageUp" "PriorMatchPage")
    (copyMode "NONE" "PageDown" "NextMatchPage")
    (copyMode "NONE" "UpArrow" "PriorMatch")
    (copyMode "NONE" "DownArrow" "NextMatch")
    (copyMode "CTRL|SHIFT" "f" "NextMatch")
    (copyMode "CTRL|SHIFT" "b" "PriorMatch")
  ];
  mouse_bindings = [ {
    event.Up = { streak = 1; button = "Left"; };
    mods = "NONE";
    action = lua ''act.CompleteSelectionOrOpenLinkAtMouseCursor("ClipboardAndPrimarySelection")'';
  } ];
}
