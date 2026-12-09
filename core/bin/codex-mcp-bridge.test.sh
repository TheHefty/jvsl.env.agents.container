#!/usr/bin/env bash
# Exercises core/bin/codex-mcp-bridge.sh, the real script, on the entry
# ai-memory 3.7.2's `install-mcp --client codex --apply` writes (debt c4s,
# task c4s.1). That entry reaches ai-memory over HTTP with
# bearer_token_env_var, so the token had to ride into the jail as a variable;
# rewritten, codex starts ai-memory's stdio bridge, which reads the token file
# itself.
#
# The three ways this fails worst, each held here:
#   1. the rewrite breaks codex's config.toml — another server or setting lost,
#      or a file codex cannot parse — and codex stops starting;
#   2. the entry still names a variable or a header to carry the token, or is
#      left half HTTP and half bridge;
#   3. the bridge it names cannot start: without --no-session-id it refuses
#      outside Claude Code, and without --data-dir it reads no token.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/codex-mcp-bridge.sh"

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
config="$work/config.toml"

# What ai-memory 3.7.2 writes, measured on 2026-12-08, between two of the
# developer's own settings that must survive.
installed() {
    cat > "$config" <<'EOF'
model = "gpt-5.5"

[mcp_servers.other]
url = "http://127.0.0.1:9/mcp"
bearer_token_env_var = "OTHER_TOKEN"

[mcp_servers.ai-memory]
url = "http://127.0.0.1:49374/mcp"
default_tools_approval_mode = "approve"
bearer_token_env_var = "AI_MEMORY_AUTH_TOKEN"

[mcp_servers.ai-memory.http_headers]
Authorization = "Bearer not-a-real-token"

[mcp_servers.ai-memory.tools.memory_delete_page]
approval_mode = "prompt"

[mcp_servers.ai-memory.tools.memory_write_pages_batch]
approval_mode = "prompt"

[projects."/config/workspace"]
trust_level = "trusted"
EOF
}

toml() {  # python expression over the parsed file
    python3 -c "import sys, tomllib; d = tomllib.load(open(sys.argv[1], 'rb')); print($2)" "$config"
}

installed
before_mode="$(stat -c %a "$config")"
rc=0; out="$(bash "$SCRIPT" "$config" /config/ai-memory 2>&1)" || rc=$?
check "the entry is rewritten" "$rc" "0"
check "and the script says what it did" "$(printf '%s\n' "$out" | grep -c 'bridge')" "1"

# --- 1: nothing else in the file changes, and it still parses -----------------
check "1: the file still parses" "$(toml "$config" "'ok'")" "ok"
check "1: the developer's other server is untouched, its variable with it" \
    "$(toml "$config" "d['mcp_servers']['other']")" \
    "{'url': 'http://127.0.0.1:9/mcp', 'bearer_token_env_var': 'OTHER_TOKEN'}"
check "1: and their other settings" \
    "$(toml "$config" "(d['model'], d['projects']['/config/workspace'])")" \
    "('gpt-5.5', {'trust_level': 'trusted'})"
check "1: the per-tool approval modes ai-memory chose are kept" \
    "$(toml "$config" "(d['mcp_servers']['ai-memory']['default_tools_approval_mode'], sorted(d['mcp_servers']['ai-memory']['tools']))")" \
    "('approve', ['memory_delete_page', 'memory_write_pages_batch'])"
check "1: the file keeps its mode" "$(stat -c %a "$config")" "$before_mode"

# --- 2: no variable, no header, no URL left in the entry ----------------------
check "2: the entry names no variable, header or URL" \
    "$(toml "$config" "sorted(k for k in d['mcp_servers']['ai-memory'] if k in ('url', 'bearer_token_env_var', 'http_headers', 'env', 'env_vars'))")" "[]"
check "2: no token is left anywhere in the file" "$(grep -c 'not-a-real-token\|AI_MEMORY_AUTH_TOKEN' "$config")" "0"

# --- 3: the bridge it names is one that starts for codex ----------------------
check "3: codex starts ai-memory's session-less bridge, on the URL ai-memory wrote, reading the store" \
    "$(toml "$config" "(d['mcp_servers']['ai-memory']['command'], d['mcp_servers']['ai-memory']['args'])")" \
    "('ai-memory', ['mcp-bridge', '--no-session-id', '--server-url', 'http://127.0.0.1:49374/mcp', '--data-dir', '/config/ai-memory'])"

# --- every boot runs it again, after install-mcp rewrote the entry ------------
first="$(cat "$config")"
bash "$SCRIPT" "$config" /config/ai-memory > /dev/null
check "a second run changes nothing" "$(cat "$config")" "$first"
installed
bash "$SCRIPT" "$config" /config/ai-memory > /dev/null
check "and after install-mcp writes the HTTP entry again, it ends the same" "$(cat "$config")" "$first"

# --- what it refuses to touch -------------------------------------------------
rm -f "$config"
rc=0; out="$(bash "$SCRIPT" "$config" /config/ai-memory 2>&1)" || rc=$?
check "no config file: refused, naming it, and none is written" \
    "$rc $(printf '%s\n' "$out" | grep -c "$config") $([ -e "$config" ] && echo written || echo none)" "1 1 none"
printf 'model = "x"\n' > "$config"
rc=0; out="$(bash "$SCRIPT" "$config" /config/ai-memory 2>&1)" || rc=$?
check "no ai-memory entry: refused, saying so, and the file is untouched" \
    "$rc $(printf '%s\n' "$out" | grep -c 'no \[mcp_servers.ai-memory\]') $(cat "$config")" '1 1 model = "x"'
printf '[mcp_servers.ai-memory]\ndefault_tools_approval_mode = "approve"\n' > "$config"
rc=0; out="$(bash "$SCRIPT" "$config" /config/ai-memory 2>&1)" || rc=$?
check "an entry with no URL and no bridge: refused, the file untouched" \
    "$rc $(grep -c command "$config")" "1 0"

if [ "$failures" -gt 0 ]; then
    echo "codex-mcp-bridge.test: $failures failure(s)"
    exit 1
fi
echo "codex-mcp-bridge.test: codex's ai-memory entry is the bridge, with no variable, and nothing else in its config moved."
