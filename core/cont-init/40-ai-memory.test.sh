#!/usr/bin/env bash
# Exercises the ai-memory boot hook through a fake privilege wrapper. The hook
# owns wiring clients together; ai-memory itself owns the TOML merge, so the
# contract here is the clients and flags the boot hook asks it to install.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/40-ai-memory.sh"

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
mkdir -p "$work/bin"
calls="$work/calls"

cat > "$work/bin/chown" <<'SH'
#!/usr/bin/env bash
exit 0
SH

cat > "$work/bin/s6-setuidgid" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
shift
if [ "$1" = "env" ]; then
    shift
fi
while [[ "$1" == *=* ]]; do
    shift
done
printf '%s\n' "$*" >> "$AI_MEMORY_TEST_CALLS"
if [[ "$*" = *" auth enable" && "${AUTH_ENABLE_FAIL:-}" = 1 ]]; then exit 1; fi
SH

# `ai-memory --version`, which the hook asks directly, as root: it reads nothing.
cat > "$work/bin/ai-memory" <<'SH'
#!/usr/bin/env bash
[ "$1" = --version ] || { echo "ai-memory stub: unexpected $*" >&2; exit 2; }
echo "ai-memory ${AI_MEMORY_TEST_VERSION:-3.7.2}"
SH

# The real tar, unless the case asks it to fail making the archive or reading it
# back — the two steps a backup has to pass before the stamp moves.
cat > "$work/bin/tar" <<'SH'
#!/usr/bin/env bash
case "$1" in
    -czf) [ -n "${TAR_FAIL_CREATE:-}" ] && { echo "tar: $TAR_FAIL_CREATE" >&2; exit 2; } ;;
    -tzf) [ -n "${TAR_FAIL_LIST:-}" ] && { echo "tar: $TAR_FAIL_LIST" >&2; exit 2; } ;;
esac
exec /usr/bin/tar "$@"
SH

chmod +x "$work/bin/chown" "$work/bin/s6-setuidgid" "$work/bin/ai-memory" "$work/bin/tar"

run() {
    : > "$calls"
    PATH="$work/bin:$PATH" \
        AI_MEMORY_MARKER="$1" \
        AI_MEMORY_DATA_DIR="$work/data" \
        AI_MEMORY_BACKUP_DIR="$work/backups" \
        AI_MEMORY_REFUSAL="$work/run/ai-memory.refused" \
        AI_MEMORY_TEST_CALLS="$calls" \
        AI_MEMORY_CODEX_CONFIG="$work/codex/config.toml" \
        AI_MEMORY_CODEX_BRIDGE="$work/bridge" \
        bash "$SCRIPT"
}

# A repository that did not opt in must not receive either hooks or MCP
# configuration: a missing marker is a confidentiality boundary, not a setup
# error. This passes before the Codex registration is added.
run "$work/missing-marker"
check "a project without the marker receives no ai-memory wiring" \
    "$(wc -l < "$calls" | tr -d ' ')" "0"

touch "$work/.ai-memory.toml"
run "$work/.ai-memory.toml"
check "authentication is enabled after init and before MCP setup" \
    "$(sed -E 's/^.*--data-dir [^ ]+ //' "$calls" | head -3)" \
    "$(printf '%s\n' init 'auth enable' 'install-mcp --client claude-code --apply')"
check "the existing Claude Code MCP registration remains" \
    "$(grep -c 'install-mcp --client claude-code --apply' "$calls")" "1"
check "an opted-in project also receives a Codex MCP registration" \
    "$(grep -c 'install-mcp --client codex --apply' "$calls")" "1"
check "both MCP registrations request ai-memory's idempotent merge" \
    "$(grep -c 'install-mcp --client .* --apply' "$calls")" "2"
check "c4s: codex's entry is rewritten to the bridge, as the user, right after ai-memory writes it" \
    "$(grep -A1 'install-mcp --client codex --apply' "$calls" | tail -1)" \
    "bash $work/bridge $work/codex/config.toml $work/data"
check "lifecycle hooks remain configured for Claude Code" \
    "$(grep -c 'install-hooks --agent claude-code --apply --capture-mode allowlist --project-strategy repo-root' "$calls")" "1"

