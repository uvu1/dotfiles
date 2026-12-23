{ rustPlatform, gitMinimal, src }:
let
  manifest = builtins.fromTOML (builtins.readFile "${src}/Cargo.toml");
in
rustPlatform.buildRustPackage {
  pname = "dotflow";
  inherit (manifest.package) version;
  inherit src;
  cargoLock.lockFile = "${src}/Cargo.lock";
  nativeCheckInputs = [ gitMinimal ];
}
