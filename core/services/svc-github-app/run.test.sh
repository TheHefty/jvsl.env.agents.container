#!/usr/bin/env bash
set -euo pipefail

RUN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$work/key.pem" 2>/dev/null
openssl pkey -in "$work/key.pem" -pubout -out "$work/public.pem"
export PROBE="$work"
export DECISIONS_LIB="${DECISIONS_LIB:-$(cd "$(dirname "$RUN")/../../decisions" 2>/dev/null && pwd)/decisions.sh}"
if [[ ! -f "$DECISIONS_LIB" ]]; then export DECISIONS_LIB=/usr/local/lib/jvsl/decisions.sh; fi
export DECISIONS_LOG="$work/decisions/log"
mkdir "$work/decisions"

# The runner need not have abc. The image runs the same fixture with its
# real group and s6-setuidgid, so it also checks access as abc.
if [[ "${GITHUB_APP_TEST_REAL_GROUP:-}" = 1 ]]; then
    chmod 0711 "$work"
    chown abc:abc "$work/decisions"
else
    cat > "$work/bin/chgrp" <<'STUB'
#!/usr/bin/env bash
[ "$1" = abc ]
STUB
    cat > "$work/bin/s6-setuidgid" <<'STUB'
#!/usr/bin/env bash
[ "$1" = abc ] || exit 2
shift
exec "$@"
STUB
fi
cat > "$work/bin/mv" <<'STUB'
#!/usr/bin/env bash
set -eu
printf '%s\n' "${@: -1}" >> "$PROBE/renames"
exec /usr/bin/mv "$@"
STUB
cat > "$work/bin/date" <<'STUB'
#!/usr/bin/env bash
if [[ "$*" = -u\ +%s ]]; then cat "$PROBE/clock"; else exec /usr/bin/date "$@"; fi
STUB
cat > "$work/bin/sleep" <<'STUB'
#!/usr/bin/env bash
set -eu
echo "$1" >> "$PROBE/sleeps"
[[ "$1" != infinity ]] || exit 0
[[ "${PROBE_STOP:-}" != 1 ]] || exit 77
count=$(wc -l < "$PROBE/sleeps")
if [[ "$count" = 2 ]]; then
    # GitHub refused the second mint. The first generation is still intact.
    [ "$(cat "$PROBE/output/token")" = fixture_first ] || exit 99
    for report in "$PROBE/output/error" "$PROBE/decisions/log"; do
        grep -Fq "$PROBE/key.pem" "$report"
        grep -Fq 'App 42, installation 17' "$report"
        grep -Fq 'HTTP 403: "Resource not accessible by integration [redacted] [redacted]"' "$report"
        ! grep -q 'ghs_never_log_fixture\|eyJ' "$report"
    done
fi
[[ "$count" -lt 3 ]] || exit 77
echo "$(( $(cat "$PROBE/clock") + $1 ))" > "$PROBE/clock"
STUB
cat > "$work/bin/curl" <<'STUB'
#!/usr/bin/env bash
set -eu
IFS= read -r auth
[[ "$auth" = Authorization:\ Bearer\ * ]] || exit 98
printf '%s\n' "${auth#Authorization: Bearer }" >> "$PROBE/jwts"
echo "${@: -1}" >> "$PROBE/urls"
case "${@: -1}" in
    https://api.github.com/app)
        printf '{"id":%s,"slug":"fixture-app"}\n200' "${PROBE_APP_ID:-42}"
        ;;
    https://api.github.com/app/installations/17/access_tokens)
        if [[ "${PROBE_PARTIAL:-}" = 1 ]]; then
            printf '{"token":"fixture_partial"}\n201'
            exit 0
        fi
        count=$(grep -c access_tokens "$PROBE/urls")
        case "$count" in
            1) token=fixture_first; lifetime=605 ;;
            2) printf '{"message":"Resource not accessible by integration %s ghs_never_log_fixture"}\n403' "${auth#Authorization: Bearer }"; exit 0 ;;
            3) token=fixture_renewed; lifetime=3600 ;;
            *) exit 97 ;;
        esac
        expiry=$(/usr/bin/date -u -d "@$(( $(cat "$PROBE/clock") + lifetime ))" +%FT%TZ)
        printf '{"token":"%s","expires_at":"%s"}\n201' "$token" "$expiry"
        ;;
    *) exit 96 ;;
