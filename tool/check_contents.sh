#!/usr/bin/env bash
# L'app parte vuota: controlla che ciò che si distribuisce non contenga Bibbie,
# canti, librerie o testi di prova. Anche un file non previsto fa fallire.
#
#   tool/check_contents.sh <cartella dell'app Windows | file .apk>
set -euo pipefail
export LC_ALL=C

target=${1:?serve una cartella o un file .apk}
problems=0
problem() {
  echo "PROBLEMA: $*" >&2
  problems=$((problems + 1))
}

assets='(AssetManifest\.bin|FontManifest\.json|NOTICES\.Z|NativeAssetsManifest\.json|fonts/MaterialIcons-Regular\.otf|(packages/material_ui/)?shaders/[a-z_]+\.frag|packages/presenter_ui/fonts/(Figtree(\.ttf|-OFL\.txt)|NotoSerif-(Bold\.ttf|OFL\.txt)|RobotoCondensed-(Bold\.ttf|LICENSE\.txt)))'

if [ -d "$target" ]; then
  folder=$target
  files=$(cd "$folder" && find . -type f | sed 's#^\./##')
  expected="defpresenter\.exe|native_assets\.json|(concrt140|msvcp140[a-z0-9_]*|vcruntime140(_1)?|flutter_windows|presenter_bridge|[a-z_]+_plugin)\.dll|data/(app\.so|icudtl\.dat|flutter_assets/$assets)|unins[0-9]+\.(exe|dat|msg)"
else
  folder=$(mktemp -d)
  trap 'rm -rf "$folder"' EXIT
  if command -v unzip >/dev/null; then
    files=$(unzip -Z1 "$target")
    unzip -qo "$target" -d "$folder"
  else
    # Su Windows il tar di sistema legge anche gli zip, quello di Git no.
    tar=/c/Windows/System32/tar.exe
    files=$("$tar" -tf "$(cygpath -w "$target")" | tr -d '\r')
    "$tar" -xf "$(cygpath -w "$target")" -C "$(cygpath -w "$folder")"
  fi
  meta='META-INF/(.+\.(version|SF|RSA|EC)|MANIFEST\.MF|services/.+|(.+/)?LICENSE\.txt|NOTICE\.md|com/android/build/gradle/app-metadata\.properties|version-control-info\.textproto)'
  expected="AndroidManifest\.xml|classes[0-9]*\.dex|resources\.arsc|DebugProbesKt\.bin|res/.+\.(png|xml)|$meta|kotlin/.+\.kotlin_builtins|kotlin-tooling-metadata\.json|[a-z-]+\.properties|lib/[a-z0-9_-]+/lib[a-z0-9_]+\.so|assets/flutter_assets/$assets|assets/dexopt/baseline\.profm?|assets/mlkit_barcode_models/[a-z0-9_]+\.tflite"
fi

[ -n "$files" ] || problem "è vuoto"
while IFS= read -r file; do
  problem "file non previsto: $file"
done < <(grep -vxE "$expected" <<<"$files" || true)

# Testi segnaposto dei test, e frasi che stanno in ogni Bibbia italiana.
phrases='qui va la prima riga|poi una seconda riga|qui comparir.{1,2} il testo|canto di apertura|libro 1gv|(nel|in) principio (iddio|dio) cre|il signore .{1,2} il mio pastore|iddio ha tanto amato|dio ha tanto amato il mondo'
count=0
while IFS= read -r -d '' file; do
  count=$((count + 1))
  name=${file#"$folder"/}
  if [ "$(head -c 15 "$file" | tr -d '\0')" = "SQLite format 3" ]; then
    problem "è una libreria: $name"
  fi
  # Senza gli zeri si trovano anche i testi a due byte per lettera.
  found=$(tr -d '\0' <"$file" | grep -aiEo "$phrases" | sort -u | head -3 | tr '\n' ';' || true)
  [ -z "$found" ] || problem "testo sospetto in $name: $found"
done < <(find "$folder" -type f -print0)

if [ "$problems" -gt 0 ]; then
  echo "$target: $problems problemi, non va distribuito" >&2
  exit 1
fi
echo "$target: $count file, nessuna Bibbia e nessun canto"
