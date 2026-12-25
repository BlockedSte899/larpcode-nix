#!/usr/bin/env bash
# Rebuild release.json for a LarpCode release.
#
# Usage: ./update-release.sh vX.Y.Z
#
# Reads the release assets (CLI binaries from the upstream LarpCode release and
# the desktop AppImage from this repository's "desktop-vX.Y.Z" release),
# computes their SRI hashes with Nix, and writes release.json. Missing assets
# are written as null so the package fails with a clear message instead of a
# wrong hash. Needs: curl, nix (flakes), jq.
#
# Optional environment variables:
#   UPSTREAM_REPO  owner/repo that hosts the upstream CLI binaries
#                  (default: Tazmyan/LarpCode)
#   DESKTOP_REPO   owner/repo that hosts the desktop AppImage
#                  (default: BlockedSte899/larpcode-nix)
#   DESKTOP_TAG    release tag in DESKTOP_REPO (default: desktop-vX.Y.Z)
set -euo pipefail

tag="${1:?usage: update-release.sh vX.Y.Z}"
version="${tag#v}"
upstream_repo="${UPSTREAM_REPO:-Tazmyan/LarpCode}"
desktop_repo="${DESKTOP_REPO:-BlockedSte899/larpcode-nix}"
desktop_tag="${DESKTOP_TAG:-desktop-${tag}}"
base="https://github.com/${upstream_repo}/releases/download/${tag}"
desktop_base="https://github.com/${desktop_repo}/releases/download/${desktop_tag}"
out="release.json"

# Print a JSON string with the SRI hash, or null when the asset is missing.
prefetch() {
  local url="$1" hash
  if ! curl -fsIL --retry 5 --retry-delay 5 "$url" > /dev/null; then
    echo "null"
    return 0
  fi
  hash="$(nix store prefetch-file --json --hash-type sha256 "$url" | jq -r .hash)"
  printf '"%s"' "$hash"
}

cli_x64="$(prefetch "${base}/larpcode-linux-x64")"
cli_arm64="$(prefetch "${base}/larpcode-linux-arm64")"
desktop_x64="$(prefetch "${desktop_base}/larpcode-desktop-linux-x86_64.AppImage")"

cat > "$out" <<EOF
{
  "version": "${version}",
  "assets": {
    "cli": {
      "x86_64-linux": {
        "url": "${base}/larpcode-linux-x64",
        "hash": ${cli_x64}
      },
      "aarch64-linux": {
        "url": "${base}/larpcode-linux-arm64",
        "hash": ${cli_arm64}
      }
    },
    "desktop": {
      "x86_64-linux": {
        "url": "${desktop_base}/larpcode-desktop-linux-x86_64.AppImage",
        "hash": ${desktop_x64}
      }
    }
  }
}
EOF

echo "Wrote ${out} for v${version}"