esac
STUB
chmod +x "$work/bin/"*
export PATH="$work/bin:$PATH"
export JVSL_GITHUB_APP_KEY="$work/key.pem" JVSL_GITHUB_APP_RUNTIME="$work/output"

JVSL_GITHUB_APP_ID='' JVSL_GITHUB_APP_INSTALLATION_ID='' bash "$RUN" > "$work/parked" 2>&1
grep -q 'no GitHub App configured' "$work/parked"
[ "$(cat "$work/sleeps")" = infinity ]
[ ! -e "$work/output" ]

: > "$work/sleeps"
printf '1700000000\n' > "$work/clock"
rc=0
JVSL_GITHUB_APP_ID=42 JVSL_GITHUB_APP_INSTALLATION_ID=17 bash "$RUN" > "$work/log" 2>&1 || rc=$?
[ "$rc" = 77 ] || { cat "$work/log" >&2; exit 1; }
[ "$(head -2 "$work/sleeps")" = "$(printf '5\n60')" ]
[ "$(grep -c access_tokens "$work/urls")" = 3 ]
[ "$(cat "$work/output/token")" = fixture_renewed ]
[ ! -e "$work/output/error" ]
[ "$(stat -Lc %a "$work/output/token")" = 640 ]
[ "$(stat -c %a "$work/output" )" = 750 ]
[ -L "$work/output/current" ]
[ "$(grep -Fxc "$work/output/current" "$work/renames")" = 2 ]
if [[ "${GITHUB_APP_TEST_REAL_GROUP:-}" = 1 ]]; then
    [ "$(stat -Lc '%U:%G' "$work/output/token")" = root:abc ]
    s6-setuidgid abc test -r "$work/output/token"
    s6-setuidgid abc test -r "$work/output/hosts.yml"
    s6-setuidgid abc test ! -r "$work/key.pem"
fi
[ "$(find "$work/output" -name key.pem | wc -l)" = 0 ]
grep -Fq 'oauth_token: "fixture_renewed"' "$work/output/hosts.yml"
grep -Fq 'user: "fixture-app[bot]"' "$work/output/hosts.yml"
[ "$(cat "$work/output/expires_at")" = "$(/usr/bin/date -u -d @1700003665 +%FT%TZ)" ]
! grep -q 'fixture_' "$work/log"

decode() {
    local encoded="$1"
    while (( ${#encoded} % 4 )); do encoded+="="; done
    printf '%s' "$encoded" | tr '_-' '/+' | base64 -d
}
IFS=. read -r header payload signature < "$work/jwts"
decode "$header" | jq -e '.alg == "RS256"' >/dev/null
decode "$payload" | jq -e '.iss == "42" and .iat == 1699999940 and .exp == 1700000540' >/dev/null
decode "$signature" > "$work/signature"
printf '%s.%s' "$header" "$payload" | openssl dgst -sha256 -verify "$work/public.pem" -signature "$work/signature" >/dev/null
# A signed JWT identifies the App before it can be used to request a token.
: > "$work/urls"
rc=0
PROBE_STOP=1 PROBE_APP_ID=99 JVSL_GITHUB_APP_ID=42 JVSL_GITHUB_APP_INSTALLATION_ID=17 \
    JVSL_GITHUB_APP_RUNTIME="$work/mismatched" bash "$RUN" > "$work/mismatch.log" 2>&1 || rc=$?
[ "$rc" = 77 ]
[ "$(cat "$work/urls")" = https://api.github.com/app ]
[ ! -e "$work/mismatched/token" ]
grep -Fq 'did not identify the configured App 42' "$work/mismatch.log"

rc=0
PROBE_STOP=1 PROBE_PARTIAL=1 JVSL_GITHUB_APP_ID=42 JVSL_GITHUB_APP_INSTALLATION_ID=17 \
    JVSL_GITHUB_APP_RUNTIME="$work/partial" bash "$RUN" > "$work/partial.log" 2>&1 || rc=$?
[ "$rc" = 77 ]
[ ! -e "$work/partial/token" ]
grep -Fq 'no usable token and expiry' "$work/partial/error"

echo "github-app service: parks, signs, publishes by rename, preserves the previous token on failure, and renews"
