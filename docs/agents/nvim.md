# Neovim の運用・変更時の注意

Neovim は 0.13 以降専用。手元は `flake.lock`、プラグインは `nix/tools/neovim/plugins.json` の rev と hash で固定する。Nixvim が生成する SSH 用 lazy-lock.json も同じ宣言から導出する。
旧版向け API フォールバックや、廃止済みプラグインの分岐を復活させない。

## 責務

- `default.nix` / `keymaps.nix`: Nixvim のオプション・診断・autocmd 登録と常時有効なキー。`runtime/lua/config/` に起動処理、環境差、autocmd のコールバック、Snacks の動的トグルを置く。
- `specs.nix`: 固定したリポジトリと静的設定から Nixvim の Lua 変換で lazy.nvim の spec を生成する。SSH 先でも同じファイルを使うため、ストアのパスは埋め込まない。遅延ロードの契機になるキーは spec に残す。
- `runtime/lua/plugins/`: 実行時判定やコールバックのあるプラグインの設定と公開 API による接続。既定値は操作方針として意図がある場合だけ明示する。
- `lib/buffer.lua`: 自動保存・整形・lint が対象にする通常ファイルの判定。
- `lib/project.lua`: formatter / lint の採用設定や bundle の探索。診断集計のプロジェクト範囲とは別の責務。
- `lib/mise.lua`: プロジェクト処理系で LSP / lint を実行するための argv と環境。単なる汎用 wrapper に統合しない。
- `lib/python.lua`: 有効化済み venv → プロジェクトの `.venv` / `venv` → mise の順で Python を解決。ステータスラインの版表示に使う。
- `lib/arai60.lua`: leetcode.nvim で解く Arai60 の問題を `~/repo/github.com/uvu1/arai60` の step ごとのコードと Vault のメモに記録する。保存先と提出結果は公開フックが無いため `Question.path` と `interpreter.run` を包んでいる。leetcode.nvim の rev を上げたら `tests/nvim/test_arai60.py` の Arai60 テストで確認する。
- `statusline/`: ウィンドウの対象、プロジェクト内診断集計、OS・実行環境などの情報取得。描画・時計・バッファの幅計算は lualine に任せる。

## 維持する操作と表示

- プロジェクトのタスクは `<leader>tt` の端末から `mise run test` や `just` で実行する。
- 競プロ用キーは competitive-programming の `.nvim.lua` が提供する。初回は内容を確認し、Neovim の `:trust` で許可する。
- Flash の `s/S/r/R` と `f/F/t/T/;/,` の拡張を維持する。文字移動は同一バッファ内で行をまたぐ。`f/F/t/T` を標準へ戻す変更は別途判断する。
- コード構造は Snacks の `<leader>ss/sS/sf` と treesitter-context。`]m/[m/]]/[[` は標準 ftplugin に任せ、言語横断の独自上書きをしない。
- 折り畳みは標準 `zR/zM`、パーサが利用可能なら Treesitter foldexpr、なければ indent。UFO の `zp` プレビューは提供しない。
- 診断は標準の行末 `virtual_text`。詳細は `<C-w>d` や診断 picker。Noice の入力ポップアップは維持する。
- 自動保存は `BufLeave` / `FocusLost`。失敗は通知して未保存の内容を保持する。保存前の整形・保存後と読込後の lint を維持する。

下段には、モード、プロジェクト内の読込済みバッファの診断合計、OS、言語と実行環境の版、
行・バイト列、インデント、文字コード、改行形式、時刻をウィンドウごとに表示する。
Explorer は件数、上段はファイルパス、tabline は組込のバッファ一覧。Aerial のパンくずは使わない。
空の filetype は `text`、空の fileencoding は全体の encoding、版が不明なら版部分を省略する。

