eval "$(dotflow shell-init zsh)"
if [[ "$OSTYPE" == darwin* && -r "$HOME/.config/dotfiles/mac-profile" ]]; then
  function dotflow {
    local -a selection
    if (( ! ${argv[(I)--profile]} && ! ${argv[(I)--profile=*]} )); then
      selection=(--profile "$(<"$HOME/.config/dotfiles/mac-profile")")
    fi
    if [[ ${1-} == cd ]]; then
      shift
      local repo
      repo=$(command dotflow "${selection[@]}" root "$@") && cd -- "$repo"
    else
      command dotflow "${selection[@]}" "$@"
    fi
  }
fi
