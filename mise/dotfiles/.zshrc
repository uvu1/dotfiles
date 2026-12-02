setopt interactive_comments
eval "$(sheldon source)"

if [[ ${HERDR_ENV:-} == 1 ]] && (( $+commands[wslview] )); then
  export BROWSER=wslview
fi
