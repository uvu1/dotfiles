# 初回セットアップと運用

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

[依存の更新手順](upgrades.md)を参照。Nix の更新は差分を確認して `make apply` するまで未適用です。例外は macOS の `make upgrade brew` / `all` で、Homebrew はその場で既存パッケージを更新します。初回のみ下記 OS 別の switch を使います。既存端末で Make がまだない場合は `nix shell nixpkgs#gnumake -c make apply` も利用できます。

| 環境名 | 適用する flake |
|---|---|
| `darwin-personal` | `uvu1-mac` |
| `darwin-work` | `work-mac` |
| `wsl` | `uvu1@arch-wsl` |
| `vm` | `home-dev`（NixOS + Home Manager） |

`scripts/profile check` は適用せずに選択先を表示します。Mac はアカウント、Linux は WSL のカーネル名または ホスト名 `fy-dev`（移行前は `home-dev`）で判定します。新規ファイルを Git flake に含めるには `git add -N <path>` などで登録します。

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

既存の x86_64 QEMU ゲスト専用です。VM 上で `make apply` を実行するとホスト名は `fy-dev` になります。flake 名は `home-dev`、SSH 接続は `ssh dev` のままです。`nix/hosts/home-dev/default.nix` が OS、`nix/profiles/vm.nix` がユーザー設定を管理します。`make apply` は `sudo nixos-rebuild switch --flake .#home-dev` を実行し、両方を反映します。既存の `/dev/sda`（BIOS + GPT、ext4）を使います。移行時に disko のフォーマットや再インストールは行いません。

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
