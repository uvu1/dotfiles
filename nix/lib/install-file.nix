# Writable destinations used by Windows and by apps that save with rename(2).
{ pkgs, lib }:
source: target:
let
  core = "${pkgs.coreutils}/bin";
  dest = lib.escapeShellArg target;
  dir = lib.escapeShellArg (builtins.dirOf target);
in ''
  if ! ${pkgs.diffutils}/bin/cmp -s ${source} ${dest}; then
    (
      if [[ -L ${dir} || -L ${dest} ]]; then
        echo "Existing link at ${target}; check bootstrap/migrate-mise-links.py before switching." >&2
        exit 1
      fi
      if [[ -v DRY_RUN ]]; then
        echo "Would install ${target}"
        exit 0
      fi
      ${core}/mkdir -p ${dir}
      tmp=$(${core}/mktemp ${dir}/.dotfiles.XXXXXXXX)
      trap '${core}/rm -f "$tmp"' EXIT
      ${core}/install -m644 ${source} "$tmp"
      ${core}/mv -fT "$tmp" ${dest}
    )
  fi
''
