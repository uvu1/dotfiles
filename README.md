# dotfiles

macOS（個人・仕事）、NixOS-WSL、NixOS 開発 VM、[Plasma デスクトップ](docs/fy-nix-desktop.md) 用の設定。

## 使い方

初回は[セットアップ手順](docs/setup.md)の [macOS](docs/setup.md#macos)・[NixOS-WSL](docs/setup.md#nixos-wsl)・[NixOS](docs/setup.md#nixos-home-dev--ssh-dev) を参照。以降はリポジトリ直下で実行します。

```sh
scripts/profile check  # 適用先を表示
make check             # 全環境の構成を評価
make test              # 現環境の設定をビルドし、隔離した HOME でテスト
make apply             # 手元の変更を適用
make update            # master を fast-forward して適用
make upgrade           # 更新できる依存グループを表示
make upgrade nix pi    # 指定グループを更新（全グループは make upgrade all）
```

[依存の更新](docs/upgrades.md)後は差分を確認して `make apply`。macOS の `brew`（`all` にも含む）はその場で更新されます。

## 入るもの

- **シェル・CLI**：Zsh、Sheldon、Starship、Git、gh、fzf、ripgrep、tmux、Herdr、GNU Make
- **開発環境**：Neovim、LSP・リンター・フォーマッター、direnv、mise、Podman、docker-compose
- **共通ランタイム**：Node.js、Python、Go、Ruby、Rust。プロジェクトで mise に指定したバージョンを優先します。

| 用途 | WSL | 個人 Mac | 仕事 Mac | 開発 VM | fy-nix-desktop |
|---|:---:|:---:|:---:|:---:|:---:|
| Pi・Claude・ccstatusline・agent-browser・Vibe | ✓ | ✓ | | ✓ | ✓ |
| WakaTime・Takumi Guard | ✓ | ✓ | | ✓ | ✓ |
| 1Password CLI | Windows の op.exe | ✓ | | ✓ | NixOS |
| 個人用 Git 署名 | 1Password | 1Password | | ssh-keygen | 1Password |
| Herdr の追加機能 | ポート転送 | ポート転送 | | Agent 選択 | ポート転送 |
| gcc・wl-clipboard・passt・Podman ソケット | ✓ | | | ✓ | ✓ |
| YubiKey Manager | | ✓ | ✓ | ✓ | ✓ |
| Discord Rich Presence | Windows IPC 中継 | ✓ | | | ✓ |
| Windows コマンド・SSH agent ブリッジ | ✓ | | | |  |
| Herdr クライアント用 URL 表示コマンド | | | | ✓ |  |
| Lima CLI・Karabiner・WezTerm・Zen・JetBrains Mono Nerd Font | | ✓ | ✓ | | WezTerm・Zen |
| 個人 Mac の追加 cask・tailmux | | ✓ | | | tailmux |

共通 CLI は [home.nix](nix/common/home.nix)、各言語のパッケージ名は [development.nix](nix/common/development.nix)、個人 Mac の追加アプリは [darwin-personal.nix](nix/profiles/darwin-personal.nix) で確認できます。WSL では Windows 側で用意した WezTerm に設定を配布します。

## 設定の場所

| パス | 内容 |
|---|---|
| [flake.nix](flake.nix) / [flake.lock](flake.lock) | 環境の定義と依存バージョン |
| [nix/profiles/](nix/profiles/) | 個人 Mac・仕事 Mac・WSL・VM・デスクトップの差分 |
| [nix/common/](nix/common/) | 共通 CLI、言語ツール、macOS の設定 |
| [nix/tools/](nix/tools/) | ツール別の設定、Lua、シェルスクリプト、素材 |
| [nix/lib/](nix/lib/) | ファイル配置の共通処理 |
| [nix/hosts/home-dev/](nix/hosts/home-dev/) | VM の OS とディスク構成 |
| [nix/hosts/nixos-wsl/](nix/hosts/nixos-wsl/) | NixOS-WSL のホスト設定 |
| [nix/hosts/fy-nix-desktop/](nix/hosts/fy-nix-desktop/) | デスクトップの OS・画面・Plasma 互換設定 |
| [Makefile](Makefile) / [scripts/](scripts/) | 適用・更新・検証コマンド |
| [tests/](tests/) / [.github/workflows/](.github/workflows/) | テストと CI |
| [docs/](docs/) | [構成と編集先](docs/architecture.md)、[個人環境の設定](docs/personal-tools.md)、[ツール別の注意点](docs/agents/) |
