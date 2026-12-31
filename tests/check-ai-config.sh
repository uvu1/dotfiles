#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "$0")/.." && pwd)
ai="$repo/nix/tools/ai"
pi="$repo/nix/tools/pi"
# A built personal generation can be tested before activation.
files=${1:-"${XDG_STATE_HOME:-$HOME/.local/state}/nix/profiles/home-manager/home-files"}

jq -e '.hooks.SessionStart' "$files/.claude/settings.json" >/dev/null
sh -n "$files/.claude/hooks/herdr-agent-state.sh"
jq -e '.defaultProvider == "openai-codex"' "$files/.pi/agent/nix-defaults.json" >/dev/null
jq empty "$files/.config/ccstatusline/settings.json"
python3 - "$files/.config/mise/config.toml" <<'PY'
import sys, tomllib
with open(sys.argv[1], 'rb') as config:
    assert not tomllib.load(config).get('tools'), 'global tools must come from Nix'
PY
for extension in pi-wakatime/index.ts pi-starship/index.ts herdr-agent-state.ts provider-prompt.ts; do
  test -s "$files/.pi/agent/extensions/$extension"
done
python3 "$repo/tests/test_pi_settings.py" "$files/.pi/agent"
for client in .claude .agents; do
  for skill in grill-me herdr review; do
    spec="$files/$client/skills/$skill/SKILL.md"
    rg -q "^name: $skill$" "$spec"
    rg -q '^description: .+' "$spec"
  done
done
if find "$ai" "$pi" -type f \
  \( -name auth.json -o -name history.jsonl -o -name settings.local.json -o -name '*.sqlite*' \) | rg -q .; then
  echo 'machine-local state in managed AI configuration' >&2
  exit 1
fi
if rg -l --hidden "(api[_-]?key|access[_-]?token|auth[_-]?token|authorization|password)[\"']?[[:space:]]*[:=][[:space:]]*[\"'][^\$<{][^\"']+[\"']" "$ai" "$pi"; then
  echo 'possible credential in managed AI configuration' >&2
  exit 1
fi
