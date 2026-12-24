#!/usr/bin/env bash
# Build the fork's release archives. Publishes only with --publish. See FORK.md.
set -euo pipefail

REPO="${FORK_REPO:-alleneubank/playwriter}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

PUBLISH=false
case "${1:-}" in
  '') ;;
  --publish) PUBLISH=true ;;
  *) echo "usage: scripts/release-fork.sh [--publish]" >&2; exit 2 ;;
esac

[[ -z "$(git status --porcelain)" ]] || { echo "dirty tree: commit or remove changes first" >&2; exit 1; }
# Test runs leave ignored files in src, which the package would include.
LEFTOVERS="$(git ls-files --others --ignored --exclude-standard playwriter/src)"
[[ -z "$LEFTOVERS" ]] || { printf 'remove test output first:\n%s\n' "$LEFTOVERS" >&2; exit 1; }

BASE="$(node -p "require('./playwriter/package.json').version")"
[[ "$BASE" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "not a stable base version: $BASE" >&2; exit 1; }
git merge-base --is-ancestor "playwriter@$BASE" HEAD || { echo "HEAD does not contain playwriter@$BASE" >&2; exit 1; }
VERSION="${BASE}-fork.$(date -u +%Y%m%d).g$(git rev-parse --short=9 HEAD)"
TAG="v${VERSION}"
DIST="$ROOT/dist/fork-release"
rm -rf "$DIST"
mkdir -p "$DIST"

export pnpm_config_verify_deps_before_run=false
pnpm --filter playwriter build
(cd playwriter && pnpm pack --pack-destination "$DIST" >/dev/null)
PACKAGE="$DIST/playwriter-$BASE.tgz"
# Dependencies published in the last day are left out, as mise does for third-party tools.
BEFORE="$(node -p 'new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString()')"

archive() { # npm_os npm_cpu native_file_pattern
  local stage="$DIST/stage-$1-$2"
  mkdir -p "$stage"
  echo '{"private":true}' > "$stage/package.json"
  (cd "$stage" && npm install --silent --no-audit --no-fund --ignore-scripts --before="$BEFORE" \
    --os="$1" --cpu="$2" --libc=glibc "$PACKAGE")
  # Stamped here, not in tracked source: --version, /version and the relay restart check read it.
  VERSION="$VERSION" node -e '
    const fs = require("node:fs")
    const file = process.argv[1]
    const pkg = JSON.parse(fs.readFileSync(file, "utf8"))
    fs.writeFileSync(file, JSON.stringify({ ...pkg, version: process.env.VERSION }, null, 2) + "\n")
  ' "$stage/node_modules/playwriter/package.json"
  printf '%s\n' '#!/usr/bin/env node' "import('./node_modules/playwriter/bin.js')" > "$stage/playwriter"
  chmod 755 "$stage/playwriter"

  local addons
  addons="$(find "$stage/node_modules" -name '*.node' -type f)"
  [[ -n "$addons" ]] || { echo "$1-$2: no native image library" >&2; exit 1; }
  while IFS= read -r addon; do
    file -b "$addon" | grep -qE "$3" || { echo "$1-$2: wrong platform: $addon" >&2; exit 1; }
  done <<< "$addons"

  COPYFILE_DISABLE=1 tar -C "$stage" -czf "$DIST/playwriter-$1-$2.tar.gz" playwriter package.json node_modules
}
archive darwin arm64 'Mach-O 64-bit.*arm64'
archive linux x64 'ELF 64-bit.*x86-64'
(cd "$DIST" && shasum -a 256 playwriter-darwin-arm64.tar.gz playwriter-linux-x64.tar.gz > checksums.txt)

if [[ "$PUBLISH" != true ]]; then
  echo "dry run: $TAG built in $DIST"
  exit 0
fi

FORK_REMOTE="${FORK_REMOTE:?set FORK_REMOTE to the publishing remote}"
git tag -a "$TAG" -m "fork release $VERSION"
git push "$FORK_REMOTE" "refs/tags/$TAG"
gh release create "$TAG" --repo "$REPO" --verify-tag --prerelease --title "$VERSION" \
  --notes "Upstream playwriter $BASE plus the changes listed in FORK.md at this tag." \
  "$DIST/playwriter-darwin-arm64.tar.gz" "$DIST/playwriter-linux-x64.tar.gz" "$DIST/checksums.txt"
