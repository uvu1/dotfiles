# 固定バージョンの更新

リポジトリのルートで `make upgrade all` または `make upgrade nvim pi` のように実行します。Python 3、Git、curl、Flakes 対応の Nix、Make、Pi の更新には npm が必要です。GitHub と公開 npm レジストリに接続します。特に `nvim` はプラグインごとに GitHub に問い合わせます。API の回数制限に達した場合は、解除後に再実行し、キャッシュを使用した警告がないか確認してください。

| 対象 | 更新内容 |
| --- | --- |
| `nix` | 安定版 nixpkgs、nixpkgs-unstable（Claude Code・Vibe・開発ツールを含む）、Nixvim、Home Manager、nix-darwin、nix-homebrew、disko、plasma-manager、nixos-wsl、zen-browser のロック（リリース系列は維持） |
| `nvim` | nightly、`plugins.json` の各ブランチ、Discord。cord.nvim は RPC サーバーと同じリリースのコミットを使い、両 OS のバイナリと WSL 用 npiperelay も更新 |
| `pi` | stable、npm 拡張の直接依存とロック、`npmDepsHash`、pi-wakatime。拡張をビルドし、パッチと TypeBox 置換を検証 |
| `herdr` | 最新の正式タグとロック。ロック先のソースに対し両パッチを `git apply --check` で検証 |
| `ai` | agent-browser の両 OS のバイナリとスキル、ccstatusline |
| `brew` | macOS のみ。`brew update`、`brew upgrade` を実行。Linux の `all` ではスキップ |

冒頭で `git status` を確認し、作業中の変更と混ぜないでください。固定値の更新後に一度 `make check` を実行し、成功した場合だけ最後に Homebrew を更新します。Homebrew は実機に反映されます。Nix の切り替えや Git のステージ・コミット・プッシュはしません。

途中で失敗した場合も、それまでの編集は差分として残ります。`git diff` で更新内容を確認し、パッチ・置換・WakaTime の引数などの不一致を解消してから対象を再実行してください。`make check` は評価のみです。反映前に対象環境をビルドし、[Neovim](agents/nvim.md)、[Pi / Claude Code](agents/ai-config.md)、[Herdr](agents/herdr.md) の手順で動作を確認してください。
