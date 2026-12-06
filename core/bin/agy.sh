#!/usr/bin/env bash
# The Antigravity CLI uses ai-jail 3.7.1's native harness, which maps ~/.gemini
# with --agent-state. Its second state directory needs an explicit map.
set -euo pipefail

JAIL_COMMON="${JAIL_COMMON:-/usr/local/lib/jail-common.sh}"
# shellcheck source=jail-common.sh
source "$JAIL_COMMON"

agy_config="$HOME/.config/antigravity"
if [[ ! -d "$HOME/.gemini" || ! -d "$agy_config" ]]; then
  echo 'agy: refused: the Antigravity state directories are missing; check the container boot log.' >&2
  exit 1
fi

jail_args=(
  "${JAIL_COMMON_ARGS[@]}"
  --rw-map "$agy_config"
  --env AGY_CLI_DISABLE_AUTO_UPDATE=true
)

# Observed with agy 1.5.25 and no D-Bus session bus. The existence of this
# file suppresses the hint; the CLI itself decides whether the login is valid.
# The atomic mkdir also prevents two simultaneous starts showing it twice.
if [[ ! -s "$HOME/.gemini/antigravity-cli/antigravity-oauth-token" ]] &&
   (umask 077; mkdir -- "$agy_config/.account-hint-shown") 2>/dev/null; then
  echo 'agy: sign in with a Google account used only for agy.' >&2
fi

jail_onboard /usr/bin/agy "${jail_args[@]}"
exec ai-jail "${jail_args[@]}" /usr/bin/agy "$@"
