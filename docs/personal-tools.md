# 個人環境のツール設定

## Pi / Claude Code

個人環境の Home Manager が `nix/tools/ai/` と `nix/tools/pi/` を配布します。仕事用 Mac にはこれらの CLI・設定・連携フックを配布しません。Herdr は独立して使えます。認証・履歴・セッション・生成メモリは各端末で管理します。

Pi の既定モデル・思考レベル・テレメトリと拡張一覧は activation で `~/.pi/agent/settings.json` にマージします。独自の設定と追加パッケージは保持します。`nix/tools/pi/extensions/` はフッター・`/fast`・Herdr・プロバイダー別プロンプト、`package.json` は npm 拡張の管理元です。Pi の `/login`、Spotify と Vibe の認証は端末ごとに行います。既存の同名拡張は `~/.pi/agent/extensions/` の外に退避してから初回適用してください。

Pi と npm 拡張は `make upgrade pi` で更新します。依存を手動で変更する場合は `nix/tools/pi/` で `package.json` を編集し、`npm install --package-lock-only --legacy-peer-deps --ignore-scripts` を実行します。ロックの取得 URL は公開 npm レジストリに揃え、`packages.nix` の `npmDepsHash` を更新します。更新時には `pi-subs-usage` の週次残量表示、FreeHand・LSP のパッチ、Auto Mode の API 互換性を確認します。拡張パッケージのビルド時に `tests/test_pi_automode.mjs` が隔離した HOME で Pi のローダーと承認フックを検証します。

FreeHand は既定で有効です。`/freehand off` で通常のプロンプトに戻せます。履歴を整理してもプロジェクト指示は保持され、ツールの公開状態は Pi と各拡張が管理します。`lsp_enable` または対応ファイルの編集で LSP・AST を有効化します。

Auto Mode は `nix/tools/pi/automode/` で管理し、上流のコマンド解析・決定的な拒否・分類器を使います。上流の切替コマンドとローカルの許可設定は使いません。分類には FreeHand の編集前の Pi 履歴（分類器の長さ制限あり）と `openai-codex/gpt-6-luna` を使います。明示許可以外は分類し、要確認ならその前に人間の承認も必要です。分類不能時の代替承認は対話時のみです。子にも必須拡張として登録し、非対話では承認を要求する操作を拒否します。実環境への反映は本人が行ってください。

これは OS サンドボックスではありません。任意のプログラム・Git フック・言語サーバー内部の副作用、別プロセスによるファイル変更、ツール呼び出しを経由しない操作は完全には制御できません。信頼できないコードは隔離環境で扱ってください。

共通スキルは `nix/tools/ai/skills/common/` から Pi 用の `~/.agents/skills/` と Claude Code 用の `~/.claude/skills/` に配布します。

Claude Code のユーザー単位の MCP 設定は認証状態を含む `~/.claude.json` に保存されるため、このファイルは管理しません。プロジェクトで共有する MCP は各プロジェクトの `.mcp.json` で管理します。

AI設定を変更した後は次を実行します。

```sh
tests/check-ai-config.sh
```

## Takumi Guard

[Takumi Guard](https://shisho.dev/docs/ja/t/guard/)はnpm、PyPI、RubyGems、Goの
registryを仲介して悪性packageのinstallをblockするsecurity proxyです。個人 Mac、WSL、`home-dev` では
`nix/tools/takumi-guard/sync-takumi-guard.sh`が唯一の供給元で、Home Manager の activation から
毎回再適用されます。

適用先は次のとおりです。いずれも各tool公式の方法で書き込み、他の設定keyは壊しません。

- npm / pnpm / yarn v1: `~/.npmrc`の`registry`と`//npm.flatt.tech/:_authToken`
- RubyGems: `~/.bundle/config`の`mirror.https://rubygems.org`（`Gemfile`の変更は不要）
- Go: `go env -w`による`GOPROXY`と、`~/.netrc`の`machine golang.flatt.tech`
- PyPI: pipの`index-url`と、uvの`[[index]]`（どちらも先頭のmarker行で所有を示し、
  markerの無い既存fileは上書きせず中止する）

これらのfileはすべてtokenを含むため、端末ローカルに留めrepositoryでは追跡しません。
mise dotfilesにも載せません。

WakaTime (`Wakatime/credential`) と Takumi Guard は `dev-apikeys` を共用します。
Mac・NixOS-WSL はデスクトップ連携、home-dev は同 Vault の読み取り専用 Service Account を使います。
VM では `~/.config/op/dev-apikeys.token` にトークンのみを保存（所有者のみ読み書き、0600）してから Home Manager を switch します。未配置時は対話ログインしません。

tokenは`TAKUMI_GUARD_TOKEN`、無ければ1Password CLIの`op read`で
`op://dev-apikeys/Takumi Guard/credential`から取得します。WSLでは`op` aliasと同じく
Windows側のCLIを使います。どちらからも取得できない場合は、未設定の対象だけ匿名
（token無し）で有効化して終了します。1Password未sign inの端末で`make update`を
止めず、blockだけは必ず効く状態にするためです。既にtoken付きで設定済みの対象は、
その回では変更しません。

tokenの取得は一度だけ手で行います。利用規約とprivacy policyに同意のうえ、

```sh
curl -X POST https://npm.flatt.tech/api/v1/tokens \
  -H 'Content-Type: application/json' \
  -d '{"email": "<アドレス>", "language": "ja"}'
```

を実行し、welcome mailに届く`tg_anon_...`を1Passwordの`dev-apikeys`金庫にitem名
`Takumi Guard`で保存します。1つのtokenでnpm / PyPI / RubyGems / Go共通に使えます。

手で確認・適用する場合は次を実行します。

```sh
bash nix/tools/takumi-guard/sync-takumi-guard.sh --dry-run
bash nix/tools/takumi-guard/sync-takumi-guard.sh
```

注意点があります。

- npm 11.15.0以降は、設定中に追加・更新された`package-lock.json`のentryに
  `npm.flatt.tech`が記録されます。team共有のrepositoryでは、project側の`.npmrc`に
  `registry=https://registry.npmjs.org/`を置いて打ち消すか、その差分をcommitしない
  運用が必要です。pnpmはlock fileにregistry URLを記録しません。
- `GOPROXY`に`,direct`のfallbackは付けません（block対象がVCS経由で迂回されうるため
  公式が禁じています）。社内のprivate moduleがある場合は`go env -w GOPRIVATE=...`を
  別途設定します。
- 取得先に到達できないとinstallは完了しません。公式registryへの自動fallbackはありません。
- macOSのpipは`~/Library/Application Support/pip`が存在するとそちらを優先するため、
  scriptはdirectoryの有無を見て書き込み先を選びます。
- yarn berryの`.yarnrc.yml`はproject単位のため、global適用の対象外です。

動作確認は公式のtest packageで行います。いずれも403で失敗すれば有効です。

```sh
cd $(mktemp -d) && npm install @panda-guard/test-malicious
cd $(mktemp -d) && go mod init verify-takumi-guard && go get github.com/flatt-security/hola-takumi-go@v0.1.0
cd $(mktemp -d) && printf 'source "https://rubygems.org"\ngem "hola-takumi", "0.1.0"\n' > Gemfile && bundle install
```

## Neovim から SSH 先を編集

現行の接続方法と SSH 先の準備は [標準 SSH 開発手順](nvim-remote-dev.md) を参照してください。
通常の操作・設計と検証は [Neovim 運用ノート](agents/nvim.md)、
Herdr での Pi・Claude Code との連携は [AI 連携手順](nvim-ai-integration.md) を参照してください。
