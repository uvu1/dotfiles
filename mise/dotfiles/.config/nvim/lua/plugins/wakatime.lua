return {
  -- 編集時間を WakaTime へ送る。wakatime-cli は PATH 上の Nix 版を使うので、
  -- プラグインによる ~/.wakatime へのダウンロードと自動更新は起きない。
  { "wakatime/vim-wakatime", lazy = false },
}
