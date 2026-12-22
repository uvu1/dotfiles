{ config, lib, pkgs, unstable, wsl, devOp, ... }:
let
  # Codex の WakaTime プラグインは PATH を見ず ~/.wakatime の固定名を使い、
  # --version が GitHub の最新版と違うと上書きダウンロードする。<local-build> を
  # 返すと更新確認を省くので、flake.lock で固定した版をそのまま使わせる。
  wakatimeCliLink = pkgs.writeShellScript "wakatime-cli" ''
    if [ "$#" -eq 1 ] && [ "$1" = --version ]; then
      echo '<local-build>'
      exit 0
    fi
    exec ${unstable.wakatime-cli}/bin/wakatime-cli "$@"
  '';
  # Pi には計測部分のみを配布し、CLI の自動取得処理を Nix の固定パスに置き換える。
  piWakatime = pkgs.runCommand "pi-wakatime-1.1.3" {
    src = pkgs.fetchurl {
      url = "https://registry.npmjs.org/pi-wakatime/-/pi-wakatime-1.1.3.tgz";
      hash = "sha512-oFIyqPZ53UR9NypG8/odpsY27HyTJC0Xu5WDMNm4MBpsHggIn9ssg1S1fPYFPXBXLw1eqNLxBGMW5k+0cRdDpQ==";
    };
  } ''
    mkdir -p "$out"
    tar -xzf "$src" -C "$out" --strip-components=2 package/src
    tar -xzf "$src" -C "$out" --strip-components=1 package/LICENSE
    # Nix store からは mise 配下の package.json を解決できない。
    substituteInPlace "$out/index.ts" --replace-fail \
      "const piVersion = getPackageVersion('@earendil-works/pi-coding-agent');" \
      "const piVersion = require('@earendil-works/pi-coding-agent').VERSION;"
    cat > "$out/dependencies.ts" <<'EOF'
    export class Dependencies {
      getCliLocation() { return "${unstable.wakatime-cli}/bin/wakatime-cli"; }
      async checkAndInstallCli() { return this.getCliLocation(); }
    }
    EOF
  '';
  # WakaTime の API キーを 1Password から読む vault_cmd。wakatime-cli は vault_cmd を
  # 2 秒で打ち切るが、WSL の op.exe read は約 3 秒かかり、Windows 版 op はキャッシュも
  # 持たない。取得したキーを権限 600 で保存して返し、未取得なら切り離したプロセスで
  # op を待って保存する（その回は失敗し、次回から通る）。キーを替えたらキャッシュを消す。
  wakatimeApiKey = pkgs.writeShellScript "wakatime-api-key" ''
    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.findutils ]}:$PATH
    cache="''${XDG_CACHE_HOME:-$HOME/.cache}/wakatime/api_key"
    if [ -s "$cache" ]; then
      exec cat "$cache"
    fi
    umask 077
    mkdir -p "''${cache%/*}"
    # 同時に呼ばれても op は 1 回だけ動かす。中断で残ったロックは 1 分で捨てる。
    lock="$cache.lock"
    find "$lock" -maxdepth 0 -mmin +1 -exec rmdir {} + 2>/dev/null
    mkdir "$lock" 2>/dev/null || exit 1
    nohup sh -c '
      "$1" read ${lib.optionalString (devOp == null) "--account PQALIUYA7BCFTBUHNZG2INYVYM"} op://dev-apikeys/Wakatime/credential >"$2.tmp" &&
        mv "$2.tmp" "$2"
      rm -f "$2.tmp"
      rmdir "$3"
    ' sh ${if devOp != null then devOp else if wsl then "${config.home.homeDirectory}/.local/bin/op.exe" else "${unstable._1password-cli}/bin/op"} "$cache" "$lock" >/dev/null 2>&1 &
    exit 1
  '';
in
{
  home.packages = [ unstable.wakatime-cli ] ++ lib.optional (!wsl) unstable._1password-cli;
  home.file = {
    ".pi/agent/extensions/pi-wakatime".source = piWakatime;
    ".wakatime/wakatime-cli-${pkgs.stdenv.hostPlatform.go.GOOS}-${pkgs.stdenv.hostPlatform.go.GOARCH}".source = wakatimeCliLink;
    ".wakatime.cfg".text = ''
      [settings]
      api_key_vault_cmd = ${wakatimeApiKey}
    '';
  };
}
