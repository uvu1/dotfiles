{ config, pkgs, lib, ... }:
let
  terminalException = {
    type = "frontmost_application_unless";
    bundle_identifiers = [ "^com\\.github\\.wez\\.wezterm$" "^com\\.apple\\.Terminal$" ];
  };
  shortcut = key: target: fromMods: toMods: {
    type = "basic";
    conditions = [ terminalException ];
    from = { key_code = key; modifiers = fromMods; };
    to = [ { key_code = target; modifiers = toMods; } ];
  };
  normal = key: shortcut key key { mandatory = [ "control" ]; optional = [ "shift" ]; } [ "left_command" ];
  shifted = key: target: mods: description:
    (shortcut key target { mandatory = mods; } [ "left_command" "left_shift" ]) // { inherit description; };
  profile = {
    name = "Default profile";
    selected = true;
    virtual_hid_keyboard.keyboard_type_v2 = "ansi";
    simple_modifications = [
      { from.apple_vendor_top_case_key_code = "keyboard_fn"; to = [ { key_code = "left_control"; } ]; }
      { from.key_code = "right_option"; to = [ { apple_vendor_top_case_key_code = "keyboard_fn"; } ]; }
    ];
    complex_modifications.rules = [
      {
        manipulators = [ {
          type = "basic";
          description = "Change caps_lock to f18(toggle ime via macOS input source shortcut)";
          from = { key_code = "caps_lock"; modifiers.optional = [ "any" ]; };
          to = [ { key_code = "f18"; } ];
        } ];
      }
      {
        description = "Windows-style shortcuts: ctrl -> cmd (except terminal)";
        manipulators = map normal (lib.stringToCharacters "acfgknrtvwxz") ++ [
          (shifted "y" "z" [ "control" ] "ctrl+y -> cmd+shift+z (redo)")
          (shifted "p" "p" [ "control" "shift" ] "ctrl+shift+p -> cmd+shift+p (private window)")
        ];
      }
    ];
  };
in
{
  home.activation.karabinerSettings = config.lib.dag.entryAfter [ "linkGeneration" ] (
    (import ../../lib/install-file.nix { inherit pkgs lib; })
      (pkgs.writeText "karabiner.json" (builtins.toJSON { profiles = [ profile ]; }))
      "${config.xdg.configHome}/karabiner/karabiner.json"
  );
}
