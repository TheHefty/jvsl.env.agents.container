#!/usr/bin/env bash
# fetch-agy.sh <arch> <dest>: installs the Antigravity CLI (`agy`) at <dest>
# from Google's manifest for linux_<arch>, checking the archive against the
# sha512 the manifest gives (story agy-is-installed-from-google-s-manifest-and-
# runs-sandboxed-keeping-its-login, task 6ol.1.2).
#
# Run once by core/Dockerfile.frag, as root, at build time; never shipped into
# the image. <arch> is Docker's name for it — `dpkg --print-architecture`,
# amd64 or arm64 — which is what Google's manifest is named by: linux_x64.json
# and linux_x86_64.json are 404, linux_amd64.json is the one (spike 6ol.1.1).
#
# **No remote script runs, and `agy install` is not run**: it edits shell
# profiles, and the image puts the binary on PATH itself. Not pinned to a
# version, like the other agent CLIs here (core/Dockerfile.frag, "unpinned"):
# the manifest names the current release, and its sha512 is what makes a
# replaced asset fail the build instead of installing. Every failure names the
# URL it was about, and a differing hash names both.
#
# AGY_MANIFEST_BASE is for the test beside this file, which serves a manifest
# and an archive of its own as file:// URLs.
set -euo pipefail

arch="${1:?usage: fetch-agy.sh <arch> <dest>}"
dest="${2:?usage: fetch-agy.sh <arch> <dest>}"
base="${AGY_MANIFEST_BASE:-https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests}"
manifest_url="$base/linux_$arch.json"

refuse() { echo "fetch-agy: refused: $*" >&2; exit 1; }
fetch() { curl -fsSL --retry 5 --retry-all-errors --retry-delay 5 --connect-timeout 15 "$@"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

err="$(fetch "$manifest_url" -o "$work/manifest.json" 2>&1)" \
    || refuse "could not read agy's manifest at $manifest_url: $err"
read_field() { jq -er --arg k "$1" '.[$k] | select(type == "string" and . != "")' "$work/manifest.json" 2>/dev/null; }
url="$(read_field url)" && want="$(read_field sha512)" && version="$(read_field version)" \
    || refuse "agy's manifest at $manifest_url is not JSON with a version, a url and a sha512: $(head -c 200 "$work/manifest.json")"

err="$(fetch "$url" -o "$work/agy.tar.gz" 2>&1)" \
    || refuse "could not download agy $version from $url, which $manifest_url names: $err"
got="$(sha512sum "$work/agy.tar.gz" | cut -d' ' -f1)"
[ "$got" = "$want" ] \
    || refuse "the archive at $url has sha512 $got, and $manifest_url says $want. Nothing was installed."

held="$(tar -tzf "$work/agy.tar.gz" 2>&1)" || refuse "the archive at $url is not a gzipped tar: $held"
grep -qxE '(\./)?antigravity' <<<"$held" \
    || refuse "the archive at $url holds no ./antigravity, so nothing was installed. It holds: $(head -n 5 <<<"$held" | paste -sd' ' -)"
mkdir -p "$work/x"
tar -xzf "$work/agy.tar.gz" -C "$work/x"
install -m 0755 "$work/x/antigravity" "$dest"
echo "fetch-agy: installed agy $version from $url at $dest"
