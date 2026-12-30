{ pkgs, lib, ... }:
let
  python = pkgs.python3.withPackages (p: [ p.pillow ]);
  controls = pkgs.writeShellScriptBin "desktop-deck" ''
    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.systemd pkgs.playerctl pkgs.wireplumber pkgs.ddcutil ]}
    export DECK_FONT=${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans-Bold.ttf
    exec ${python}/bin/python3 -I ${./deck.py} "$@"
  '';
  opendeck = import ./opendeck.nix { inherit pkgs controls; };
  starter = "com.amansprojects.starterpack.sdPlugin";
in
{
  services.playerctld.enable = true;
  home.packages = [ opendeck controls pkgs.ddcutil ];
  xdg.configFile."opendeck/plugins/${starter}".source = "${opendeck}/plugins/${starter}";
  xdg.configFile."autostart/opendeck.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=OpenDeck
    Exec=${lib.getExe opendeck} --hide
    Terminal=false
  '';
}
