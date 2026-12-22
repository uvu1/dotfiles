# dotfiles

macOS、Arch WSL、NixOS ホスト `home-dev` の開発環境を Nix、Home Manager、nix-darwin で管理します。
設定の正本はこのリポジトリの `master` です。ネイティブ Arch は管理しません。
Windows には WezTerm の設定と背景画像だけを WSL から配布します。

## 構成

- `flake.nix`: macOS の nix-darwin、Arch WSL と `home-dev` の Home Manager standalone、mise 用 nixpkgs-unstable の固定
- `nix/profiles/`: 4環境の入口（darwin-work、darwin-personal、wsl、vm）
- `nix/common/`: 共通の Home Manager・開発ツール・macOS 設定
- `nix/tools/<tool>/`: ツールの Nix 定義、Lua・シェル実装、素材
- `nix/lib/`: 複数の環境で使うファイル配置処理
- `mise/mise.toml`: dotflow の初回導入
- `bootstrap/`: Mac の dotflow 導入と WSL の初期設定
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
| シェル・Git・検索 CLI・Herdr・direnv | ✓ | ✓ | ✓ | ✓ |
| Pi・Claude・Codex・ccstatusline・agent-browser・Vibe | ✓ | ✓ | | ✓ |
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
2. **vendor CLI。** Claude、Codex、agent-browser、Pi は個人環境のみ mise で管理します。

Herdr は全環境で公式 Flake の正式タグを固定し、Home Manager から配布します。週次の確認では新しい正式版があれば `flake.nix` の `herdr.url` のタグを変更し、`nix flake lock` で更新します。`uvu1@home-dev` では入力端末に SSH Agent を切り替え、個人 Mac・WSL では Herdr から `dev` への接続中に VM のユーザー所有 TCP ポート（1024 以上）を手元の `127.0.0.1` の同じ番号へ転送します。移行と検証は [Herdr の運用メモ](docs/agents/herdr.md) を参照してください。
   提供元の出荷に追従するため`latest` を指定しています。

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

## Pi / Codex / Claude Code

個人環境の Home Manager が `nix/tools/ai/` と `nix/tools/pi/` を配布します。仕事用 Mac・Lima にはこれらの CLI・設定・連携フックを配布しません。Herdr は独立して使えます。認証・履歴・セッション・生成メモリは各端末で管理します。

Pi の既定モデル・思考レベル・テレメトリと拡張一覧は activation で `~/.pi/agent/settings.json` にマージします。独自の設定と追加パッケージは保持します。`nix/tools/pi/extensions/` はフッター・`/fast`・Herdr・プロバイダー別プロンプト、`package.json` は npm 拡張の管理元です。Pi の `/login`、Spotify と Vibe の認証は端末ごとに行います。既存の同名拡張は `~/.pi/agent/extensions/` の外に退避してから初回適用してください。

npm 拡張を更新するには `nix/tools/pi/` で `package.json` を編集し、`npm install --package-lock-only --legacy-peer-deps --ignore-scripts` を実行します。ロックの取得 URL は公開 npm レジストリに揃え、`packages.nix` の `npmDepsHash` を更新します。`pi-subs-usage` の週次残量表示と `pi-scheduler` の TypeBox 対応も更新時に確認します。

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

WakaTime (`Wakatime/credential`) と Takumi Guard は `dev-apikeys` を共用します。
Mac・Arch WSL はデスクトップ連携、home-dev は同 Vault の読み取り専用 Service Account を使います。
VM では `~/.config/op/dev-apikeys.token` にトークンのみを保存（所有者のみ読み書き、0600）してから Home Manager を switch します。未配置時は対話ログインしません。

tokenは`TAKUMI_GUARD_TOKEN`、無ければ1Password CLIの`op read`で
`op://dev-apikeys/Takumi Guard/credential`から取得します。WSLでは`op` aliasと同じく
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

## dotflow

