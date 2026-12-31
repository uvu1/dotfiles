{ pkgs, lib, ... }:
{
  home.packages = [ pkgs.spotify ];
  # Set volume once per Spotify process, not on each track or playback change.
  systemd.user.services.spotify-start-volume = {
    Unit = {
      Description = "Set Spotify volume to 25% on startup";
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Restart = "on-failure";
      ExecStart = toString (pkgs.writeShellScript "spotify-start-volume" ''
        export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.glib pkgs.systemd ]}
        ${builtins.readFile ./start-volume.sh}
      '');
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
