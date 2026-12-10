{ pkgs, unstable, ... }:
let
  # gotools は goimports のほかに bundle / stringer / play / stress など汎用名の
  # バイナリを 45 個撒く。bundle は ruby のものと衝突して profile が作れないので、
  # conform が使う goimports だけを取り出す。単体パッケージは nixpkgs に無い。
  goimports = pkgs.runCommand "goimports-${unstable.gotools.version}" { } ''
    mkdir -p "$out/bin"
    ln -s ${unstable.gotools}/bin/goimports "$out/bin/goimports"
  '';

  # Neovim が解決する LSP / リンタ / フォーマッタの実体。npm 製サーバの
  # `#!/usr/bin/env node` を nixpkgs が絶対 node パスに書き換えるため、
  # プロジェクトが古い node を pin していても影響を受けない。
  devTools = [
    unstable.basedpyright
    unstable.gopls
    unstable.llvmPackages_22.clang-tools # clangd + clang-format + clang-tidy を同一版で供給
    unstable.lua-language-server
    unstable.ruby-lsp
    unstable.tailwindcss-language-server
    unstable.typescript-language-server
    unstable.vscode-langservers-extracted # jsonls / cssls / html / eslint の 4 本
    unstable.yaml-language-server
    unstable.golangci-lint
    unstable.ruff
    unstable.yamllint
    unstable.gofumpt
    goimports
    unstable.prettier
    unstable.stylua
  ];

  # プロジェクト外のファイル向けフォールバック。プロジェクトが mise.toml /
  # .node-version / Gemfile / rust-toolchain.toml で版を pin していれば、mise が
  # installs を PATH 前方に置くのでそちらが勝つ（sheldon は hook-env モードで
  # activate するので、宣言が無いディレクトリではここまでフォールスルーする）。
  runtimes = [
    unstable.nodejs_24
    unstable.python314
    unstable.go
    unstable.ruby_4_0
    unstable.rustc
    unstable.cargo
    unstable.rustfmt # conform の rustfmt
    unstable.clippy # rust_analyzer の check.command
    unstable.rust-analyzer
  ];
in
{
  home.packages = devTools ++ runtimes;
}
