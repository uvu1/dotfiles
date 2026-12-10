# dotfiles

macOS、Arch WSL、Ubuntu ホスト `pve-dev` の開発環境を Nix、Home Manager、nix-darwin で管理します。
設定の正本はこのリポジトリの `master` です。ネイティブ Arch は管理しません。
Windows には WezTerm の設定と背景画像だけを WSL から配布します。

## 構成

- `flake.nix`: macOS の nix-darwin、Arch WSL と `pve-dev` の Home Manager standalone、mise 用 nixpkgs-unstable の固定
- `nix/profiles/`: 4環境の入口（darwin-work、darwin-personal、wsl、vm）
- `nix/common/`: 共通の Home Manager・開発ツール・macOS 設定
- `nix/tools/<tool>/`: ツールの Nix 定義、Lua・シェル実装、素材
- `nix/lib/`: 複数の環境で使うファイル配置処理
- `mise/mise.toml`: dotflow の初回導入
- `bootstrap/`: 旧 mise リンクの初回移行と WSL の初期設定
- `tests/`: 生成した設定とツールの動作検証
- `docs/`: 運用手順とコンポーネントの注意点

Home Manager がユーザー設定を配布します。macOS は nix-darwin から Home Manager を適用し、WSL は Windows 用 WezTerm の Lua と画像を Windows のホームにもコピーします。mise はプロジェクトのランタイム切り替えと vendor CLI の導入・更新を担当します。

### 設定を編集する場所

| 対象 | 正本 |
|---|---|
| Neovim | `nix/tools/neovim/default.nix`、プラグイン固定は `nix/tools/neovim/plugins.json`。動作やコールバックは既存の Lua を使用 |
| WezTerm・Karabiner・herdr | `nix/tools/{wezterm,karabiner,herdr}/default.nix`。WezTerm と herdr の共通プレフィックスは `nix/tools/herdr/prefix.nix` |
| シェル・tmux・mise・プロンプト | `nix/tools/{shell,tmux,mise,starship}/default.nix` |
| Git・個人 SSH | `nix/tools/git/default.nix`、`nix/tools/ssh/default.nix` |
| AI クライアント | `nix/tools/ai/default.nix` と同ディレクトリのアプリ別設定。レジストリのトークン反映は activation 時に端末で行う |

### 環境別のツール棚卸し

| 用途 | 個人 WSL | 個人 Mac | 仕事 Mac | 開発 VM |
|---|:---:|:---:|:---:|:---:|
| シェル・Git・検索 CLI・ccstatusline・direnv | ✓ | ✓ | ✓ | ✓ |
| Neovim・LSP・リンタ・フォーマッタ・ランタイム | ✓ | ✓ | ✓ | ✓ |
| Podman・docker-compose | ✓ | ✓ | ✓ | ✓ |
| gcc・wl-clipboard・passt・Podman ソケット | ✓ | | | ✓ |
| WakaTime | ✓ | ✓ | | ✓ |
| 1Password CLI | Windows の op.exe | ✓ | | ✓ |
| YubiKey Manager | | ✓ | ✓ | ✓ |
| Discord Rich Presence | Windows IPC 中継 | ✓ | | |
| Windows コマンド・SSH agent ブリッジ | ✓ | | | |
| Herdr クライアント用 URL 表示コマンド | | | | ✓ |
| Karabiner・WezTerm・Zen・JetBrains Mono Nerd Font | | ✓ | ✓ | |
| 個人 Mac の追加 cask・AeroSpace | | ✓ | | |

共通 CLI は [home.nix](nix/common/home.nix)、各言語のパッケージ名は [development.nix](nix/common/development.nix)、個人 Mac の追加アプリは [darwin-personal.nix](nix/profiles/darwin-personal.nix) で確認できます。WSL では Windows 側で用意した WezTerm に設定を配布します。

### nix と mise の責務

グローバル CLI は `nix/common/home.nix`、エディタと言語ツールは `nix/common/development.nix`、Podman は `nix/tools/containers/default.nix` で宣言します。言語サーバ、リンタ、
フォーマッタ、日常CLI、そしてプロジェクト外のファイル向けフォールバックランタイム
（node / python / go / ruby / rust）がここに入り、`flake.lock` で固定されます。

miseが担うのは次の2つだけです。

