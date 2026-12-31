# fy-nix-desktop: ロック画面

## KScreenLocker

KDE 標準のパスワード認証と全画面のロックを維持。Home Manager が Plasma のシェルをユーザー用に複製し、ロック画面の表示だけを変更する。メイン画面に時計・認証欄を表示し、ほかの画面は黒くする。入力先を見失わないよう、フォーカスを得た画面では黒いマスクを外す。メイン画面が切断された場合や特定できない場合は標準表示に戻す。

`plasma-lock-wallpaper.service` はログイン時と Plasma・KWin の画面設定ファイル変更時に優先画面と壁紙を同期する。現在のアクティビティの最優先画面（lastScreen=0）のローカル静止画が対象。画像が見つからなければ前の設定を維持。動画・スライドショー・Noctalia だけで変更され Plasma に反映されない画像は対象外。

`bash scripts/preview-lock-screen --preview` は **30秒のテスト表示**。実際にはロックされないので離席せず、パスワードを入力しない。適用後はメイン画面・左右の表示、キーボード入力先、復帰時の解除を実機で確認する。全画面を標準表示に戻す場合は `nix/tools/plasma/lock-screen.nix` のシェル用 `xdg.dataFile` 宣言を外し、再適用する。

## Gravatar

自分で用意した Gravatar 用 SHA-256（64桁の16進数）だけを `~/.config/gravatar/sha256` に保存する。メールアドレスやハッシュをコマンドラインや Git に残さない。

```sh
install -d -m 700 ~/.config/gravatar
(umask 077; touch ~/.config/gravatar/sha256)
chmod 600 ~/.config/gravatar/sha256
nvim -n -i NONE ~/.config/gravatar/sha256
```

ファイルがある場合に限り、グラフィカルログイン時に Gravatar へハッシュを送信する。手動更新は `systemctl --user restart plasma-gravatar.service`。取得失敗時は以前の画像を維持。管理外の `~/.face.icon` は上書きしない。アバターはロック画面専用ではなく、KDE のユーザー画像にも使われる。
