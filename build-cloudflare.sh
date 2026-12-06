#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
repo_root="$PWD"
engine="$repo_root/engine"
upstream=0497b3c38d94a569b322bd4ec681db4a42922cac

if [ -e "$engine" ]; then
  echo "Build in a fresh checkout. The engine directory already exists." >&2
  exit 1
fi

git init -q "$engine"
git -C "$engine" fetch --depth=1 https://github.com/librecorsa/librecorsa.git "$upstream"
git -C "$engine" checkout --detach FETCH_HEAD
while IFS= read -r line; do
  printf '%s' "$line" | base64 --decode
done < pesisir.patch.gz.b64 | gzip -dc | git -C "$engine" apply --index

cd "$engine"
export NEXT_PUBLIC_BASE_PATH=
export NEXT_TELEMETRY_DISABLED=1
npm ci
npm run build

test -s out/index.html
test -s out/play/index.html
test -s out/tracks/pesisir_kuantan/track_data.json

mkdir -p out/source
tree=$(git write-tree)
git archive --format=tar.gz --prefix=Pesisir_GP_source/ "$tree" -- . \
  ':(exclude)public/press' ':(exclude)test-content' ':(exclude)docs' \
  ':(exclude)docs-site' ':(exclude)android' ':(exclude)apple' \
  ':(exclude)launcher' ':(exclude)scripts/site/launcher-art' \
  > out/source/pesisir-web-source.tar.gz
cp LICENSE CREDITS.md THIRD_PARTY_NOTICES.md out/source/
cat > out/source/index.html <<'EOF'
<!doctype html><html lang="en"><meta charset="utf-8"><title>Pesisir GP source</title>
<h1>Pesisir GP source</h1><p>Based on LibreCorsa by Alp Yalay and contributors.</p>
<ul><li><a href="pesisir-web-source.tar.gz">Download corresponding web source</a></li>
<li><a href="LICENSE">Licence</a></li><li><a href="CREDITS.md">Credits</a></li>
<li><a href="THIRD_PARTY_NOTICES.md">Third-party notices</a></li></ul>
<p><a href="../">Back to Pesisir GP</a></p></html>
EOF

oversized=$(find out -type f -size +26214400c -print -quit)
if [ -n "$oversized" ]; then
  printf 'Cloudflare Pages asset exceeds 25 MiB: %s\n' "$oversized" >&2
  exit 1
fi
