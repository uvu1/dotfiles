if [[ -n "${WSL_DISTRO_NAME:-}" ]]; then
  typeset -U path PATH
  path=("$HOME/.local/bin" ${path:#/mnt/[a-z]/*})
  [[ -n "${__MISE_ORIG_PATH:-}" ]] && __MISE_ORIG_PATH=${(j.:.)${(s.:.)__MISE_ORIG_PATH}:#/mnt/[a-z]/*}
fi
