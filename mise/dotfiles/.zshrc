setopt interactive_comments
if [[ -n ${NVIM:-} && -n ${TMUX:-} ]]; then
  bindkey -v
fi
eval "$(sheldon source)"

if [[ ${HERDR_ENV:-} == 1 ]] && (( $+commands[wslview] )); then
  export BROWSER=wslview
fi
