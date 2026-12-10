#!/usr/bin/env bash
set -euo pipefail

# Git 自身にローカル設定のロック・更新を任せ、既存の署名や職場 ID を保持する。
include='~/.config/dotfiles/git-common.conf'
if ! git config --global --fixed-value --get-all include.path "$include" >/dev/null; then
  git config --global --add include.path "$include"
fi
