{ pkgs, controls }:
let
  inherit (pkgs) lib;
in
pkgs.stdenv.mkDerivation (final: {
  pname = "opendeck";
  version = "2.14.4";
  src = pkgs.fetchurl {
    url = "https://github.com/nekename/OpenDeck/releases/download/v${final.version}/opendeck_${final.version}_amd64.deb";
    hash = "sha256-1CdE/AJtbAbPBDcaldVYX9rA7D5uUxiObe9OvVfiAyI=";
  };
  nativeBuildInputs = with pkgs; [ autoPatchelfHook wrapGAppsHook3 pkg-config ];
  buildInputs = with pkgs; [
    openssl fontconfig systemd gtk3 webkitgtk_4_1 libsoup_3 dbus libxcb
    libxkbcommon stdenv.cc.cc.lib libayatana-appindicator librsvg
  ];
  dontUnpack = true;
  installPhase = ''
    runHook preInstall
    ar p "$src" data.tar.gz | tar xz usr
    mkdir -p "$out"
    cp -r usr/{bin,share} "$out/"
    # Expose the patched bundled plugin via Home Manager, not Tauri's auto-updater.
    cp -r usr/lib/opendeck/plugins "$out/plugins"
    runHook postInstall
  '';
  preFixup = ''
    gappsWrapperArgs+=(
      --prefix PATH : ${lib.makeBinPath [ controls pkgs.bash pkgs.xdg-utils ]}
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ pkgs.libayatana-appindicator ]}
    )
  '';
  postFixup = ''
    mv "$out/bin/opendeck" "$out/bin/.opendeck-launch"
    cat > "$out/bin/opendeck" <<EOF
    #!${pkgs.runtimeShell}
    ${controls}/bin/desktop-deck init ${final.version} || exit 1
    exec "$out/bin/.opendeck-launch" "\$@"
    EOF
    chmod +x "$out/bin/opendeck"
  '';
  meta = {
    mainProgram = "opendeck";
    platforms = [ "x86_64-linux" ];
    homepage = "https://github.com/nekename/OpenDeck";
  };
})
