# Hyper-V でデスクトップを試す（Phase 1）

`hyperv-desktop` は新規の仮想ディスク専用。`home-dev`、WSL、実機の起動設定は変更しない。実機用の暗号化・Secure Boot・Windowsとのデュアルブートは検証対象外。

## Windows 側

1. NixOS 26.05 x86_64 の公式 Minimal ISO を取得し、公開チェックサムを照合する。
2. Hyper-V マネージャーで `hyperv-desktop` を新規作成。第2世代、メモリ 12 GiB、仮想 CPU 4、Default Switch、`F:\Hyper-V\hyperv-desktop\system.vhdx` に容量可変 80 GiB。新しい空の VHDX 1台だけを接続する。物理ディスクは接続しない。
3. **VMの設定だけ**で Secure Boot をオフにし、仮想 DVD に ISO を指定して最初に起動。基本セッションを使う。ホストの UEFI は変更しない。

## ISO 内での初回導入

`systemd-detect-virt` が `microsoft`、`lsblk -o NAME,TYPE,SIZE,MODEL,FSTYPE,MOUNTPOINTS` でディスクが空の 80 GiB Virtual Disk 1台だけであることを確認。不一致や既存領域があれば中止。以下は **VM 内の新規 VHDX のみ** を対象とする。

1. `sudo cfdisk` で対象を確認し GPT を選択、先頭 1 GiB を EFI System、残りを Linux filesystem として作成する。Write 前に対象を再確認。`lsblk` でパーティション名を確認する。
2. 以下は `/dev/sda1` と `/dev/sda2` の場合のみ。既存環境への再適用や復旧では実行しない。

```sh
sudo mkfs.fat -F 32 -n HVEFI /dev/sda1
sudo mkfs.btrfs -L HVROOT /dev/sda2
sudo mount -o compress=zstd /dev/disk/by-label/HVROOT /mnt
sudo mount --mkdir /dev/disk/by-label/HVEFI /mnt/boot
```

3. この変更を含むリビジョンの dotfiles を `/mnt/etc/nixos` に用意する。公開済みなら以下。未公開なら該当ソースをゲストに転送する。認証情報や WSL のホームはコピーしない。

```sh
sudo mkdir -p /mnt/etc
sudo git clone https://github.com/uvu1/dotfiles.git /mnt/etc/nixos
test -f /mnt/etc/nixos/nix/profiles/hyperv-desktop.nix
```

4. `test` 成功後、以下を順に実行。インストール時に root、続いて一般ユーザーのパスワードを対話設定。失敗したら再起動せずエラーを確認する。

```sh
sudo nixos-install --flake /mnt/etc/nixos#hyperv-desktop
sudo nixos-enter --root /mnt -c 'passwd uvu1'
sudo poweroff
```

DVD を外し VHDX から起動。`uvu1` でコンソールにログインし `start-hyprland` を実行。ログイン画面や自動ログインは設定していない。

## 操作確認

- 上部バー、下端にポインターを移動すると浮かぶ Dock。Noctalia 設定は初回のみ生成し、その後は GUI で変更可能。
- Alt+Space でランチャーから Zen Browser Twilight を起動。Alt+Shift+Enter で WezTerm → Herdr → `nvim`。Alt+Tab で切替。Windows が先に反応する場合は Hyper-V のキーボード設定を確認する。
- Alt+Shift+1〜9 でワークスペース切替、さらに Ctrl を加えるとウィンドウ移動。Alt+Shift+F で浮動切替、Alt+Shift+Q で閉じる。Alt+Shift+Esc でセッション終了。
- US 配列。CapsLock は keyd で Insert に変換。単独 Insert で Fcitx5 の英字と Mozc を往復し、端末・Neovim の挿入モード・Zen のフォームでローマ字入力、候補位置、変換確定を確認。Shift+Insert とブラウザの Alt+左右も確認する。
- ゲスト内で `hyprctl configerrors`、`fcitx5-remote -n`、`findmnt /` を確認する。ソフトウェア描画の速度は合否に含めない。

## 更新と復旧

動作確認後に VM を停止し Hyper-V のチェックポイントを作成。更新はゲストのリポジトリで `sudo nixos-rebuild boot --flake /etc/nixos#hyperv-desktop` 後に再起動。問題があれば起動時に Space を押し systemd-boot から旧世代を選ぶ。ホームの内容は世代切替では戻らない。

画面が出なければ別 TTY または再起動後のコンソールから `Hyprland --verify-config`、`ls /dev/dri`、`journalctl -b -k | grep -Ei 'drm|hyperv'` を確認。仮想 GPU に必要な DRM 機能がなければソフトウェア描画だけでは起動できない。起動失敗は未検証扱いとし、実機インストールには進まない。