1. **プロジェクト単位のバージョン切り替え。** 各プロジェクトの `mise.toml` や
   `.node-version` / `.ruby-version` / `Gemfile` が唯一の宣言元で、そのディレクトリ
   以下でだけ nix のフォールバックより前に出ます。
   gem製のLSPはインタプリタがビルド時のrubyに固定されるため、Gemfileが別のrubyを
   pinしているプロジェクトでは `mise.local.toml` に `gem:ruby-lsp` を宣言します
   （詳細と症状は [Neovim 運用ノート](docs/agents/nvim.md)）。
2. **vendor CLI。** Claude、Codex、herdr、agent-browser、OpenCode は mise で管理します。
   提供元の出荷に追従するため基本は `latest`、OpenCode はメジャー版 `2` を指定しています。

sheldonはmiseを `mise activate zsh`（PATH activation）で有効化します。`--shims` は
版が未解決のときPATHの後方へフォールスルーせず `No version is set for shim: <tool>`
で停止するため、フォールバックをnixに置く構成と両立しません。

同じツールを Nix モジュール とグローバルのmise toolsetの両方に宣言してはいけません。
miseはinstallディレクトリをNix profileより前に置くので、mise側が黙って勝ちます。

Neovim のツール解決・Ruby の注意点・検証手順は
[運用ノート](docs/agents/nvim.md) にまとめています。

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

## Codex / Claude Code

Home Manager の `nix/tools/ai/default.nix` が管理するファイルを環境別に選びます。個人用の指示・skills・Claude 設定は個人環境に配置します。仕事用では表示と herdr のフックを既存設定にマージし、コマンド許可・モデル・プロジェクトの信頼設定は端末側に残します。実行時の認証・履歴・セッション・生成メモリは各端末で管理します。

CodexのMCP tokenはconfigへ直接書かず環境変数から渡します。Claude Codeのuser scope
MCPは認証状態を含む`~/.claude.json`へ保存されるため、このfile自体は管理しません。
project共有MCPは各projectの`.mcp.json`で管理します。

Codexの`config.toml`はproject trustなどの端末固有状態も保持するため、file全体を
symlinkしません。`nix/tools/ai/sync-ai-config.py`が`nix/tools/ai/codex.nix` の
既定値だけをmarker付きblockとして同期し、その他の設定は保持します。この同期は
Home Manager の activation で実行します。
同期はNixで供給するPythonの標準TOML parserで検証し、marker内に混在した端末固有設定も
保持します。管理対象外の値が変わる場合は書き込みを中止します。
`python3 nix/tools/ai/sync-ai-config.py --dry-run`で、変更せずに同期可否を確認できます。

Codex の個別操作許可（`~/.codex/rules/`）は端末ローカルで管理し、共通配布しません。

AI設定を変更した後は次を実行します。

```sh
tests/check-ai-config.sh
```

## Takumi Guard

