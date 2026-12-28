#!/usr/bin/env bash
# Le novità di una versione, prese da docs/novita.md. Una beta ha quelle della
# versione che si sta provando.
#
#   tool/release_notes.sh 0.3.0
set -euo pipefail

version=${1:?serve una versione}
version=${version%%-*}
notes=$(awk -v title="## $version" '
  { sub(/\r$/, "") }
  $0 == title { found = 1; next }
  /^## / { found = 0 }
  found
' "$(dirname "$0")/../docs/novita.md" | sed '/./,$!d')

if [ -z "$notes" ]; then
  echo "In docs/novita.md manca la sezione \"## $version\"" >&2
  exit 1
fi
echo "$notes"
