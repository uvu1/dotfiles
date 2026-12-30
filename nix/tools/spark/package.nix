{ pkgs, wine }:
let
  version = "3.34.0.142144";
  installer = pkgs.fetchurl {
    url = "https://downloads.sparkmailapp.com/Spark3/win/dist/${version}/Spark.exe";
    hash = "sha256-L39GJ6i/kXHAaRYOSqnIRnQ4JdNAKI7Cg8iTD03typQ=";
  };
  rev = "23361ff9a2e20e1b8415725ff4d4611728110eaa";
  compatibility = pkgs.fetchurl {
    url = "https://codeload.github.com/kyryl-bogach/spark-mail-linux/tar.gz/${rev}";
    hash = "sha256-+dpo+3LFSIxfq83OgUiC8ce2ctsQsslUJp2ljtLjigc=";
  };
in
pkgs.runCommand "spark-mail-${version}" {
  nativeBuildInputs = [ pkgs._7zz pkgs.icoutils pkgs.python3 ];
  meta.platforms = [ "x86_64-linux" ];
  meta.license = pkgs.lib.licenses.unfree;
} ''
  7zz e ${installer} '$PLUGINSDIR/app-64.7z' >/dev/null
  7zz x app-64.7z -oapp >/dev/null
  tar -xzf ${compatibility} --strip-components=1 spark-mail-linux-${rev}/shims

  # Only build the two Wine compatibility DLLs. Do not repack the signed EXE.
  ${pkgs.llvmPackages.clang-unwrapped}/bin/clang --target=x86_64-w64-windows-gnu \
    -c -O2 -ffreestanding shims/profile-shim.c shims/adapter-shim.c
  link=${pkgs.llvmPackages.lld}/bin/lld-link
  "$link" /dll /noentry /def:shims/profile-shim.def /out:app/sprkenv.dll /implib:env.lib \
    profile-shim.o ${wine}/lib/wine/x86_64-windows/libkernel32.a
  "$link" /dll /entry:DllMainCRTStartup /out:app/sprkiphl.dll /implib:ip.lib adapter-shim.o
  export SPARK_ROOT=$PWD
  python3 -I shims/patch-foundation.py
  python3 -I shims/patch-iphlpapi.py
  python3 -I ${./titlebar.py} app/resources/app.asar

  mkdir -p "$out"
  wrestool -x -t14 -n1 'app/Spark Desktop.exe' > spark.ico
  icotool -x -w256 -o "$out/spark.png" spark.ico
  mv app "$out/app"
''
