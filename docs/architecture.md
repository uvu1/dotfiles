# 構成とツールの管理

macOS、NixOS-WSL、開発 VM `fy-dev`（flake 名 `home-dev`）、[Plasma デスクトップ](fy-nix-desktop.md) の開発環境を Nix、Home Manager、nix-darwin で管理します。
設定の正本はこのリポジトリの `master` です。ネイティブ Arch は管理しません。
WSL から Windows に WezTerm の設定・背景画像と Discord 中継用の npiperelay を配布します。

## 構成

- `flake.nix`: nix-darwin（Mac）、NixOSの組み立て
- `nix/hosts/fy-nix-desktop/`: OS・KDE 互換設定・物理画面の割り当て
- `nix/hosts/home-dev/`: 開発 VM の OS・既存ディスク構成。仮想マシンの作成自体は管理しない
- `nix/profiles/`: [各環境の入口](setup.md)。機能の選択と環境固有の値を宣言
- `nix/common/`: 共通の Home Manager・開発ツール・macOS 設定
- `nix/tools/<tool>/`: ツールの Nix 定義、Lua・シェル実装、素材
- `nix/lib/`: 複数の環境で使うファイル配置処理
- `Makefile` と `scripts/`: 適用、Git の更新、依存の更新と検証
- `nix/hosts/nixos-wsl/`: NixOS-WSL のホスト設定
- `tests/`: 生成した設定とツールの動作検証
- `docs/`: 運用手順とコンポーネントの注意点

Home Manager がユーザー設定を配布します。macOS は nix-darwin から Home Manager を適用し、WSL は Windows 用 WezTerm の Lua と画像を Windows のホームにもコピーします。mise はプロジェクト単位のツールとランタイムだけを管理します。

各プロファイルは `isPersonal` で個人用・仕事用を指定します。`nix/common/home.nix` が個人用の AI・Pi・WakaTime をまとめて選びます。Git 署名や Takumi Guard は対象プロファイルの `imports`（Mac では `homeModules`）で個別に選びます。OS 判定とは独立です。

### 変更先の決め方

プロファイルを読めば何が有効か、ツールのディレクトリを読めばどう動くかが分かるようにします。
例えば、OBS を使うかどうかはプロファイルの `imports`、録画の起動方法・KWin ショートカット・保存用 Lua は `nix/tools/obs/` で変更します。インストールだけで済むアプリはパッケージ一覧に残します。

画面の接続先は `nix/hosts/fy-nix-desktop/displays.nix` に一度だけ書き、ログイン画面と Home Manager に渡します。ウィンドウ配置は `nix/tools/plasma/login-layout.js`、壁紙の制御は `nix/tools/wallpaper-engine/` が担当します。共通の値を使うためにツールからホストを読み込む必要はありません。

### 設定を編集する場所

| 対象 | 正本 |
|---|---|
| Neovim | `nix/tools/neovim/default.nix`、プラグイン固定は `nix/tools/neovim/plugins.json`。動作やコールバックは既存の Lua を使用 |
| WezTerm・Karabiner・herdr | `nix/tools/{wezterm,karabiner,herdr}/default.nix`。WezTerm と herdr の共通プレフィックスは `nix/tools/herdr/prefix.nix` |
| シェル・tmux・mise・プロンプト | `nix/tools/{shell,tmux,mise,starship}/default.nix` |
| Git・個人 SSH | `nix/tools/git/default.nix`、署名は `nix/tools/git/signing.nix`、SSH は `nix/tools/ssh/default.nix` |
| AI クライアント | `nix/tools/ai/`、`nix/tools/pi/` |
| 1Password・WakaTime・Takumi Guard | `nix/tools/{onepassword,wakatime,takumi-guard}/default.nix`。トークンは端末でのみ読み取る |

## Nix と mise の責務

グローバル CLI は `nix/common/home.nix`、エディタと言語ツールは `nix/common/development.nix`、Podman は `nix/tools/containers/default.nix` で宣言します。言語サーバ、リンタ、
フォーマッタ、日常CLI、そしてプロジェクト外のファイル向けフォールバックランタイム
（node / python / go / ruby / rust）がここに入り、`flake.lock` で固定されます。

mise はプロジェクト単位のバージョン切り替えだけを担当します。各プロジェクトの `mise.toml` や
   `.node-version` / `.ruby-version` / `Gemfile` が唯一の宣言元で、そのディレクトリ
   以下でだけ nix のフォールバックより前に出ます。
   gem製のLSPはインタプリタがビルド時のrubyに固定されるため、Gemfileが別のrubyを
   pinしているプロジェクトでは `mise.local.toml` に `gem:ruby-lsp` を宣言します
   （詳細と症状は [Neovim 運用ノート](agents/nvim.md)）。

個人環境では [Pi 公式 Flake](https://github.com/earendil-works/pi) の `stable` と、`nixpkgs-unstable` の Claude Code を使います。更新にはそれぞれ `make upgrade pi`、`make upgrade nix` を使います。後者は共通の開発ツールにも影響します。

agent-browser は Rust のビルドを避けるため、[公式リリース](https://github.com/vercel-labs/agent-browser/releases) のバイナリを Nix で配布します。`make upgrade ai` は `nix/tools/ai/agent-browser.json` のバージョン、両 OS のバイナリと同じタグのスキル用ソースのハッシュを更新します。

Herdr は全環境で公式 Flake の正式タグを固定し、Home Manager から配布します。`make upgrade herdr` で正式タグとロックを更新し、両パッチの適用可否を確認します。`uvu1@fy-dev` では入力端末に SSH Agent を切り替え、個人 Mac・WSL では Herdr から `dev` への接続中に VM のユーザー所有 TCP ポート（1024 以上）を手元の `127.0.0.1` の同じ番号へ転送します。移行と検証は [Herdr の運用メモ](agents/herdr.md) を参照してください。

sheldonはmiseを `mise activate zsh`（PATH activation）で有効化します。`--shims` は
版が未解決のときPATHの後方へフォールスルーせず `No version is set for shim: <tool>`
で停止するため、フォールバックをnixに置く構成と両立しません。

同じツールを Nix モジュール とグローバルのmise toolsetの両方に宣言してはいけません。
miseはinstallディレクトリをNix profileより前に置くので、mise側が黙って勝ちます。

Neovim のツール解決・Ruby の注意点・検証手順は
[運用ノート](agents/nvim.md) にまとめています。

PostgreSQL 本体と libpq（開発ヘッダー・`pg_config` を含む）はグローバル供給しません。
必要なプロジェクトの Nix devShell 等で宣言します。既存 DB や導入済みパッケージの削除は行いません。

`bun` と `uv` はグローバルtoolsetに含めません。必要なプロジェクトのルートで
それぞれ次を実行し、プロジェクトの `mise.toml` に追加します。

```sh
mise use bun@latest
mise use uv@latest
```

これにより、各toolはそのプロジェクト以下でだけ有効になります。チームで共有しない
個人用設定にする場合は、`mise use --env local bun@latest` または
`mise use --env local uv@latest` を使い、生成される `.mise.local.toml` をGitの
管理対象外にします。グローバル設定から削除しても、miseが既にダウンロードした
インストール実体は自動では削除されませんが、プロジェクト外では有効になりません。
