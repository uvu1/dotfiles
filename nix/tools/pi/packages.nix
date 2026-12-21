{ pkgs }:
let
  manifest = builtins.fromJSON (builtins.readFile ./package.json);
in pkgs.buildNpmPackage {
  pname = manifest.name;
  inherit (manifest) version;
  src = pkgs.lib.fileset.toSource {
    root = ./.;
    fileset = pkgs.lib.fileset.unions [ ./package.json ./package-lock.json ];
  };
  npmDepsHash = "sha256-f84ORTr3Lz//1V/vaalbI9Hr3ndna97Hs+jIo+KOidY=";
  # Pi supplies the host APIs. Use the bundled node-pty binaries, not install scripts.
  npmFlags = [ "--legacy-peer-deps" "--ignore-scripts" ];
  dontNpmBuild = true;
  installPhase = ''
    runHook preInstall
    patch -d node_modules/pi-subs-usage -p1 < ${./subs-usage.patch}
    # pi-scheduler 0.3.2 still declares Pi's schema library as a private runtime.
    substituteInPlace node_modules/pi-scheduler/package.json \
      --replace-fail '"dependencies": {' '"peerDependencies": { "typebox": "*" }, "dependencies": {' \
      --replace-fail '"@sinclair/typebox": "^0.34.48",' ""
    substituteInPlace node_modules/pi-scheduler/src/tools.ts \
      --replace-fail '"@sinclair/typebox"' '"typebox"'
    mkdir -p "$out"
    cp -r node_modules "$out/"
    runHook postInstall
  '';
}