# --- the store is backed up before a newer binary serves it (story the-image-
# runs-ai-memory-3-7-2-and-a-store-is-backed-up-before-any-migration-touches-it,
# task j1v.1.1). ai-memory's own `backup` asks the running server, and starting
# 3.7.2's server on a 2.x store is the migration itself, so the hook archives the
# files while nothing has them open. The ways it fails:
#   1. the stamp moves before the archive is verified, and the next boot skips it;
#   2. init or the server touches a store whose backup failed;
#   3. the archives fill the volume, a full copy per version change, unsaid.
stamp="$work/data/.jvsl-ai-memory-version"
refusal="$work/run/ai-memory.refused"
store() { rm -rf "$work/data" "$work/backups" "$work/run"; mkdir -p "$work/data/wiki/p" "$work/data/db"
    echo "a page" > "$work/data/wiki/p/page.md"; echo "index" > "$work/data/db/index.sqlite"; echo "x = 1" > "$work/data/config.toml"; }
archives() { find "$work/backups" -name '*.tar.gz' 2>/dev/null | sort; }

store
out="$(run "$work/.ai-memory.toml" 2>&1)"
check "a store with no stamp, every 2.x store, is archived" "$(archives | wc -l | tr -d ' ')" "1"
check "  named from-to-date" "$(archives | grep -cE '/unstamped-to-3\.7\.2-[0-9]{8}T[0-9]{6}Z\.tar\.gz$')" "1"
check "  holding the wiki, the index and the config" \
    "$(/usr/bin/tar -tzf "$(archives)" | grep -cE '^(\./)?(wiki/p/page\.md|db/index\.sqlite|config\.toml)$')" "3"
check "  then stamped at the binary's version" "$(cat "$stamp")" "3.7.2"
check "  and init runs" "$(grep -c ' init$' "$calls")" "1"
check "3: the boot log names the archive and its size" "$(grep -cE "backed up .* to $work/backups/.*\.tar\.gz \([0-9.]+ ?[KMG]?i?B?" <<<"$out")" "1"
check "  and no refusal" "$([ -e "$refusal" ] && echo yes || echo no)" "no"

run "$work/.ai-memory.toml" > /dev/null 2>&1
check "a store already stamped at the binary's version is not archived again" "$(archives | wc -l | tr -d ' ')" "1"

AI_MEMORY_TEST_VERSION=3.8.0 run "$work/.ai-memory.toml" > /dev/null 2>&1
check "a newer binary archives it again, from the stamp's version" "$(archives | grep -c '/3\.7\.2-to-3\.8\.0-')" "1"
check "  and moves the stamp" "$(cat "$stamp")" "3.8.0"

store
TAR_FAIL_CREATE='No space left on device' run "$work/.ai-memory.toml" > /dev/null 2>&1 || true
check "1: an archive that cannot be written leaves no stamp" "$([ -e "$stamp" ] && echo yes || echo no)" "no"
check "2:   and init does not run, so nothing touches the store" "$(grep -c ' init$' "$calls" || true)" "0"
check "  and a refusal naming the store, the path and the reason" \
    "$(grep -c "$work/data" "$refusal") $(grep -c "$work/backups/unstamped-to-3.7.2-" "$refusal") $(grep -c 'No space left on device' "$refusal")" "1 1 1"
check "  and no partial archive left behind" "$(archives | wc -l | tr -d ' ')" "0"

store
TAR_FAIL_LIST='unexpected end of file' run "$work/.ai-memory.toml" > /dev/null 2>&1 || true
check "1: an archive that does not read back leaves no stamp" "$([ -e "$stamp" ] && echo yes || echo no)" "no"
check "2:   and init does not run" "$(grep -c ' init$' "$calls" || true)" "0"
check "  and the refusal says it did not read back" "$(grep -c 'unexpected end of file' "$refusal")" "1"

run "$work/.ai-memory.toml" > /dev/null 2>&1
check "the next boot that can archive it does, and clears the refusal" \
    "$([ -e "$refusal" ] && echo yes || echo no) $(cat "$stamp")" "no 3.7.2"

rm -rf "$work/data" "$work/backups" "$work/run"
run "$work/.ai-memory.toml" > /dev/null 2>&1
check "a project with no store yet has nothing to archive, and is stamped" \
    "$(archives | wc -l | tr -d ' ') $(cat "$stamp")" "0 3.7.2"

AUTH_ENABLE_FAIL=1 run "$work/.ai-memory.toml" >/dev/null 2>&1 || true
check "failed authentication setup parks the service" \
    "$(grep -c 'could not enable bearer authentication' "$refusal" 2>/dev/null || true)" "1"
check "failed authentication setup leaves client configuration alone" \
    "$(grep -c 'install-mcp' "$calls" || true)" "0"

exit "$failures"
