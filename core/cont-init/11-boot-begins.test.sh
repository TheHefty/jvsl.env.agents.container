#!/usr/bin/env bash
# Drives the real 11-boot-begins.sh with the real decisions.sh (task djy.2.1):
# each boot writes one marker line, which jvsl-decisions groups by.
#
#   1. no marker, or one written as root that the reaper cannot append after;
#   2. the release missing from it, or a missing release file taken for a crash;
#   3. a log that cannot be written stops the boot.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOK="$HERE/11-boot-begins.sh"

failures=0
check() {
    if [ "$2" = "$3" ]; then echo "ok   $1"; else
        echo "FAIL $1"; echo "     expected: $3"; echo "     got:      $2"; failures=$((failures + 1)); fi
}

work="$(mktemp -d)"
trap 'chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"' EXIT
mkdir -p "$work/bin"
cat > "$work/bin/s6-setuidgid" <<'SH'
#!/usr/bin/env bash
echo "as $1: ${*:2}" >> "$CALLS"
shift
exec "$@"
SH
chmod +x "$work/bin/s6-setuidgid"
export CALLS="$work/calls"; : > "$CALLS"
log="$work/state/jvsl/decisions.log"
printf '2.4.0\n' > "$work/release"
boot() { PATH="$work/bin:$PATH" DECISIONS_LIB="$HERE/../decisions/decisions.sh" DECISIONS_LOG="$log" \
    JVSL_RELEASE_FILE="$work/release" bash "$HOOK" && echo booted; }

out="$(boot)" || true
check "the boot goes on" "$out" "booted"
check "1: one marker line, with the release" \
    "$(grep -cE '^[0-9TZ:-]+ boot: the container started \(release 2\.4\.0\)$' "$log")" "1"
check "1: written as abc" "$(grep -c '^as abc: tee -a' "$CALLS")" "1"
boot > /dev/null || true
check "1: a second boot, a second marker" "$(grep -c ' boot: ' "$log")" "2"

rm -f "$work/release"
out="$(boot)" || true
check "2: an image with no release file still marks the boot, saying so" \
    "$out $(tail -n 1 "$log" | grep -c 'release unrecorded')" "booted 1"

mkdir -p "$work/state/jvsl"; chmod u+w "$work/state/jvsl"; rm -f "$log"; chmod a-w "$work/state/jvsl"
out="$(boot 2>/dev/null)" || true
check "3: a log that cannot be written does not stop the boot" "$out" "booted"

out="$(PATH="$work/bin:$PATH" DECISIONS_LIB="$work/absent.sh" DECISIONS_LOG="$log" JVSL_RELEASE_FILE="$work/release" \
    bash "$HOOK" 2>/dev/null && echo booted)" || true
check "3: nor does a missing helper" "$out" "booted"

if [ "$failures" -gt 0 ]; then
    echo "11-boot-begins.test: $failures failure(s)"
    exit 1
fi
echo "11-boot-begins.test: each boot marks the log once, with its release, and never stops the boot."
