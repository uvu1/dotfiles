# Herdr で AI の変更をレビューする

同じ Herdr タブ・Git worktree の別ペインに Neovim と AI を開く。起動順は自由。
Visual の `Space a s` で選択範囲、`Space a b` でファイルパスを貼り付ける。
AI が1つなら自動で選び、複数なら初回に選ぶ。`Space a p` で送信先を切り替える。
選んだペインが終了したら次の共有時に再検出する。依頼の確定は AI ペインの Enter で行う。
通常の worktree でも `Space d v` と `Space a v` でレビューコメントをまとめて渡せる。

## 専用 worktree で始める場合

Herdr 内の Neovim で対象リポジトリを開き、`:AITask` を実行する。
AI を選び、新しいブランチ名を入力して Enter で開始する。
AI とブランチ名を直接指定する場合は次のように実行する。

```vim
:AITask codex improve-search
```

第1引数は `claude`・`codex`・`opencode`、第2引数は新しいブランチ名。
Herdr が現在のコミットから専用 worktree を作り、新しいワークスペースの左に Neovim、
右に AI を開く。右のペインで最初の依頼を書く。元の作業ツリーの未コミット変更は引き継がない。

| 操作 | キー |
| --- | --- |
| レビューと編集タブを切り替える（通常は未コミット変更、タスク内は開始コミットからの変更） | `Space d v` |
| 通常の未コミット差分を開く／現在の Diffview タブを閉じる | `Space d d` |
| レビュー画面で行・Visual 範囲にコメントし、下書きを保存 | `i` → コメント入力 → `Ctrl-s` |
| 差分上でファイルを確認済みにして次の未確認ファイルへ進む | `Space a a` |
| レビューを閉じる | `q` |
| コメントまたは全ファイル確認済みの承認メッセージを AI の入力欄に貼り付ける | `Space a v` |
| 編集中の選択範囲 / 現在のファイルパスを AI の入力欄に渡す | Visual の `Space a s` / 通常の `Space a b` |

差分は途中のコミット、ステージ済み・未ステージの変更、新規ファイルを含む。
確認済みの印はファイルの差分に紐づく。差分が変わると再確認の対象になる。
コメントが残っていれば、ファイル位置と該当行を添えて貼り付ける。
コメントがなく全ファイルを確認済みなら、今回レビューした変更をコミットしてよい旨を貼り付ける。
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

## 一次情報

- [review.nvim のコメント・下書き・エクスポート](https://github.com/georgeguimaraes/review.nvim/tree/0a379fae01709645956005f76c4650b7740931a3)
- [CodeDiff の比較方法](https://github.com/esmuellert/codediff.nvim/tree/5e9cbc13c5b542813a43217cb2d8d4cd30854899)
