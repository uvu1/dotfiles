# Spark Mail on fy-nix-desktop

`make apply` installs `spark-mail` and its desktop entries. After signing in to
Plasma, launch Spark Mail from Super+Space. Allow the browser to open Spark Mail
(Wine) when Google sign-in returns. This registers Spark-specific URI schemes,
not a global `mailto:` handler.

The Wine prefix `~/.local/share/spark-mail-wine` contains private mail and
account state. It is reused, not replaced. Never copy it to Git or the Nix store.
A separate Wine prefix is not a sandbox.

## One-time migration from the manual test

The two test launchers in `~/.local/share/applications` take priority over the
Home Manager profile. After applying, fully quit Spark, then move only those
launchers aside and log out and in again:

```sh
test -x "$HOME/.nix-profile/bin/spark-mail" && (
  set -e
  backup=$(mktemp -d "$HOME/.local/share/spark-launchers.XXXXXXXX")
  mv "$HOME/.local/share/applications/spark-mail.desktop" \
     "$HOME/.local/share/applications/spark-mail-wine-auth.desktop" "$backup/"
  echo "$backup"
)
```

## Updates

This is an unofficial Wine port. Update the installer URL and hash in
`package.nix` from https://sparkmailapp.com/spark3/win/changelog, not through
Spark's in-app updater. Review the pinned `kyryl-bogach/spark-mail-linux` shims
and recheck the renderer chunk in `titlebar.py` with each release. The app is
read-only; only its Foundation imports and Windows button CSS are changed.

Build the Home Manager generation without applying. Check first launch in a
fresh HOME and a separate graphical session. Verify Google sign-in, inbox,
Japanese text, title bar, Dock icon and relaunch before switching versions.
