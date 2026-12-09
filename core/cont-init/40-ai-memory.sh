#!/usr/bin/env bash
# custom-cont-init.d script: runs as root, before s6-overlay drops privileges
# to 'abc'. Registers ai-memory with the Claude Code and Codex CLIs — the MCP server and
# the lifecycle hooks — for a project that opted in.
#
# This has to happen on every boot rather than once at build time, for the same
# reason the android stack's AVD seeding does: everything it writes lands under
# /config, which is a named volume Docker seeds from the image only on its
# *first* mount. Anything baked during `docker build` is shadowed the moment a
# real volume mounts over it, and a volume that already exists would never see
# a later image's version at all.
#
# It runs before the s6 services start, which is the order that matters:
# `ai-memory init` lays out the data directory that svc-ai-memory then serves.
set -euo pipefail

# The override exists for isolated hook tests. Production leaves it unset, so
# the opt-in boundary remains the repository marker under /config/workspace.
MARKER="${AI_MEMORY_MARKER:-/config/workspace/.ai-memory.toml}"
DATA_DIR="${AI_MEMORY_DATA_DIR:-/config/ai-memory}"

[ -f "$MARKER" ] || exit 0

BACKUP_DIR="${AI_MEMORY_BACKUP_DIR:-/config/ai-memory-backups}"
REFUSAL="${AI_MEMORY_REFUSAL:-/run/jvsl/ai-memory.refused}"
STAMP="$DATA_DIR/.jvsl-ai-memory-version"

# **The store is archived before a newer binary serves it** (story the-image-
# runs-ai-memory-3-7-2-and-a-store-is-backed-up-before-any-migration-touches-
# it, task j1v.1.1). A version of ai-memory may migrate the store on its first
# start, and an older binary then opens the migrated store and writes into it
# without understanding it; going back means restoring an archive taken before.
#
# With tar, here, rather than `ai-memory backup`: measured on 2.0.1 and 3.7.2,
# `backup` asks the running server and fails with no server, and starting a
# newer server on an older store is the migration itself. This runs before the
# s6 services, so nothing has the store open: the files are what there is.
#
# The stamp is the version that last served the store, written only once its
# archive is written *and* read back, so a boot that could not verify one
# archives again next time. A store with no stamp — every one 2.x wrote — is
# archived. When the archive fails, the reason goes in $REFUSAL, which
# svc-ai-memory reads and parks on, and nothing below touches the store: not
# init, not the server. A refusal from an earlier boot is cleared first, so a
# boot that can archive it starts the server again.
#
# Undone by stopping the container, putting the older image back, and
# extracting the archive over an emptied $DATA_DIR. Each is a full copy of the
# store, once per version change, outside it; the line below gives its size,
# and deleting old ones is the developer's call.
mkdir -p "$(dirname "$REFUSAL")"
rm -f "$REFUSAL"
refuse() {
    printf '%s\n' "$*" > "$REFUSAL"
    echo "40-ai-memory: refused: $*" >&2
    exit 0
}
version="$(ai-memory --version 2>&1 | awk 'NR == 1 { print $2 }')"
[ -n "$version" ] || refuse "the installed ai-memory did not say its version, so whether the store at $DATA_DIR needs a backup cannot be told; it is not served."
stamped="$(cat "$STAMP" 2>/dev/null || true)"
contents=()
for entry in wiki db raw config.toml; do
    [ -e "$DATA_DIR/$entry" ] && contents+=("$entry")
done
if [ "${#contents[@]}" -gt 0 ] && [ "$stamped" != "$version" ]; then
    mkdir -p "$BACKUP_DIR"
    archive="$BACKUP_DIR/${stamped:-unstamped}-to-$version-$(date -u +%Y%m%dT%H%M%SZ).tar.gz"
    if ! err="$(tar -czf "$archive" -C "$DATA_DIR" "${contents[@]}" 2>&1)"; then
        rm -f "$archive"
        refuse "the store $DATA_DIR was not backed up to $archive, so ai-memory $version will not serve it: $err"
    fi
    if ! err="$(tar -tzf "$archive" 2>&1 >/dev/null)"; then
        refuse "the store $DATA_DIR was backed up to $archive, but the archive does not read back, so ai-memory $version will not serve it: $err"
    fi
    chown abc:abc "$BACKUP_DIR" "$archive"
    echo "40-ai-memory: backed up $DATA_DIR to $archive ($(du -h "$archive" | cut -f1)) before ai-memory $version serves it (it was ${stamped:-never stamped, written by 2.x})"
fi

mkdir -p "$DATA_DIR"
printf '%s\n' "$version" > "$STAMP"
chown -R abc:abc "$DATA_DIR"

# As 'abc', not root: these commands write into $DATA_DIR and into
# CLAUDE_CONFIG_DIR (/config/.claude), and root-owned files there break the
# user the container actually runs as. `init` without --force leaves an
# existing config.toml alone, so a re-run on every boot is a no-op.
if ! s6-setuidgid abc env HOME=/config ai-memory --data-dir "$DATA_DIR" init; then
    refuse "could not initialize the store at $DATA_DIR; it is not served."
fi
# A new store already has its token. Existing stores may still allow
# unauthenticated requests, so enable auth before any service can start.
if ! s6-setuidgid abc env HOME=/config ai-memory --data-dir "$DATA_DIR" auth enable; then
    refuse "could not enable bearer authentication for $DATA_DIR; it is not served."
fi

# --apply is idempotent and keeps unrelated entries, so re-running is safe.
#
# --capture-mode allowlist inverts the default: a repository *without* a
# .ai-memory.toml marker emits no lifecycle event at all, dropped by the native
# hook before anything reaches the spool or the server. Forgetting a marker
# then costs recall rather than confidentiality, which is the right way round
# for a tool that captures prompts and tool excerpts.
#
# --project-strategy repo-root resolves the project from the main git repo root
# instead of basename($cwd), so subdirectories and linked worktrees of one
# monorepo share a single project identity — which is what a monorepo template
# wants by default.
# auth enable updates existing registrations. Install the Claude bridge
# explicitly as well, so a fresh home receives it on the first boot.
s6-setuidgid abc env HOME=/config ai-memory --data-dir "$DATA_DIR" \
    install-mcp --client claude-code --apply

s6-setuidgid abc env HOME=/config ai-memory --data-dir "$DATA_DIR" \
    install-mcp --client codex --apply

# ai-memory 3.7.2 writes codex an HTTP entry whose token comes from a variable,
# AI_MEMORY_AUTH_TOKEN, and has no option to write anything else. Rewritten to
# its stdio bridge, which reads the token file as Claude's does, no variable
# carries it (debt c4s). A refusal is said and the boot goes on: codex then
# reaches no memory, which its own MCP status shows, rather than a token.
CODEX_CONFIG="${AI_MEMORY_CODEX_CONFIG:-/config/.codex/config.toml}"
CODEX_BRIDGE="${AI_MEMORY_CODEX_BRIDGE:-/usr/local/lib/codex-mcp-bridge.sh}"
s6-setuidgid abc bash "$CODEX_BRIDGE" "$CODEX_CONFIG" "$DATA_DIR" \
    || echo "40-ai-memory: codex's ai-memory entry is not the bridge; codex has no memory until the next boot rewrites it"

s6-setuidgid abc env HOME=/config ai-memory --data-dir "$DATA_DIR" \
    install-hooks --agent claude-code --apply \
    --capture-mode allowlist \
    --project-strategy repo-root
