{ pkgs, lib }:
let
  wine = pkgs.wineWow64Packages.staging;
  client = import ./package.nix { inherit pkgs wine; };
  # Wine can resolve the variable TTC's Thin face for kanji. Expose only
  # static Japanese faces in this prefix, without changing desktop fonts.
  weights = {
    Regular = "sha256-aKP8mIALKiezcfL7eZkdrzYzvYkwnU/6ppRv1YfzdbU=";
    Medium = "sha256-3VI+WA40E8SAstcBv2TlNMIPhBnjz7akTCvc2NKmwFI=";
    Bold = "sha256-5T3LDcspIuRdAarh69LzgruB1CKbGLa4g70XBnivH3Y=";
  };
  font = weight: hash: pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/notofonts/noto-cjk/Sans2.004/Sans/OTF/Japanese/NotoSansCJKjp-${weight}.otf";
    inherit hash;
  };
  japanese = pkgs.runCommand "spark-japanese-fonts" { } ''
    mkdir -p "$out"
    ${lib.concatStringsSep "\n" (lib.mapAttrsToList (weight: hash:
      "ln -s ${font weight hash} $out/NotoSansCJKjp-${weight}.otf"
    ) weights)}
  '';
  fonts = pkgs.writeText "spark-fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <include>/etc/fonts/fonts.conf</include>
      <reset-dirs/>
      <dir>${japanese}</dir>
      ${lib.concatMapStringsSep "\n" (p: "<dir>${p}/share/fonts</dir>") (with pkgs; [
        inter liberation_ttf noto-fonts noto-fonts-color-emoji dejavu_fonts jetbrains-mono
      ])}
    </fontconfig>
  '';
  launcher = pkgs.writeShellApplication {
    name = "spark-mail";
    runtimeInputs = [ wine pkgs.coreutils pkgs.util-linux ];
    runtimeEnv = {
      FONTCONFIG_FILE = fonts;
      SPARK_JP_FONTS = japanese;
      SPARK_APP = "${client}/app";
    };
    text = builtins.readFile ./launch.sh;
  };
in
{ inherit client launcher; }
