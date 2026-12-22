{ config, pkgs, lib, ... }:
let
  keyboard = builtIn: {
    type = "device_if";
    identifiers = [ { is_built_in_keyboard = builtIn; } ];
  };
  # Apple keyboards can use either vendor ID depending on the transport.
  externalPCKeyboard = {
    type = "device_unless";
    identifiers = [
      { is_built_in_keyboard = true; }
      { vendor_id = 1452; }
      { vendor_id = 76; }
    ];
  };
  modifier = device: from: to: {
    type = "basic";
    conditions = [ device ];
    from = { key_code = from; modifiers.optional = [ "any" ]; };
    to = [ to ];
  };
  keyboardModifiers = {
    description = "Built-in: right Option -> Fn; external PC keyboards: swap Command and Option";
    manipulators = [
      (modifier (keyboard true) "right_option" { apple_vendor_top_case_key_code = "keyboard_fn"; })
    ] ++ lib.concatMap (side: [
      (modifier externalPCKeyboard "${side}_command" { key_code = "${side}_option"; })
      (modifier externalPCKeyboard "${side}_option" { key_code = "${side}_command"; })
    ]) [ "left" "right" ];
  };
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
    ];
    complex_modifications.rules = [
      keyboardModifiers
      {
        description = "External keyboards: Insert -> F18 (toggle IME)";
        manipulators = [ (modifier (keyboard false) "insert" { key_code = "f18"; }) ];
      }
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
  defaults = pkgs.writeText "karabiner.json" (builtins.toJSON { profiles = [ profile ]; });
  target = "${config.xdg.configHome}/karabiner/karabiner.json";
  install = import ../../lib/install-file.nix { inherit pkgs lib; };
in
{
  home.activation.karabinerSettings = config.lib.dag.entryAfter [ "linkGeneration" ] ''
    (
      set -e
      current=${lib.escapeShellArg target}
      source=${defaults}
      # Keep only local Modify events choices for keyboard/mouse composites.
      # Bluetooth identifiers must stay out of the Nix store.
      if [[ -f "$current" && ! -L "$current" ]]; then
        source=$(${pkgs.coreutils}/bin/mktemp)
        trap '${pkgs.coreutils}/bin/rm -f "$source"' EXIT
        ${pkgs.jq}/bin/jq -ce --slurpfile old "$current" '
          [ $old[0].profiles[] | select(.selected) | .devices[]?
            | select(.identifiers.is_keyboard and .identifiers.is_pointing_device)
            | select(.ignore | type == "boolean")
            | {identifiers, ignore}
          ] as $devices
          | if $devices == [] then . else .profiles[0].devices = $devices end
        ' ${defaults} > "$source"
      fi
      ${install ''"$source"'' target}
    )
  '';
}
