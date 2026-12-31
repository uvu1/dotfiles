# herdr

## Nix 配布と開発 VM の Agent 選択

- 全環境で `inputs.herdr` を使い、mise には重複登録しない。週次で正式タグを確認し、更新時は `flake.nix` と `flake.lock` を一緒に変更する。`make update` は確定した世代を適用するだけで、タグの自動更新はしない。
- `nix/tools/herdr/default.nix` は設定の配布、`package.nix` は公式パッケージへのパッチ適用とテストを担当する。
- `uvu1@fy-dev` のみ `dotfiles.herdr.followInput.enable` で `nix/tools/herdr/follow-input.patch` を適用する。Linux の同一 Bridge プロセスが Agent 登録とクライアント接続をこの順に行うことが前提。登録に間に合わなければ再接続が必要。Bridge と Server は両方パッチ版を使う。対応付けに失敗したとき、初回入力前、選択した端末の切断後は別の Agent にフォールバックしない。
- キー入力・文字確定・貼り付けで、同じセッションの全 pane の新規 Agent 接続先が変わる。閲覧・マウス・接続だけでは変わらない。バックグラウンド処理にも影響し、既存の Agent 接続は切断しない。端末ごとのアクセス制御ではない。SSH の転送は信頼する開発 VM の Herdr 専用接続に限定する。個人 Mac と WSL の `dev` UI ブリッジは転送なしの共有 SSH 接続を再利用せず `-A -S none` で接続する。VM の Git 署名は Herdr とは独立に `nix/tools/git/signing.nix` で有効にする。同じ公開鍵で SSH 署名を必須とし、標準の ssh-keygen を使う。
- VM パッケージのビルド時に模擬 Unix ソケットで選択と切断を検証する。実機適用時は mise の古い shim を再生成し、ローカルおよび SSH の非対話環境で `command -v herdr` を確認する。旧版の `~/.local/bin/herdr`・mise インストールや保存済みパスが優先されないことも確認する。設定再読み込みだけでは稼働中のサーバーは更新されない。作業を退避してから再起動し、新規セッションで両端末の承認先を確認する。

## 開発 VM のポート転送

- 個人 Mac、WSL、fy-nix-desktop で `dotfiles.herdr.devPorts.enable` を有効にする。`herdr --remote dev` と Saved Machine の SSH target が正確に `dev` の場合に動作する。通常の `ssh dev`、API 呼び出し、他ホストは対象外。WSL では Windows 側の localhost 転送が必要。
- `forward-ports.patch` は UI の接続期間に合わせて `forward_ports.rs` の監視を開始する。専用 SSH 接続（Agent 転送なし、BatchMode）なので認証は別途必要。VM の `id`、`awk`、Linux x86_64 の `/proc/net/tcp{,6}` を使う。ログインユーザー所有の localhost / ワイルドカード待ち受けを約 1 秒ごとに同期する。初回接続直後やポートを開いた直後のコールバックは転送開始より早く到着することがある。
- ローカルは `127.0.0.1` の同じ番号に限定し、使用中ならログに警告して再試行。DB や管理画面も含むため、除外する場合は対象の Home Manager 設定に `dotfiles.herdr.devPorts.exclude = [ 5432 6379 ];` を指定する。ローカルの他プロセスからもアクセス可能になる。切断時は専用接続ごと解除する。

## 既存の設定と操作

- Herdr's prefix is `ctrl+q`. Connect to remote Herdr with `herdr --remote <target>`. WezTerm sends Ctrl+Q followed by the tab number for Ctrl+1–9. Keep the prefix and tab switching aligned with `nix/tools/wezterm/keys.nix`. Ctrl+Shift+X is sent as CSI u and handled by Herdr's copy mode. `nix/tools/herdr/scripts/copy-last-output.sh` (`prefix+y`) finds the previous command's output by walking rows: it skips the current prompt block up to the blank line `add_newline` emits, then looks for the preceding line starting with `❯`. That symbol and the three-line prompt shape come from `nix/tools/starship/default.nix` (`format`, `add_newline`, `[character]`), which stays the single source of truth — change the script with it; `copy-last-output.sh --stdin` runs the parser alone for testing. herdr writes back to `~/.config/herdr`, so Home Manager materializes the TOML and links the scripts separately.
- Do not run `herdr integration install` against the live Claude Code config: it writes absolute paths into `~/.claude/settings.json`, which is managed declaratively. The vendored hook lives at `nix/tools/ai/claude/hooks/herdr-agent-state.sh` and `settings.json` calls it through `~`. After a herdr upgrade, if `herdr integration status` reports it outdated, regenerate it with `CLAUDE_CONFIG_DIR` pointed at a scratch directory and copy the script over. Keep Claude Code's default notifications. Pi reports agent state through `nix/tools/pi/extensions/herdr-agent-state.ts`.
- Ctrl+Shift+T creates a Herdr tab and Ctrl+Shift+W closes the current Herdr tab. WezTerm sends both as CSI u. The prefix shortcuts are Ctrl+Q then T and Ctrl+Q then Shift+X.
- Run `herdr config check` after herdr config changes; it reports conflicting and invalid keybindings. Use a throwaway `HOME` to check an uncommitted copy.
- WSL と `uvu1@fy-dev` の Herdr ペインは `BROWSER=wslview` を使う。WSL では `~/.local/bin/wslview` が `xdg-open` と同じ PowerShell 経由で HTTP(S) URL を開く（wslu は不要）。VM では URL を表示する。従来の `open`・`xdg-open`・`dev-browser-serve` は `nix/tools/herdr/browser-bridge.py` から VM に配布する。WSL 上の Herdr クライアントで Ctrl+クリックすると、Home Manager が配置する `xdg-open` 経由で Windows の既定ブラウザーで開く。
