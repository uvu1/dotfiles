# Herdr で AI の変更をレビューする

同じ Herdr タブ・Git worktree の別ペインに Neovim と AI を開く。起動順は自由。
Visual の `Space a s` で選択範囲、`Space a b` でファイルパスを貼り付ける。
AI が1つなら自動で選び、複数なら初回に選ぶ。`Space a p` で送信先を切り替える。
選んだペインが終了したら次の共有時に再検出する。依頼の確定は AI ペインの Enter で行う。
通常の worktree でも `Space d v` と `Space a v` でレビューコメントをまとめて渡せる。

## Pi で ChatGPT にログインする

隣のペインで同じディレクトリに移動し、`pi` を起動する。
初回は [Pi の認証手順](https://docs.pi.dev/latest/subscriptions) に沿って
`/login openai-codex` で ChatGPT にログインし、`/model` で `openai-codex` のモデルを選ぶ。
長い依頼は Pi の入力欄で `Ctrl+G` を押し、Neovim で編集して `:wq` で戻る。

Pi は現在の作業ツリーを直接編集する。開始前からの変更も差分に含まれる。
通常の編集画面で `]c` / `[c` で変更を移動し、`Space d p` で確認する。
`Space d s` でハンク全体、Visual 選択後なら選択行だけをステージする。残りの変更は手元に残る。

## レビュー

| 操作 | キー |
| --- | --- |
| レビューと編集タブを切り替える（HEAD からの未コミット変更） | `Space d v` |
| 通常の未コミット差分を開く／現在の Diffview タブを閉じる | `Space d d` |
| レビュー画面で行・Visual 範囲にコメントし、下書きを保存 | `i` → コメント入力 → `Ctrl-s` |
| 差分上でファイルを確認済みにして次の未確認ファイルへ進む | `Space a a` |
| レビューを閉じる | `q` |
| コメントまたは全ファイル確認済みの承認メッセージを AI の入力欄に貼り付ける | `Space a v` |
| 編集中の選択範囲 / 現在のファイルパスを AI の入力欄に渡す | Visual の `Space a s` / 通常の `Space a b` |

差分はステージ済み・未ステージの変更、新規ファイルを含む。
確認済みの印はファイルの差分に紐づく。差分が変わると再確認の対象になる。
コメントが残っていれば、ファイル位置と該当行を添えて貼り付ける。
コメントがなく全ファイルを確認済みなら、今回レビューした変更をコミットしてよい旨を貼り付ける。
一括転送後は右ペインで内容を確認し、必要なら追記して Enter を押す。
閉じる操作では転送されない。下書きは worktree のパスごとに Neovim のデータ領域に残る。
新しいレビューを白紙から始めるときは `:Review clear` で前のコメントをアーカイブする。
コミットは手動で行う。

SSH では接続先の Herdr 内で、同じ設定の Neovim と AI を使う。再接続後は同じ Herdr
ワークスペースに戻る。Neovim を閉じていたら、同じ worktree と Neovim プロファイルで
開き直し、`Space d v` を押す。

初回導入には Git・Bash・C コンパイラが必要。lazy.nvim が固定ソースから CodeDiff の
ネイティブライブラリをビルドする。ビルドをやり直すには `:Lazy build codediff.nvim` を使う。

## 一次情報

- [review.nvim のコメント・下書き・エクスポート](https://github.com/georgeguimaraes/review.nvim/tree/0a379fae01709645956005f76c4650b7740931a3)
- [CodeDiff の比較方法](https://github.com/esmuellert/codediff.nvim/tree/5e9cbc13c5b542813a43217cb2d8d4cd30854899)
