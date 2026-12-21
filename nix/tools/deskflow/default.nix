{ lib, pkgs, ... }:
{
  # nixpkgs places the bundle at the package root. Home Manager scans Applications/.
  home.packages = [
    (pkgs.linkFarm "deskflow-applications" {
      "Applications/Deskflow.app" = "${pkgs.deskflow}/Deskflow.app";
    })
  ];

  # Deskflow writes GUI settings beside its local trust state. Seed a writable
  # file once, never replace existing settings or put trust decisions in Git.
  home.activation.seedDeskflow = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    config="$HOME/Library/Deskflow/Deskflow.conf"
    if [[ ! -e "$config" && ! -L "$config" ]]; then
      run ${pkgs.coreutils}/bin/install -Dm600 ${./client.conf} "$config"
    fi
  '';
}
