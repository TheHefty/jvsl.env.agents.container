#!/usr/bin/env bash
# Exercises core/build/fetch-agy.sh, the real script, against a manifest and an
# archive this test makes, served as file:// URLs (story agy-is-installed-from-
# google-s-manifest-and-runs-sandboxed-keeping-its-login, task 6ol.1.2).
#
# Google publishes agy as a manifest per platform — {version, url, sha512} —
# naming a versioned archive. The image installs from it with no remote script
# and without `agy install`, which edits shell profiles. The ways it fails:
#   1. an archive whose sha512 differs from the manifest's is installed anyway,
#      or leaves a binary behind;
#   2. a manifest that cannot be read, or holds no url or sha512, fails the build
#      without naming the URL, and the reader rediscovers it from curl's words;
#   3. the archive changes shape — no ./antigravity in it — and something else is
#      installed as agy, or nothing is, quietly.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/fetch-agy.sh"

failures=0
check() {
    if [ "$2" = "$3" ]; then
        echo "ok   $1"
    else
        echo "FAIL $1"
        echo "     expected: $3"
        echo "     got:      $2"
        failures=$((failures + 1))
    fi
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/payload" "$work/manifests" "$work/dest"
printf '#!/bin/sh\necho 9.9.9\n' > "$work/payload/antigravity"
chmod +x "$work/payload/antigravity"
tar -czf "$work/cli_linux_x64.tar.gz" -C "$work/payload" ./antigravity
sha="$(sha512sum "$work/cli_linux_x64.tar.gz" | cut -d' ' -f1)"
archive_url="file://$work/cli_linux_x64.tar.gz"
manifest() { # manifest <json> — the amd64 manifest
    printf '%s\n' "$1" > "$work/manifests/linux_amd64.json"
}
run() {
    rm -f "$work/dest/agy"
    AGY_MANIFEST_BASE="file://$work/manifests" bash "$SCRIPT" amd64 "$work/dest/agy" > "$work/out" 2>&1 && echo 0 || echo $?
}

manifest "{\"version\":\"9.9.9\",\"url\":\"$archive_url\",\"sha512\":\"$sha\"}"
check "the archive the manifest names, with its sha512, is installed" "$(run)" "0"
check "  at the destination, and it runs" "$("$work/dest/agy")" "9.9.9"
check "  executable by everyone, writable by its owner alone" "$(stat -c %a "$work/dest/agy")" "755"
check "  saying the version and where it came from" "$(grep -c "installed agy 9.9.9 from $archive_url" "$work/out")" "1"

bad="$(printf '0%.0s' $(seq 1 128))"
manifest "{\"version\":\"9.9.9\",\"url\":\"$archive_url\",\"sha512\":\"$bad\"}"
check "1: an archive whose sha512 differs fails" "$(run)" "1"
check "1:   installing nothing" "$([ -e "$work/dest/agy" ] && echo yes || echo no)" "no"
check "1:   naming the archive's URL and both hashes" \
    "$(grep -c "$archive_url" "$work/out") $(grep -c "$bad" "$work/out") $(grep -c "$sha" "$work/out")" "1 1 1"

rm -f "$work/manifests/linux_amd64.json"
check "2: a manifest that cannot be read fails" "$(run)" "1"
check "2:   naming its URL" "$(grep -c "file://$work/manifests/linux_amd64.json" "$work/out")" "1"

manifest '{"version":"9.9.9"}'
check "2: a manifest with no url or sha512 fails" "$(run)" "1"
check "2:   naming its URL" "$(grep -c "file://$work/manifests/linux_amd64.json" "$work/out")" "1"
manifest 'not json at all'
check "2: a manifest that is not JSON fails, naming its URL" \
    "$(run) $(grep -c "file://$work/manifests/linux_amd64.json" "$work/out")" "1 1"

mkdir -p "$work/other"; printf 'x\n' > "$work/other/README"
tar -czf "$work/other.tar.gz" -C "$work/other" ./README
osha="$(sha512sum "$work/other.tar.gz" | cut -d' ' -f1)"
manifest "{\"version\":\"9.9.9\",\"url\":\"file://$work/other.tar.gz\",\"sha512\":\"$osha\"}"
check "3: an archive with no ./antigravity fails" "$(run)" "1"
check "3:   installing nothing, and saying what it held" \
    "$([ -e "$work/dest/agy" ] && echo yes || echo no) $(grep -c 'README' "$work/out")" "no 1"

if [ "$failures" -gt 0 ]; then
    echo "fetch-agy.test: $failures failure(s)"
    exit 1
fi
echo "fetch-agy.test: agy is installed from the archive Google's manifest names, only when its sha512 matches; an unreadable or incomplete manifest, a differing hash and an archive of another shape fail naming the URL."
