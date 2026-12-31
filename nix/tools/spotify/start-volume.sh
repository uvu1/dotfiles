set -o pipefail
export LC_ALL=C
name=org.mpris.MediaPlayer2.spotify
path=/org/mpris/MediaPlayer2
stdbuf -oL gdbus monitor \
  --session --dest "$name" --object-path "$path" |
while IFS= read -r line; do
  [[ $line == "The name $name is owned by :"* ]] || continue
  owner=${line##* }
  for attempt in {1..10}; do
    busctl --user --timeout=1s set-property \
      "$owner" "$path" org.mpris.MediaPlayer2.Player Volume d 0.25 && break
    sleep 0.3
  done
done
