# dotfiles

macOS、Arch WSL、NixOS ホスト `home-dev` の開発環境を Nix、Home Manager、nix-darwin で管理します。
設定の正本はこのリポジトリの `master` です。ネイティブ Arch は管理しません。
WSL から Windows に WezTerm の設定・背景画像と Discord 中継用の npiperelay を配布します。

## 構成

- `flake.nix`: nix-darwin（Mac）、NixOS（`home-dev`）、Home Manager standalone（WSL）の組み立て
- `nix/hosts/home-dev/`: 開発 VM の OS・既存ディスク構成。仮想マシンの作成自体は管理しない
- `nix/profiles/`: 4環境の入口（darwin-personal、darwin-work、wsl、vm）
- `nix/common/`: 共通の Home Manager・開発ツール・macOS 設定
- `nix/tools/<tool>/`: ツールの Nix 定義、Lua・シェル実装、素材
- `nix/lib/`: 複数の環境で使うファイル配置処理
- `Makefile` と `scripts/`: 適用、Git の更新、依存の更新と検証
- `bootstrap/wsl/`: WSL の初期設定
- `tests/`: 生成した設定とツールの動作検証
- `docs/`: 運用手順とコンポーネントの注意点

Home Manager がユーザー設定を配布します。macOS は nix-darwin から Home Manager を適用し、WSL は Windows 用 WezTerm の Lua と画像を Windows のホームにもコピーします。mise はプロジェクト単位のツールとランタイムだけを管理します。

各プロファイルは `isPersonal` で個人用・仕事用を指定します。`nix/common/home.nix` が個人用の AI・Pi・WakaTime をまとめて選びます。Git 署名や Takumi Guard は対象プロファイルの `imports`（Mac では `homeModules`）で個別に選びます。OS 判定とは独立です。

### 設定を編集する場所

| 対象 | 正本 |
|---|---|
| Neovim | `nix/tools/neovim/default.nix`、プラグイン固定は `nix/tools/neovim/plugins.json`。動作やコールバックは既存の Lua を使用 |
| WezTerm・Karabiner・herdr | `nix/tools/{wezterm,karabiner,herdr}/default.nix`。WezTerm と herdr の共通プレフィックスは `nix/tools/herdr/prefix.nix` |
| シェル・tmux・mise・プロンプト | `nix/tools/{shell,tmux,mise,starship}/default.nix` |
| Git・個人 SSH | `nix/tools/git/default.nix`、署名は `nix/tools/git/signing.nix`、SSH は `nix/tools/ssh/default.nix` |
| AI クライアント | `nix/tools/ai/`、`nix/tools/pi/` |
| 1Password・WakaTime・Takumi Guard | `nix/tools/{onepassword,wakatime,takumi-guard}/default.nix`。トークンは端末でのみ読み取る |

### 環境別のツール棚卸し

全環境にシェル・Git・検索 CLI・Herdr・direnv・Neovim・言語ツール・フォールバックランタイム・Podman・docker-compose を配布します。環境ごとの違いは以下のとおりです。

| 用途 | WSL | 個人 Mac | 仕事 Mac | 開発 VM |
|---|:---:|:---:|:---:|:---:|
| Pi・Claude・ccstatusline・agent-browser・Vibe | ✓ | ✓ | | ✓ |
| WakaTime・Takumi Guard | ✓ | ✓ | | ✓ |
| 1Password CLI | Windows の op.exe | ✓ | | ✓ |
| 個人用 Git 署名 | 1Password | 1Password | | ssh-keygen |
| Herdr の追加機能 | ポート転送 | ポート転送 | | Agent 選択 |
| gcc・wl-clipboard・passt・Podman ソケット | ✓ | | | ✓ |
| YubiKey Manager | | ✓ | ✓ | ✓ |
| Discord Rich Presence | Windows IPC 中継 | ✓ | | |
| Windows コマンド・SSH agent ブリッジ | ✓ | | | |
| Herdr クライアント用 URL 表示コマンド | | | | ✓ |
| Lima CLI・Karabiner・WezTerm・Zen・JetBrains Mono Nerd Font | | ✓ | ✓ | |
| 個人 Mac の追加 cask・tailmux | | ✓ | | |

共通 CLI は [home.nix](nix/common/home.nix)、各言語のパッケージ名は [development.nix](nix/common/development.nix)、個人 Mac の追加アプリは [darwin-personal.nix](nix/profiles/darwin-personal.nix) で確認できます。WSL では Windows 側で用意した WezTerm に設定を配布します。

### nix と mise の責務

グローバル CLI は `nix/common/home.nix`、エディタと言語ツールは `nix/common/development.nix`、Podman は `nix/tools/containers/default.nix` で宣言します。言語サーバ、リンタ、
フォーマッタ、日常CLI、そしてプロジェクト外のファイル向けフォールバックランタイム
（node / python / go / ruby / rust）がここに入り、`flake.lock` で固定されます。

