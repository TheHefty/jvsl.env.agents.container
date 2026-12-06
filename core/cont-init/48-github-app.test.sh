#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
cat > "$work/bin/s6-setuidgid" <<'SH'
#!/usr/bin/env bash
[ "$1" = abc ] || exit 2
shift
exec "$@"
SH
chmod +x "$work/bin/s6-setuidgid"
export PATH="$work/bin:$PATH"
export DECISIONS_LIB="$HERE/../decisions/decisions.sh" DECISIONS_LOG="$work/decisions.log"

JVSL_GITHUB_APP_ID='' JVSL_GITHUB_APP_INSTALLATION_ID='' bash "$HERE/48-github-app.sh"
[ "$(wc -l < "$DECISIONS_LOG")" -eq 1 ]
grep -Fq "acts on GitHub as the owner" "$DECISIONS_LOG"
grep -Fq "Configure" "$DECISIONS_LOG"
JVSL_GITHUB_APP_ID=42 JVSL_GITHUB_APP_INSTALLATION_ID=17 bash "$HERE/48-github-app.sh"
[ "$(wc -l < "$DECISIONS_LOG")" -eq 1 ]

printf '%s\n' 'fixture: App 42 installation 17 refused' > "$work/error"
rc=0
GH_CONFIG_DIR="$work" JVSL_GITHUB_APP_RUNTIME="$work" bash "$HERE/../bin/github-app-gh.sh" auth status \
    > "$work/stdout" 2> "$work/stderr" || rc=$?
[ "$rc" = 1 ]
[ ! -s "$work/stdout" ]
cmp "$work/error" "$work/stderr"
echo 'GitHub identity notice: owner mode is named once and gh reports the App failure'
