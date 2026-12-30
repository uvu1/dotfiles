# fy-nix-desktop — 実機構成と再導入時の確認

実機は Limine、署名付き UKI、Secure Boot、TPM 自動解除（PCR 7 + 署名付き PCR 11）で稼働。更新には `make apply` を使用し、復旧用の LUKS パスフレーズを維持する。以下は再導入時の確認事項。`native-live` は自動インストーラーではない。

## 準備したもの

- `nix build --no-link --print-out-paths .#native-live`：NVIDIA ドライバ、EFI・TPM 確認ツール入りの診断 ISO（出力の `iso/` 内）。署名済み起動媒体ではない。書き込み先の USB は型番と容量を照合し、消去の承認を別途得る。
- `nix build --no-link .#checks.x86_64-linux.fy-nix-desktop`：実機システムのビルドのみ。署名はビルド時ではなくブートローダー導入時に対象ホストの鍵で行う。秘密鍵は Git、Nix store、ISO に入れない。
- KIOXIA EXCERIA G2 NVMe 1 TB（1,000,204,886,016 bytes）だけが候補。Disk 2 という番号は永続的な識別子ではない。現状の D: は同じ SSD の EFI 領域なので、再作成時には失われる。末尾に非ゼロデータあり。Disk 0 の Arch/GRUB、Windows の C:・F:・ESP、HDD は対象外。

## 先に Windows と UEFI で確認

1. Windows で `Get-BitLockerVolume | Select MountPoint,ProtectionStatus,VolumeStatus`。C: と F: の回復手段、F: の自動ロック解除への依存、D: の必要データとバックアップを確認。回復キーはチャットやリポジトリに貼らない。C: が暗号化済みでも保護オフなら保護中とはみなさない。
2. ASRock UEFI の Security → Secure Boot → Key Management で **Authorized Signatures (db) に追加する Append** が利用できるか確認する。画面を見るだけ。鍵の削除・置換・Setup Mode 移行・既定鍵の再導入・TPM クリアはしない。既存の PK/KEK/db/dbx を保持できない、または追加と置換の区別が曖昧なら中止。`sbctl enroll-keys` で一括登録しない。
3. Windows Boot Manager を UEFI から直接選べること、復旧メディアと元の UEFI 設定を確保してから、別途承認した診断起動に限り一時的な Secure Boot 無効化を検討。鍵は消さない。

## 診断 ISO 内での読み取り確認

```sh
lsblk -o NAME,MODEL,SIZE,TYPE,FSTYPE,PARTLABEL,PARTUUID,MOUNTPOINTS
sudo efibootmgr -v
sudo sbctl status
sudo efi-readvar -v db
sudo tpm2_getcap properties-fixed
nvidia-smi
```

Windows ESP の PARTUUID と `nix/hosts/fy-nix-desktop/default.nix` の `windowsEsp` を照合。現行 Windows Boot Manager の場所と一致しなければ中止。NVMe の by-id と物理ラベルを照合し、既存の NIXOS-ESP / NIXOS-LUKS ラベル重複がないことを確認する。

## 初回導入を許可する前の条件

- 検証用鍵と実機用鍵を分離する。実機用署名鍵の暗号化保管・復旧方法と、db へ公開証明書のみを追加する方法を確定。追加前後に既存の証明書を比較し、既存の信頼を失ったら先へ進まない。
- 仮想ディスクでの検証と実機検証は別。実機ではまず専用の署名済みテスト媒体から Windows を直接起動できることを確認する。Windows の回復画面が出たら変更を進めず、元の Windows Boot Manager に戻す。
- 最終構成は専用 EFI 領域（GPT 名 `NIXOS-ESP`、FAT32）と `NIXOS-LUKS`（LUKS2 内に Btrfs + zstd）。Limine は専用 ESP のフォールバックパスを使い、Windows の ESP は書き換えない。5 秒後に NixOS。起動順の変更は実機確認後に手動で行う。
- LUKS 復旧パスフレーズを独立保管。再導入時は TPM 自動解除を最初から有効にせず、Limine の測定内容、別 OS からの解除防止、世代更新時の再登録と復旧試験を設計するまで登録しない。Secure Boot 有効だけを条件にしない。デスクトップはパスワードでログイン。
- 上記を満たしてもデータ消去は別途明示確認。導入後は Windows の直接起動経路を残し、両 OS と旧 NixOS 世代の起動を確認する。