mise はプロジェクト単位のバージョン切り替えだけを担当します。各プロジェクトの `mise.toml` や
   `.node-version` / `.ruby-version` / `Gemfile` が唯一の宣言元で、そのディレクトリ
   以下でだけ nix のフォールバックより前に出ます。
   gem製のLSPはインタプリタがビルド時のrubyに固定されるため、Gemfileが別のrubyを
   pinしているプロジェクトでは `mise.local.toml` に `gem:ruby-lsp` を宣言します
   （詳細と症状は [Neovim 運用ノート](docs/agents/nvim.md)）。

個人環境では [Pi 公式 Flake](https://github.com/earendil-works/pi) の `stable` と、`nixpkgs-unstable` の Claude Code を使います。更新にはそれぞれ `make upgrade pi`、`make upgrade nix` を使います。後者は共通の開発ツールにも影響します。

agent-browser は Rust のビルドを避けるため、[公式リリース](https://github.com/vercel-labs/agent-browser/releases) のバイナリを Nix で配布します。`make upgrade ai` は `nix/tools/ai/agent-browser.nix` のバージョン、両 OS のバイナリと同じタグのスキル用ソースのハッシュを更新します。

Herdr は全環境で公式 Flake の正式タグを固定し、Home Manager から配布します。`make upgrade herdr` で正式タグとロックを更新し、両パッチの適用可否を確認します。`uvu1@home-dev` では入力端末に SSH Agent を切り替え、個人 Mac・WSL では Herdr から `dev` への接続中に VM のユーザー所有 TCP ポート（1024 以上）を手元の `127.0.0.1` の同じ番号へ転送します。移行と検証は [Herdr の運用メモ](docs/agents/herdr.md) を参照してください。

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

## Pi / Claude Code

個人環境の Home Manager が `nix/tools/ai/` と `nix/tools/pi/` を配布します。仕事用 Mac にはこれらの CLI・設定・連携フックを配布しません。Herdr は独立して使えます。認証・履歴・セッション・生成メモリは各端末で管理します。

Pi の既定モデル・思考レベル・テレメトリと拡張一覧は activation で `~/.pi/agent/settings.json` にマージします。独自の設定と追加パッケージは保持します。`nix/tools/pi/extensions/` はフッター・`/fast`・Herdr・プロバイダー別プロンプト、`package.json` は npm 拡張の管理元です。Pi の `/login`、Spotify と Vibe の認証は端末ごとに行います。既存の同名拡張は `~/.pi/agent/extensions/` の外に退避してから初回適用してください。

Pi と npm 拡張は `make upgrade pi` で更新します。依存を手動で変更する場合は `nix/tools/pi/` で `package.json` を編集し、`npm install --package-lock-only --legacy-peer-deps --ignore-scripts` を実行します。ロックの取得 URL は公開 npm レジストリに揃え、`packages.nix` の `npmDepsHash` を更新します。`pi-subs-usage` の週次残量表示と `pi-scheduler` の TypeBox 対応も更新時に確認します。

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
Mac・Arch WSL はデスクトップ連携、home-dev は同 Vault の読み取り専用 Service Account を使います。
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

## 適用と更新

```sh
cd ~/dotfiles
make apply           # 手元の変更を適用（未コミット可）
make update          # master・origin・未追跡を含む作業ツリーを確認し、ff-only で取得して適用
make upgrade         # 更新せず対象一覧を表示
make upgrade all     # 全グループ（Linux は brew をスキップ）
make upgrade nix pi  # 指定グループだけ更新
make check           # 全環境の評価
make test            # コマンドと現環境のユーザー設定を隔離テスト
```

[依存の更新手順](docs/upgrades.md)を参照。Nix の更新は差分を確認して `make apply` するまで未適用です。例外は macOS の `make upgrade brew` / `all` で、Homebrew はその場で既存パッケージを更新します。初回のみ下記 OS 別の switch を使います。既存端末で Make がまだない場合は `nix shell nixpkgs#gnumake -c make apply` も利用できます。

| 環境名 | 適用する flake |
|---|---|
| `darwin-personal` | `uvu1-mac` |
| `darwin-work` | `work-mac` |
| `wsl` | `uvu1@arch-wsl` |
| `vm` | `home-dev`（NixOS + Home Manager） |

`scripts/profile check` は適用せずに選択先を表示します。Mac はアカウント、Linux は WSL のカーネル名または `home-dev` のホスト名で判定します。新規ファイルを Git flake に含めるには `git add -N <path>` などで登録します。

適用時は Home Manager が起動中の Herdr と tmux に設定を再読み込みさせます。tmux は Neovim の Snacks Terminal（`<leader>tt`）内のセッション管理に使います。

### mise 版からの移行

適用後のログインシェルで `command -v make` と個人環境の AI CLI を確認してから、不要な旧 mise 版だけを外します。古い shim は退避して再生成します。

```sh
mise uninstall github:uvu1/dotflow@0.3.0
# 個人環境のみ。プロジェクトで使う版は残し、不要な版だけを指定する。
mise ls --installed claude aqua:vercel-labs/agent-browser npm:@earendil-works/pi-coding-agent
# mise uninstall <ツール名>@<旧バージョン>
backup=$(mktemp -d) && mv ~/.local/share/mise/shims "$backup/shims" && mise reshim
```

## 前提

- 個人 Mac と Windows に 1Password があり、SSH signing が有効であること
- WSL から
  `/mnt/c/Users/uvu1/AppData/Local/Microsoft/WindowsApps/op-ssh-sign-wsl.exe`
  を実行できること
- Windows では OpenSSH Client と WezTerm Nightly を別途導入すること

## macOS

| 構成 | ローカルユーザー | 用途別モジュール |
|---|---|---|
| `uvu1-mac` | `uvu1` | 共通開発環境、個人アプリ、WakaTime、Discord、個人 SSH |
| `work-mac` | `user` | 共通開発環境、ykman、Karabiner-Elements、WezTerm nightly、Zen Twilight |

両方に JetBrains Mono Nerd Font、Touch ID sudo、Finder の隠しファイル表示、英語・日本語の優先順を設定します。仕事用は Git の本人情報・署名と SSH を職場側で管理します。両 Mac に Lima CLI を配布しますが、Lima VM の作成・管理は dotfiles の対象外です。

### 仕事用 Mac

初回は `user` でログインし、リポジトリのルートから次を実行します。

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run nix-darwin/nix-darwin-26.05#darwin-rebuild -- switch --flake .#work-mac
scripts/profile check
```

### 個人 Mac

Nix を導入し、Command Line Tools の Git、または Nix の Git でこの
リポジトリを clone します。リポジトリルートで次を実行します。

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run nix-darwin/nix-darwin-26.05#darwin-rebuild -- switch --flake .#uvu1-mac
scripts/profile check
```

この適用では `nix-homebrew` が Apple Silicon 用 Homebrew を `/opt/homebrew` に導入し、
1Password、Adobe Creative Cloud、Discord Canary、Hidden Bar、Karabiner、Office、Obsidian、
Raycast、Scroll Reverser、Slack、Spark、Spotify、WezTerm Nightly、Zen Twilight、Zoom を
Homebrew Cask で未導入分だけ導入します。宣言から外したアプリや宣言にない package は削除しません。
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
scripts/profile check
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

初回切り替え後はリポジトリのルートで更新します。

```sh
make update
```

WSL profile は Home Manager を適用し、Windows の WezTerm、AI 設定、Takumi Guard も更新します。

## NixOS (`home-dev` / `ssh dev`)

既存の x86_64 QEMU ゲスト専用です。`nix/hosts/home-dev/default.nix` が OS、`nix/profiles/vm.nix` がユーザー設定を管理します。`make apply` は `sudo nixos-rebuild switch --flake .#home-dev` を実行し、両方を反映します。既存の `/dev/sda`（BIOS + GPT、ext4）を使います。移行時に disko のフォーマットや再インストールは行いません。

初回は VM の作業ツリー差分を保存・照合してから新しい構成を取得し、既存の SSH セッションと復旧用コンソールを確保します。ログインに使う 1Password の秘密鍵はクライアント側に残し、VM の `/etc/nixos/key.pub` と `~/.ssh/authorized_keys` は削除しないでください。前者は `uvu1` 専用の公開鍵ファイルとして参照するため、旧 `/etc/nixos` を丸ごと消してはいけません。VM 内の 1Password サービスアカウントとは別です。

```sh
cd ~/dotfiles
scripts/profile check
nix build --no-link .#nixosConfigurations.home-dev.config.system.build.toplevel
sudo nixos-rebuild dry-activate --flake .#home-dev
# 差分を確認した後に実行（Make 導入前は上記の switch コマンド）
make apply
systemctl status home-manager-uvu1.service
```

新しい端末から `ssh dev` を確認してから既存セッションを閉じます。必要なら VM のコンソールから `sudo nixos-rebuild switch --rollback` で以前の OS 世代に戻します。旧 standalone Home Manager のユーザー設定は OS のロールバックとは別に確認してください。

## Neovim から SSH 先を編集

現行の接続方法と SSH 先の準備は [標準 SSH 開発手順](docs/nvim-remote-dev.md) を参照してください。
通常の操作・設計と検証は [Neovim 運用ノート](docs/agents/nvim.md)、
Herdr での Pi・Claude Code との連携は [AI 連携手順](docs/nvim-ai-integration.md) を参照してください。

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
nix eval --impure --file tests/check-profiles.nix  # 4環境の配布先を検証
nix build --no-link --dry-run '.#darwinConfigurations."uvu1-mac".config.home-manager.users.uvu1.home.path'
scripts/profile check
generation=$(nix build --no-link --print-out-paths '.#homeConfigurations."uvu1@arch-wsl".activationPackage')
tests/check-ai-config.sh "$generation/home-files"
NVIM_TEST_BIN="$generation/home-path/bin/nvim" NVIM_TEST_CONFIG="$generation/home-files/.config/nvim" python3 tests/test_nvim_config.py
```

`--dry-run` はビルド予定だけを確認します。対応する macOS 環境では `--dry-run` を外して
profile をビルドし、実際のファイル名衝突も検証してください。実機への適用は行いません。