版表示はファイルの近傍のプロジェクト設定を起点に非同期解決し、ディレクトリ・言語ごとに
5 分キャッシュする。Python は有効な venv も区別する。設定ファイルを保存したらキャッシュを
無効化し、無効化前の非同期結果は採用しない。再描画は lualine の更新キューへ渡し、
独自の常時タイマーや重複する強制更新 autocmd を追加しない。

## プロジェクト専用のプラグイン

プロジェクト側の `flake.nix` で、LSP は `packages`、Neovim のプラグインは
`DOTFILES_NVIM_PROJECT_PLUGINS` に指定する。例:

```nix
pkgs.mkShell {
  packages = [ server ];
  DOTFILES_NVIM_PROJECT_PLUGINS = pkgs.lib.concatMapStringsSep ":" toString [
    pkgs.vimPlugins.vim-surround
    "${./nvim}"
  ];
}
```

`./nvim` は `plugin/*.lua`、`queries/` などを置いた runtime ディレクトリ。
`.envrc` に `use flake` を記述し、内容を確認して `direnv allow` した後、または
`nix develop` 内で起動する。ローカルの Nixvim が起動時にストア直下の各出力を
lazy.nvim のローカルプラグインとして読み込む。`:cd` では切り替えない。

## ツール解決の注意

LSP・formatter・linter の実体とフォールバック処理系は Nix、プロジェクトの版指定は mise。
SSH 先の供給と接続手順は [標準 SSH 開発](../nvim-remote-dev.md) を参照する。

`lib/mise.lua` は、mise activation 前の `__MISE_ORIG_PATH` を土台として渡す。
継承した PATH をそのまま別プロジェクトの `mise x -C` へ渡すと、起動元の処理系が混ざる。
また、`uv.spawn` の環境は置換なので HOME・GEM_* 等を保持する必要がある。
未導入の処理系を自動インストールしたり、宣言を無視してグローバル版へ落としたりしない。

Node 製サーバーは解析対象の Node と分離する。SSH 先ではエディタ用 Node を固定する。
Prettier / Biome はプロジェクト設定と `node_modules/.bin` を優先する既存の選択を維持する。
全コマンドを一律に mise で包まない。

Ruby の bundle に `ruby-lsp` がある場合は `bundle exec` を使う。Nix の Ruby LSP が
別の Ruby に固定されて起動に失敗するプロジェクトでは、プロジェクト固有の `mise.local.toml`
で `gem:ruby-lsp` の採用版を固定し、その Ruby で導入する。ローカル専用設定は Git 管理外にする。
`haml_lint` は bundle にあるプロジェクトだけで実行し、Ruby の診断・整形をグローバル
Rubocop と二重化しない。

## 検証と調査

```sh
generation=$(nix build --no-link --print-out-paths '.#nixosConfigurations.nixos-wsl.config.home-manager.users.uvu1.home.activationPackage')
NVIM_TEST_BIN="$generation/home-path/bin/nvim" \
  NVIM_TEST_CONFIG="$generation/home-files/.config/nvim" \
  PATH="$generation/home-path/bin:$PATH" python3 tests/test_nvim_config.py
stylua --check nix/tools/neovim/runtime
nix flake check --no-build --all-systems
```

WSL では上記のように未適用の生成物を検証する。適用済みの場合は `python3 tests/test_nvim_config.py` だけでもよい。
テストは隔離した HOME・作業ディレクトリとローカルの固定済みプラグインを使う。LuaLS は `.luarc.json` を置いた専用プロジェクトに限定し、タイムアウト時もテストのプロセスグループごと終了できるよう detach しない。
SSH 接続、パッケージ導入、
競プロの実テスト・提出、実際の AI CLI との通信はしない。
lockfile の書込みは隔離環境内に限定する。

LSP が起動しない場合は、`command -v <server>`、`mise x -C <project> -- <server> --version`、
`:LspLog`、`:checkhealth vim.lsp` の順で確認する。整形は `:ConformInfo`、lint は採用設定と
bundle の有無を確認する。プロジェクト設定の trust や不足処理系の導入はユーザーが明示的に行う。
