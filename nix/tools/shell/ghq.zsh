function ghq-fzf() {
  local root=$(ghq root) src
  src=$(ghq list | fzf --preview "bat --color=always --style=header,grid --line-range :80 ${(q)root}/{}/README.*")
  if [[ -n $src ]]; then
    BUFFER="cd ${(q)root}/${(q)src}"
    zle accept-line
  fi
  zle -R -c
}

function ghq() {
  if [[ ${1-} == get && ${argv[(Ie)-p]} == 0 ]]; then
    shift
    command ghq get -p "$@"
  else
    command ghq "$@"
  fi
}

zle -N ghq-fzf
bindkey '^g' ghq-fzf
