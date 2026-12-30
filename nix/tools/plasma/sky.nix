{ config, lib, pkgs, ... }:
let
  # Match the tab palette in ../wezterm/title.lua.
  base = [ 11 14 20 ];
  panel = [ 21 25 34 ];
  raised = [ 36 40 59 ];
  text = [ 192 202 245 ];
  muted = [ 169 177 214 ];
  blue = [ 122 162 247 ];
  sky = [ 125 207 255 ];
  red = [ 247 118 142 ];
  csv = rgb: lib.concatMapStringsSep "," toString rgb;
  palette = import ./sky-palette.nix;
  # Noctalia's runtime loader rejects a palette without a full terminal map,
  # even when no terminal templates are enabled.
  ansi = {
    black = palette.surface;
    red = palette.error;
    green = "#9ECE6A";
    yellow = "#E0AF68";
    blue = palette.primary;
    magenta = palette.tertiary;
    cyan = palette.secondary;
    white = palette.on_surface;
  };
  terminal = {
    background = palette.surface;
    foreground = palette.on_surface;
    cursor = palette.secondary;
    cursor_text = palette.surface;
    selection_bg = palette.primary;
    selection_fg = palette.on_primary;
    normal = ansi;
    bright = ansi // { black = "#565F89"; white = "#E0E6FF"; };
  };
  colors = background: foreground: lib.mapAttrs (_: csv) {
    BackgroundNormal = background;
    BackgroundAlternate = if background == base then panel else raised;
    ForegroundNormal = foreground;
    ForegroundInactive = muted;
    ForegroundActive = sky;
    ForegroundLink = sky;
    ForegroundVisited = [ 187 154 247 ];
    ForegroundNegative = red;
    ForegroundNeutral = [ 224 175 104 ];
    ForegroundPositive = [ 158 206 106 ];
    DecorationFocus = sky;
    DecorationHover = sky;
  };
  scheme = {
    General = { Name = "WezSky"; ColorScheme = "WezSky"; };
    "Colors:Window" = colors panel text;
    "Colors:View" = colors base text;
    "Colors:Button" = colors raised text;
    "Colors:Header" = colors base text;
    "Colors:Header][Inactive" = colors panel muted;
    "Colors:Complementary" = colors base text;
    "Colors:Tooltip" = colors raised text;
    "Colors:Selection" = (colors blue base) // {
      BackgroundAlternate = csv sky;
      ForegroundInactive = csv panel;
      ForegroundActive = csv base;
      ForegroundLink = csv base;
    };
    WM = lib.mapAttrs (_: csv) {
      activeBackground = base;
      activeForeground = text;
      activeBlend = text;
      inactiveBackground = panel;
      inactiveForeground = muted;
      inactiveBlend = muted;
    };
  };
  buttons = { Close = blue; Minimize = [ 110 181 240 ]; Maximize = sky; };
  buttonColors = state: lib.mapAttrs' (name: normal:
    let hover = if name == "Close" then red else sky;
    in lib.nameValuePair "ButtonOverrideColors${state}${name}" (builtins.toJSON {
      BackgroundNormal = [ (if state == "Active" then 100 else 55) ] ++ normal;
      BackgroundHover = hover;
      BackgroundPress = hover;
      IconHover = base;
      IconPress = base;
    })) buttons;
in
{
  xdg.configFile."noctalia-plasma/noctalia/palettes/WezSky.json".text = builtins.toJSON {
    version = 2;
    dark = palette // { inherit terminal; };
  };
  xdg.dataFile."color-schemes/WezSky.colors".text = lib.generators.toINI { } scheme;
  programs.plasma.workspace.colorScheme = "WezSky";
  programs.plasma.configFile."klassy/klassyrc" = {
    Windeco = {
      ButtonShape = "ShapeSmallCircle";
      IconSize = "IconSmall";
      WindowCornerRadius = 12;
    };
    TitleBarSpacing = {
      TitleBarLeftMargin = 10;
      TitleBarTopMargin = 5.5;
      TitleBarBottomMargin = 5.5;
    };
    ButtonColors = buttonColors "Active" // buttonColors "Inactive";
    ButtonBehaviour = lib.genAttrs (lib.concatMap (state: [
      "ShowIconNormally${state}" "ShowCloseIconNormally${state}"
      "ShowBackgroundNormally${state}" "ShowCloseBackgroundNormally${state}"
      "ShowIconOnHover${state}" "ShowCloseIconOnHover${state}"
    ]) [ "Active" "Inactive" ]) (key: !(lib.hasInfix "IconNormally" key));
  };

  # GUI state takes precedence over desktop.toml. Migrate the old default only.
  home.activation.migrateNoctaliaCatppuccin = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    state=${lib.escapeShellArg config.xdg.stateHome}/noctalia-plasma/noctalia/settings.toml
    if [[ -f "$state" && ! -L "$state" ]] && ${pkgs.gawk}/bin/awk '
      /^\[/ { theme = ($0 == "[theme]") }
      theme && /^builtin = "Catppuccin"$/ { old = 1 }
      theme && /^source = "builtin"$/ { builtin = 1 }
      END { exit !(old && builtin) }' "$state"; then
      run ${pkgs.gnused}/bin/sed -i '/^\[theme\]$/,/^\[/ { /^source = "builtin"$/d; }' "$state"
    fi
  '';
}
