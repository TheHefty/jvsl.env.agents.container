#!/usr/bin/env bash
# Turns codex's ai-memory entry into ai-memory's stdio bridge (debt c4s, task
# c4s.1). Run by core/cont-init/40-ai-memory.sh, as the user, right after
# `ai-memory install-mcp --client codex --apply`, on every boot.
#
#   codex-mcp-bridge.sh <codex config.toml> <ai-memory data dir>
#
# **Why.** The entry ai-memory 3.7.2 writes for codex reaches the server over
# HTTP and takes its bearer token from a variable, bearer_token_env_var, and
# its installer has no option to write anything else. So core/bin/codex.sh
# read the token file and handed it into the jail as AI_MEMORY_AUTH_TOKEN, in
# the environment of the wrapper, ai-jail, codex and every command codex ran —
# against "hand it over as a file, never as a variable". The bridge reads the
# token from the store itself, as Claude's already does, so no variable
# carries it. --no-session-id because codex is not Claude Code: without it the
# bridge refuses to start for want of CLAUDE_CODE_SESSION_ID.
#
# Only the [mcp_servers.ai-memory] table is touched: its url, its variable and
# any headers or env table go, command and args come in, and everything else —
# its approval modes, the developer's other servers and settings — is copied
# as it was. A file with no such entry, or one whose entry names no URL to
# bridge to, is refused and left as it is.
set -euo pipefail

config="${1:?usage: codex-mcp-bridge.sh <codex config.toml> <ai-memory data dir>}"
data_dir="${2:?usage: codex-mcp-bridge.sh <codex config.toml> <ai-memory data dir>}"

refuse() {
    echo "codex-mcp-bridge: $*; codex's ai-memory entry was not changed." >&2
    exit 1
}

[[ -f "$config" ]] || refuse "there is no codex config at $config"
grep -qx '\[mcp_servers\.ai-memory\]' "$config" || refuse "$config has no [mcp_servers.ai-memory] entry"

# The URL ai-memory wrote, or, on a file already rewritten, the one its bridge names.
url="$(awk '
    /^\[/ { inside = ($0 == "[mcp_servers.ai-memory]") ; next }
    inside && /^url[ \t]*=/ { sub(/^url[ \t]*=[ \t]*"/, ""); sub(/".*$/, ""); print; exit }
    inside && /^args[ \t]*=/ { if (match($0, /"--server-url", "[^"]*"/)) { s = substr($0, RSTART, RLENGTH); sub(/^"--server-url", "/, "", s); sub(/"$/, "", s); print s; exit } }
' "$config")"
[[ -n "$url" ]] || refuse "the [mcp_servers.ai-memory] entry in $config names no URL to bridge to"
case "$url$data_dir" in *'"'*|*'\'*) refuse "the URL or the data directory holds a quote or a backslash" ;; esac

tmp="$(mktemp "$config.XXXXXX")"
trap 'rm -f "$tmp"' EXIT
awk -v url="$url" -v data_dir="$data_dir" '
    /^\[/ {
        drop = ($0 == "[mcp_servers.ai-memory.http_headers]" || $0 == "[mcp_servers.ai-memory.env]")
        inside = ($0 == "[mcp_servers.ai-memory]")
        if (drop) next
        print
        if (inside) {
            print "command = \"ai-memory\""
            printf "args = [\"mcp-bridge\", \"--no-session-id\", \"--server-url\", \"%s\", \"--data-dir\", \"%s\"]\n", url, data_dir
        }
        next
    }
    drop { next }
    inside && /^(url|bearer_token_env_var|command|args|env|env_vars|http_headers|env_http_headers)[ \t]*=/ { next }
    { print }
' "$config" > "$tmp"
chmod --reference="$config" "$tmp"
mv -f "$tmp" "$config"
trap - EXIT
echo "codex-mcp-bridge: codex reaches ai-memory through its stdio bridge at $url, which reads the token from $data_dir; no variable carries it"