[Takumi Guard](https://shisho.dev/docs/ja/t/guard/)はnpm、PyPI、RubyGems、Goの
registryを仲介して悪性packageのinstallをblockするsecurity proxyです。個人 Mac と WSL では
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

tokenは`TAKUMI_GUARD_TOKEN`、無ければ1Password CLIの`op read`で
`op://Private/Takumi Guard/credential`から取得します。WSLでは`op` aliasと同じく
Windows側のCLIを使います。どちらからも取得できない場合は、未設定の対象だけ匿名
（token無し）で有効化して終了します。1Password未sign inの端末で`dotflow update`を
止めず、blockだけは必ず効く状態にするためです。既にtoken付きで設定済みの対象は、
その回では変更しません。

tokenの取得は一度だけ手で行います。利用規約とprivacy policyに同意のうえ、

```sh
curl -X POST https://npm.flatt.tech/api/v1/tokens \
  -H 'Content-Type: application/json' \
  -d '{"email": "<アドレス>", "language": "ja"}'
```

を実行し、welcome mailに届く`tg_anon_...`を1Passwordの`Private`金庫にitem名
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

## dotflow

[dotflow](https://github.com/uvu1/dotflow) は WSL と macOS の更新・編集
インターフェースです。このリポジトリでは GitHub release の `0.2.0` に固定しており、
`latest` へ自動追従しません。crates.io への公開は release asset の利用とは別の手動作業で、
このリポジトリの導入・更新手順には含みません。

日常の更新は任意のディレクトリから次を実行します。

```sh
dotflow update
```

`dotflow update` はリポジトリ、branch、origin、tracked/untracked を含む clean な
worktree を検証してから `origin/master` へ fast-forwardし、選択したOS profileの
Nix の switch で設定を配布し、mise の tool install を実行します。
commit、push、stash、reset、rebase、ファイル削除は行わず、dirty treeではpull前に
停止します。実行予定を変更やnetwork accessなしで確認するには
`dotflow update --dry-run` を使います。

ツール・設定は `nix/` 以下の宣言を編集し、dotflow の更新時に Home Manager の世代へ反映します。リポジトリの登録には `dotflow init`、構成の診断には `dotflow doctor`、更新予定の確認には `dotflow update --dry-run` を使います。

### 旧 mise 配布からの初回切り替え

既存環境では、新しい世代のビルド後、初回の switch より前に以下を実行します。対象をまずプレビューします。次に同じ対象を端末の `~/.local/state/dotfiles/mise-backup-*` に退避します。個人用の旧 `~/.gitconfig` は、指定した世代と設定値がすべて一致するときだけ退避します。職場の Git/SSH 設定やローカルの上書きは保持します。旧環境へ戻す場合は旧リビジョンの配置を復元してから、退避したリンクを元の相対位置へ戻します。リンク先が消えた端末でもプレビューと退避が可能です。

```sh
# WSL の例。VM は `dev@pve-dev` を指定する。
generation=$(nix build --no-link --print-out-paths '.#homeConfigurations."uvu1@arch-wsl".activationPackage')
python3 bootstrap/migrate-mise-links.py --generation "$generation"
python3 bootstrap/migrate-mise-links.py --generation "$generation" --apply
```

macOS のビルド属性は個人用が `.#darwinConfigurations.uvu1-mac.config.home-manager.users.uvu1.home.activationPackage`、仕事用が `.#darwinConfigurations.work-mac.config.home-manager.users.user.home.activationPackage` です。

zsh は mise activation 直後に `shell-init` を読み込みます。更新コマンドは
`dotflow update` に統一しています。

初回導入では、下記の OS 別手順で Nix と dotfiles を配置した後、clone した
リポジトリで base config を trust し、固定版の dotflow を登録します。

```sh
export MISE_EXPERIMENTAL=1
mise -C mise trust mise.toml
mise -C mise install github:uvu1/dotflow
mise -C mise x github:uvu1/dotflow@0.2.0 -- dotflow init "$PWD"
dotflow doctor
dotflow update --dry-run
```

既に `~/dotfiles` が既定pathならlocator登録は必須ではありません。`init` は既存cloneを
登録するだけで、cloneやGit初期化は行いません。既存の設定と競合した場合は強制上書きせず、
内容を確認してから適用します。

## 前提

- 個人 Mac と Windows に 1Password があり、SSH signing が有効であること
- WSL から
  `/mnt/c/Users/uvu1/AppData/Local/Microsoft/WindowsApps/op-ssh-sign-wsl.exe`
  を実行できること
- Windows では OpenSSH Client と WezTerm Nightly を別途導入すること

## macOS

| 構成 | ローカルユーザー | 用途別モジュール |
|---|---|---|
| `uvu1-mac` | `uvu1` | 共通開発環境、個人アプリ、AeroSpace、WakaTime、Discord、個人 SSH |
| `work-mac` | `user` | 共通開発環境、ykman、Karabiner-Elements、WezTerm nightly、Zen Twilight |

両方に JetBrains Mono Nerd Font、Touch ID sudo、Finder の隠しファイル表示、英語・日本語の優先順を設定します。仕事用は Git の本人情報・署名と SSH を職場側で管理します。AI CLI は共有し、仕事用には表示と herdr フックだけを同期します。

### 仕事用 Mac

初回は `user` でログインし、リポジトリのルートから次を実行します。

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run nix-darwin/nix-darwin-26.05#darwin-rebuild -- switch --flake .#work-mac
export MISE_EXPERIMENTAL=1
mise -C mise trust mise.toml
mise -C mise install github:uvu1/dotflow
mise -C mise x github:uvu1/dotflow@0.2.0 -- dotflow init "$PWD"
mise -C mise x github:uvu1/dotflow@0.2.0 -- dotflow --profile macos-work update --dry-run
mise -C mise x github:uvu1/dotflow@0.2.0 -- dotflow --profile macos-work update
```

Home Manager が選択した用途を `~/.config/dotfiles/mac-profile` に保存します。次の zsh からは両方の Mac で `dotflow update` が対応する構成を選びます。シェル統合を使わない場合は `--profile macos-work`（個人は `--profile macos`）を指定します。既存の個人 Mac を移行する最初の更新も `command dotflow --profile macos update` で実行します。

### 個人 Mac

Nix を導入し、Command Line Tools の Git、または Nix の Git でこの
リポジトリを clone します。リポジトリルートで次を実行します。

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run nix-darwin/nix-darwin-26.05#darwin-rebuild -- switch --flake .#uvu1-mac
mise -C mise install
```

二回目以降の Nix 適用は次のとおりです。

```sh
sudo darwin-rebuild switch --flake .#uvu1-mac
```

この適用では `nix-homebrew` が Apple Silicon 用 Homebrew を `/opt/homebrew` に導入し、
1Password、Adobe Creative Cloud、Discord Canary、Hidden Bar、Karabiner、Office、Obsidian、
Raycast、Scroll Reverser、Slack、Spark、Spotify、WezTerm Nightly、Zen Twilight、Zoom を
Homebrew Cask で導入・更新します。宣言から外したアプリや宣言にない package は削除しません。
アプリの認証・ライセンス登録と macOS の権限許可は、初回起動後に行います。

## WSL Arch

Windows 側で公式 distro 一覧に `ArchLinux` があることを確認して導入します。

```powershell
wsl --list --online
wsl --install -d ArchLinux
```

root 初期セッションでユーザーと最小依存を作成します。

```sh
useradd -m -G wheel -s /bin/bash uvu1
passwd uvu1
pacman -Syu --needed sudo git curl ca-certificates
```

`/etc/sudoers` の `%wheel ALL=(ALL:ALL) ALL` を有効化し、このリポジトリを
`uvu1` 所有の `~/dotfiles` へ clone します。その後、次を実行します。

```sh
git clone https://github.com/uvu1/dotfiles ~/dotfiles
cd ~/dotfiles
sudo install -m 0644 bootstrap/wsl/wsl.conf /etc/wsl.conf
sudo install -Dm 0644 bootstrap/wsl/WSLInterop.conf /etc/binfmt.d/WSLInterop.conf
```

Windows 側で distro 名を確認し、利用可能なら既定ユーザーも明示します。

```powershell
wsl -l -v
wsl --manage ArchLinux --set-default-user uvu1
wsl --shutdown
```

WSL を再起動したら systemd を確認します。Nix が未導入の場合のみ、`uvu1`
ユーザーで multi-user インストールを実行します。

```sh
systemctl is-system-running
test -e /proc/sys/fs/binfmt_misc/WSLInterop
(cd /mnt/c && /mnt/c/Windows/System32/cmd.exe /d /c echo WSL-interop-ok)
curl --proto '=https' --tlsv1.2 -L https://nixos.org/nix/install |
  sh -s -- --daemon
```

`cmd.exe` が `Exec format error` になり、`WSLInterop` が存在しない既存環境では、
bootstrap設定を配置して `systemd-binfmt` を再起動します。WSL全体のshutdownは
不要です。

```sh
cd ~/dotfiles
sudo install -m 0644 bootstrap/wsl/wsl.conf /etc/wsl.conf
sudo install -Dm 0644 bootstrap/wsl/WSLInterop.conf /etc/binfmt.d/WSLInterop.conf
sudo systemctl restart systemd-binfmt.service
(cd /mnt/c && /mnt/c/Windows/System32/cmd.exe /d /c echo WSL-interop-ok)
```

新しいシェルを開くか、次のコマンドで Nix を読み込みます。`nix-command` と
`flakes` は Home Manager が内部で実行する Nix にも適用されるよう、ユーザー設定へ
恒久的に追加します。

```sh
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
mkdir -p ~/.config/nix
grep -qxF 'extra-experimental-features = nix-command flakes' ~/.config/nix/nix.conf 2>/dev/null || \
  echo 'extra-experimental-features = nix-command flakes' >> ~/.config/nix/nix.conf
nix --version
systemctl is-active nix-daemon.socket
```

その後、リポジトリルートで次を実行します。

```sh
nix run home-manager/release-26.05 -- switch --flake .#uvu1@arch-wsl
mise --version
grep -qxF /home/uvu1/.nix-profile/bin/zsh /etc/shells || \
  echo /home/uvu1/.nix-profile/bin/zsh | sudo tee -a /etc/shells
chsh -s /home/uvu1/.nix-profile/bin/zsh uvu1
getent passwd uvu1
mise -C mise install
```

`mise --version` は `2026.6.14` 以上を返す必要があります。通常の nixpkgs 26.05 に
含まれる古い mise ではなく、`flake.lock` で固定した nixpkgs-unstable 版を
macOS/WSL 共通で利用します。

blink.cmp の Rust ライブラリ、codediff のネイティブライブラリ、Treesitter パーサーは Nix がビルドします。プラグインのバージョンと内容ハッシュは `nix/tools/neovim/plugins.json` に固定します。

YubiKey は Windows 側で管理します。以前に `wsl-ykman-setup` を実行した端末では、
旧サービスと udev ルールが WSL の `/etc` に残ります。移行時に
`sudo systemctl disable --now wsl-ykman-pcscd.service` を実行し、旧セットアップが配置した
`/etc/systemd/system/wsl-ykman-pcscd.service` と `/etc/udev/rules.d/70-wsl-ykman.rules`
を取り除いてから、`sudo systemctl daemon-reload` と `sudo udevadm control --reload-rules` で反映します。

### WSL の更新

初回切り替え後は、どのディレクトリからでも次の一コマンドで更新できます。

```sh
dotflow update
```

WSL profile は Home Manager を適用し、Windows の WezTerm、AI 設定、Takumi Guard も更新します。

## Ubuntu (`pve-dev`)

`dev@pve-dev` は x86_64 Linux の `dev` ユーザー (`/home/dev`) 向けの Home Manager プロファイルです。
Nix と Home Manager が導入済みの状態で、リポジトリルートから適用します。

```sh
NIX_CONFIG='extra-experimental-features = nix-command flakes' \
  home-manager switch --flake '.#dev@pve-dev'
```

適用した世代は `home-manager generations` で確認できます。

## Neovim から SSH 先を編集

現行の接続方法と SSH 先の準備は [標準 SSH 開発手順](docs/nvim-remote-dev.md) を参照してください。
通常の操作・設計と検証は [Neovim 運用ノート](docs/agents/nvim.md)、
herdr の Claude との接続は [AI 連携手順](docs/nvim-ai-integration.md) を参照してください。

## Windows の WezTerm

Windows 側に [WezTerm Nightly](https://wezterm.org/install/windows.html) を導入します。
同じ Nix 宣言から生成する Lua 設定と共通の背景画像を WSL から `%USERPROFILE%/.config/wezterm/` にコピーします。

WSL の `home-manager switch` が生成済みの設定をコピーします。`nix/tools/wezterm/default.nix` は環境ごとにフォントと起動コマンドを選び、Lua コールバックと画像は Windows から読める相対パスで参照します。

WezTerm は macOS ではローカルの zsh、Windows では `wsl.exe` 経由で WSL 内の zsh を起動します。
WezTerm のタブは Ctrl+B を押してから、t で開き、w で閉じ、1〜9 で切り替えます。
`herdr --remote <接続先>` でリモートの Herdr に接続し、Ctrl+1〜9 で Herdr のタブを切り替えます。
Windows 側に以前の `%USERPROFILE%/.wezterm.lua` がある場合は、移行前にどの設定を読み込むか確認してください。
配布を終了した既存設定やインストール済みアプリは自動削除しません。

## 検証

```sh
nix flake check --no-build --all-systems
nix build --no-link --dry-run '.#darwinConfigurations."uvu1-mac".config.home-manager.users.uvu1.home.path'
export MISE_EXPERIMENTAL=1
dotflow doctor
generation=$(nix build --no-link --print-out-paths '.#homeConfigurations."uvu1@arch-wsl".activationPackage')
tests/check-ai-config.sh "$generation/home-files"
NVIM_TEST_BIN="$generation/home-path/bin/nvim" NVIM_TEST_CONFIG="$generation/home-files/.config/nvim" python3 tests/test_nvim_config.py
python3 tests/test_migrate_mise_links.py
```

`--dry-run` はビルド予定だけを確認します。対応する macOS 環境では `--dry-run` を外して
profile をビルドし、実際のファイル名衝突も検証してください。実機への適用は行いません。
