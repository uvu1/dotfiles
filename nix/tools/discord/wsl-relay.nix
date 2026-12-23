target:
{ config, pkgs, unstable, ... }:
let
  relayArchive = pkgs.fetchurl {
    url = "https://github.com/jstarks/npiperelay/releases/download/v0.1.0/npiperelay_windows_amd64.zip";
    sha256 = "6b9ef61ffd17c03507a9a3d54d815dceb3dae669ac67fc3bf4225d1e764ce5f6";
  };
  relayExe = pkgs.runCommand "npiperelay-0.1.0.exe" { } ''
    ${pkgs.unzip}/bin/unzip -p ${relayArchive} npiperelay.exe > "$out"
    test -s "$out"
  '';
in
{
  home.packages = [ unstable.socat ];
  home.activation.discordRelay = config.lib.dag.entryAfter [ "writeBoundary" ] ''
    if ! ${pkgs.diffutils}/bin/cmp -s ${relayExe} "${target}"; then
      run ${pkgs.coreutils}/bin/install -Dm755 ${relayExe} "${target}"
    fi
  '';

  systemd.user.services.discord-ipc-relay = {
    Unit.Description = "Relay Discord IPC to the Windows desktop client";
    Service = {
      RuntimeDirectory = "discord-relay";
      RuntimeDirectoryMode = "0700";
      ExecStart = "${unstable.socat}/bin/socat UNIX-LISTEN:%t/discord-relay/discord-ipc-0,fork,mode=0600 'EXEC:${config.home.homeDirectory}/.local/bin/npiperelay.exe //./pipe/discord-ipc-0'";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
