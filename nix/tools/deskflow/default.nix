{ lib, pkgs, ... }:
{
  home.packages = [ pkgs.deskflow ];

  # Deskflow writes GUI settings beside its local trust state. Seed a writable
  # file once, never replace existing settings or put trust decisions in Git.
  home.activation.seedDeskflow = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    config="$HOME/Library/Deskflow/Deskflow.conf"
    if [[ ! -e "$config" && ! -L "$config" ]]; then
      run ${pkgs.coreutils}/bin/install -Dm600 ${./client.conf} "$config"
    fi
  '';
}