[dotflow](https://github.com/uvu1/dotflow) の GitHub Release **v0.3.0** を使います。初回にリポジトリと環境名を端末に登録すると、以降は任意のディレクトリから同じ環境を適用できます。

| 環境名 | 適用する flake |
|---|---|
| `darwin-personal` | `uvu1-mac` |
| `darwin-work` | `work-mac` |
| `wsl` | `uvu1@arch-wsl` |
| `vm` | `uvu1@home-dev` |
| `lima-personal` | `lima-personal` |
| `lima-work` | `lima-work` |

`dotflow rebuild` は手元の作業ツリーを適用します。新規ファイルを Git flake に含めるには `git add -N <path>` などで登録します。`dotflow update` は branch・origin・作業ツリーを確認し、`origin/master` へ fast-forward してから同じ処理を実行します。どちらも Nix の switch 成功後にホームで `mise install` を実行します。適用予定は `--dry-run` で確認できます。

どちらのコマンドでも、Home Manager が設定を配置した後、起動中の herdr と tmux に設定を再読み込みさせます。再読み込みに失敗した場合は警告を出して処理を続けます。`--dry-run` では再読み込みしません。

### dotflow の初回登録と v0.2.0 からの更新

初回は OS 別の導入手順で Nix と mise を用意してから、リポジトリのルートで次を実行します。旧版を使用中の端末では先に `git pull --ff-only` でこの設定を取得します。例の `wsl` は上の表から自分の環境名を選んで置き換えてください。

```sh
mise -C mise trust mise.toml
mise -C mise install github:uvu1/dotflow
mise -C mise exec -- dotflow init "$PWD" --env wsl
mise -C mise exec -- dotflow rebuild --repo "$PWD" --dry-run
mise -C mise exec -- dotflow rebuild --repo "$PWD"
```

`init` は登録だけを行います。適用後は新しい zsh で `dotflow rebuild` と `dotflow update` をそのまま実行できます。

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

両方に JetBrains Mono Nerd Font、Touch ID sudo、Finder の隠しファイル表示、英語・日本語の優先順を設定します。仕事用は Git の本人情報・署名と SSH を職場側で管理します。仕事用の vendor CLI は Herdr のみです。

### 仕事用 Mac

初回は `user` でログインし、リポジトリのルートから次を実行します。

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run nix-darwin/nix-darwin-26.05#darwin-rebuild -- switch --flake .#work-mac
./bootstrap/mac work
mise -C "$HOME" install
```

### 個人 Mac

Nix を導入し、Command Line Tools の Git、または Nix の Git でこの
リポジトリを clone します。リポジトリルートで次を実行します。

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run nix-darwin/nix-darwin-26.05#darwin-rebuild -- switch --flake .#uvu1-mac
./bootstrap/mac personal
mise -C "$HOME" install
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

## NixOS (`home-dev` / `ssh dev`)

OS は `/etc/nixos`、ユーザー環境は `~/dotfiles` から個別に管理します。`uvu1@home-dev` は x86_64 Linux の `uvu1` ユーザー (`/home/uvu1`) 向けの Home Manager プロファイルです。
Nix と Home Manager が導入済みの状態で、リポジトリルートから適用します。

```sh
NIX_CONFIG='extra-experimental-features = nix-command flakes' \
  home-manager switch --flake '.#uvu1@home-dev'
```

初回登録では `vm` を選びます。以降は `dotflow rebuild` または `dotflow update` を使用します。適用した世代は `home-manager generations` で確認できます。

## Apple Silicon Mac の NixOS VM

Lima 2.1.3 と VZ で NixOS 26.05 の aarch64 VM を起動します。コミュニティの [nixos-lima v0.2.2](https://github.com/nixos-lima/nixos-lima/releases/tag/v0.2.2) イメージを SHA-256 で検証し、NixOS と Home Manager は同じ flake で更新します。VM は 4 vCPU、8 GiB RAM、100 GiB ディスクで、ゲスト内から rootless Podman を使えます。

| インスタンス | ゲストユーザー | テンプレート | WakaTime |
|---|---|---|---|
| `lima-personal` | `uvu1` | `bootstrap/lima/personal.yaml` | 有効 |
| `lima-work` | `user` | `bootstrap/lima/work.yaml` | 無効 |

### 初回セットアップ

Mac の dotfiles リポジトリで実行します。仕事用 Mac では最初の行を `vm=lima-work` に切り替えます。ホストのファイル共有は無効なので、Git の `master` を bundle で VM 内にコピーします。bundle には `master` にコミット済みの内容が入ります。

```sh
vm=lima-personal
template="bootstrap/lima/${vm#lima-}.yaml"
limactl validate "$template"
limactl start --name="$vm" "$template"

bundle_dir=$(mktemp -d)
git bundle create "$bundle_dir/dotfiles.bundle" master
limactl copy --backend=scp "$bundle_dir/dotfiles.bundle" "$vm:dotfiles.bundle"
limactl shell --workdir / "$vm" sh -c '
  cd "$HOME" &&
  git clone --branch master dotfiles.bundle dotfiles &&
  git -C dotfiles remote set-url origin git@github.com:uvu1/dotfiles.git &&
  unlink dotfiles.bundle
'
unlink "$bundle_dir/dotfiles.bundle"
rmdir "$bundle_dir"

limactl shell --workdir / "$vm" sh -c '
  cd "$HOME/dotfiles" &&
  sudo nixos-rebuild dry-activate --flake ".#$1" &&
  sudo nixos-rebuild boot --flake ".#$1"
' sh "$vm"
limactl stop "$vm"
limactl start "$vm"
limactl shell --workdir / "$vm"
```

Linux aarch64 用の dotflow v0.3.0 は、Nix がソースからビルドします。ゲスト内で次を実行し、仕事用 VM では環境名を `lima-work` にします。

```sh
cd ~/dotfiles
dotflow init "$PWD" --env lima-personal
dotflow rebuild --dry-run
cd "$HOME"
mise install
```

以降はゲスト側で `dotflow rebuild` または `dotflow update` を実行します。

SSH エージェントは Mac から転送されます。1Password を使う場合は、`limactl start` の前に Mac のシェルで `SSH_AUTH_SOCK` を 1Password のソケットに設定します。ゲストで `ssh-add -l` を実行すると利用できる鍵を確認できます。[1Password の SSH_AUTH_SOCK 設定](https://www.1password.dev/ssh/agent/compatibility#agent-configuration-with-ssh-auth-sock)

開発サーバーをゲストで起動すると、Lima が検出したポートをホストの localhost から開けます。

## Neovim から SSH 先を編集

現行の接続方法と SSH 先の準備は [標準 SSH 開発手順](docs/nvim-remote-dev.md) を参照してください。
通常の操作・設計と検証は [Neovim 運用ノート](docs/agents/nvim.md)、
Herdr での Pi・Claude・Codex との連携は [AI 連携手順](docs/nvim-ai-integration.md) を参照してください。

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
```

`--dry-run` はビルド予定だけを確認します。対応する macOS 環境では `--dry-run` を外して
profile をビルドし、実際のファイル名衝突も検証してください。実機への適用は行いません。
