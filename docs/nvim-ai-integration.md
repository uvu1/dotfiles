# Herdr で AI の変更をレビューする

同じ Herdr タブ・Git worktree の別ペインに Neovim と AI を開く。起動順は自由。
Visual の `Space a s` で選択範囲、`Space a b` でファイルパスを貼り付ける。
AI が1つなら自動で選び、複数なら初回に選ぶ。`Space a p` で送信先を切り替える。
選んだペインが終了したら次の共有時に再検出する。依頼の確定は AI ペインの Enter で行う。
通常の worktree でも `Space d v` と `Space a v` でレビューコメントをまとめて渡せる。

## 専用 worktree で始める場合

Herdr 内の Neovim で対象リポジトリを開き、通常モードで `Space a t` を押す。
AI を選び、新しいブランチ名を入力して Enter で開始する。引数なしの `:AITask` でも
同じ選択画面を開ける。AI とブランチ名を直接指定する場合は次のように実行する。

```vim
:AITask codex improve-search
```

第1引数は `claude`・`codex`・`opencode`、第2引数は新しいブランチ名。
Herdr が現在のコミットから専用 worktree を作り、新しいワークスペースの左に Neovim、
右に AI を開く。右のペインで最初の依頼を書く。元の作業ツリーの未コミット変更は引き継がない。

| 操作 | キー |
| --- | --- |
| コメント付きレビューを開く（通常は未コミット変更、タスク内は開始コミットからの変更） | `Space d v` |
| 通常の未コミット差分を開く／現在の Diffview タブを閉じる | `Space d d` |
| レビュー画面で行・Visual 範囲にコメントし、下書きを保存 | `i` → コメント入力 → `Ctrl-s` |
| レビューを閉じる | `q` |
| 全コメント・ファイル位置・該当行を AI の入力欄にまとめる | `Space a v` |
| 編集中の選択範囲 / 現在のファイルパスを AI の入力欄に渡す | Visual の `Space a s` / 通常の `Space a b` |

差分は途中のコミット、ステージ済み・未ステージの変更、新規ファイルを含む。
一括転送後は右ペインで内容を確認し、必要なら追記して Enter を押す。
閉じる操作では転送されない。下書きは worktree のパスごとに Neovim のデータ領域に残る。
新しいレビューを白紙から始めるときは `:Review clear` で前のコメントをアーカイブする。
コミット・取り込み・worktree の片付けは手動で行う。

SSH では接続先の Herdr 内で、同じ設定の Neovim と AI を使う。再接続後は同じ Herdr
ワークスペースに戻る。Neovim を閉じていたら、同じ worktree と Neovim プロファイルで
開き直し、`Space d v` を押す。ペイン作成の途中で中断した場合も、作成済みの worktree に
Neovim と選択した CLI を開けば再開できる。

初回導入には Git・Bash・C コンパイラが必要。lazy.nvim が固定ソースから CodeDiff の
ネイティブライブラリをビルドする。ビルドをやり直すには `:Lazy build codediff.nvim` を使う。

## ローカルの Claude IDE 連携

Claude CLI の起動・会話・再開・モデル選択は herdr のペインで行う。
Neovim は `coder/claudecode.nvim`（コミュニティ製）を `terminal.provider = "none"` で使い、
選択共有と提案 diff の承認・却下だけを担当する。Neovim 内に Claude 端末は作らない。

### 接続

1. ローカルで Neovim を開く。連携サーバーは自動で起動する。
2. 同じプロジェクトの herdr ペインで `claude --ide` を起動する。
   既に Claude を開いている場合は `/ide` から Neovim を選択する。
3. `:ClaudeCodeStatus` で状態を確認する。

複数の Neovim がある場合は接続先を確認する。SSH 先の Neovim ではこの連携を無効化している。
CLI の認証・履歴・連携用 lockfile は端末ローカルで管理し、リポジトリへ追加しない。

### Herdr 外での Claude 共有と IDE の差分操作

| キー | 動作 |
| --- | --- |
| `<leader>ab` | 現在のファイルを共有 |
| visual の `<leader>as` | 選択範囲を送信 |
| Explorer の `<leader>as` | ファイルを共有 |
| `<leader>aa` / `<leader>ad` | 提案 diff を承認 / 却下 |

従来の `<leader>ac/af/ar/aC/am` による Neovim 内端末の開閉・フォーカス・再開・モデル選択は廃止。
送信後のペイン切り替えは herdr で行う。適用後の Git 差分の確認は gitsigns / diffview を使う。

## 一次情報

- [review.nvim のコメント・下書き・エクスポート](https://github.com/georgeguimaraes/review.nvim/tree/0a379fae01709645956005f76c4650b7740931a3)
- [CodeDiff の比較方法](https://github.com/esmuellert/codediff.nvim/tree/5e9cbc13c5b542813a43217cb2d8d4cd30854899)

- [使用中のプラグインの none provider](https://github.com/coder/claudecode.nvim/blob/2390c6e45c4789072c293ac69de051d169668b29/README.md#none-no-op-provider)
- [Claude Code CLI](https://code.claude.com/docs/en/cli-reference)
