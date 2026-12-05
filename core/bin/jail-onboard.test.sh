#!/usr/bin/env bash
# Exercises jail_onboard in core/bin/jail-common.sh — the real function, sourced
# the way the wrappers source it — against a stand-in ai-jail that answers as
# 3.7.1 was measured to (task mfn.1.1):
#
#   - `status --json -- <harness>` prints the JSON on stdout and a human report
#     on stderr, and exits 0 whatever it reports; `onboarding_required` is among
#     the blockers until the project's profile says onboarding_complete = true;
#   - `--init <harness>` writes the profile under ~/.config/ai-jail/projects/,
#     says "Config saved to <path>", keeps a mark already there, and refuses
#     --no-save-config, which every launch passes;
#   - a failure says why on stderr and exits 1.
#
# ai-jail 3 opens an interactive checklist for a project never onboarded, and
# exits 1 with no terminal. The wrappers onboard first, so an agent starts in
# either case. The ways it fails:
#   1. a project never onboarded is launched as it is, or onboarded with grants
#      other than the launch's, or marked somewhere ai-jail does not read;
#   2. a project already onboarded is written again, which would overwrite what
#      the developer changed in it;
#   3. a blocker that stays is launched past, or refused without its words, or
#      ai-jail failing is taken for "nothing to do".
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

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

# The stand-in. Each call is one line of $AIJ_CALLS, arguments joined by a tab.
# $AIJ_BLOCKER adds a blocker that never clears ("code:message"); $AIJ_INIT_FAIL
# makes --init fail with those words; $AIJ_STATUS_FAIL makes status fail;
# $AIJ_IGNORES_MARK makes it read a profile marked onboarded as not onboarded,
# as a release that renamed the field would.
cat > "$work/bin/ai-jail" <<'STUB'
#!/usr/bin/env bash
(IFS=$'\t'; echo "$*") >> "$AIJ_CALLS"
dir="$HOME/.config/ai-jail/projects"
profile="$dir/$(basename "$PWD")-key.toml"
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
    case "${args[$i]}" in
    status)
        [ -n "${AIJ_STATUS_FAIL:-}" ] && { echo "✗ $AIJ_STATUS_FAIL" >&2; exit 1; }
        echo "Final access for ${args[-1]}" >&2
        onboarded=false
        if [ -z "${AIJ_IGNORES_MARK:-}" ] && grep -qx 'onboarding_complete = true' "$profile" 2>/dev/null; then onboarded=true; fi
        jq -n --argjson ob "$onboarded" --arg h "${args[-1]}" --arg extra "${AIJ_BLOCKER:-}" '
            {version: "3.7.1", schema_version: 1,
             harnesses: [{name: $h, onboarding_complete: $ob}],
             blockers: ((if $ob then [] else [{code: "onboarding_required", message: "Interactive onboarding is required before launch"}] end)
                        + (if $extra == "" then [] else [{code: ($extra | split(":")[0]), message: ($extra | split(":")[1:] | join(":"))}] end))}'
        exit 0 ;;
    --init)
        for a in "${args[@]}"; do
            [ "$a" = --no-save-config ] && { echo "✗ --init conflicts with --no-save-config" >&2; exit 1; }
        done
        [ -n "${AIJ_INIT_FAIL:-}" ] && { echo "✗ $AIJ_INIT_FAIL" >&2; exit 1; }
        mkdir -p "$dir"
        if [ ! -f "$profile" ]; then printf 'schema_version = 1\nonboarding_complete = false\n\n[constraints]\nagent_state = true\n' > "$profile"; fi
        echo "▸ Config saved to $profile"
        exit 0 ;;
    esac
done
echo "launched"
STUB
chmod +x "$work/bin/ai-jail"

export AIJ_CALLS="$work/calls"
# jail-common maps what exists and makes a few folders; every one of them goes
# under the suite's own directory, so nothing outside it is touched.
export HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config" GH_CONFIG_DIR="$work/gh" \
    JOURNAL_HOME="$work/journal" MEASURES_DIR="$work/measures" AGENT_SKILLS_ROOT="$work/agents/skills" \
    WORKSPACE_DIR="$work/nowhere" GRADLE_DEFAULTS="$work/nowhere" JAIL_ONBOARD_LOCK="$work/onboard.lock"
mkdir -p "$HOME" "$MEASURES_DIR"

# onboard <project> <harness> — runs jail_onboard as a wrapper does, from the
# project, with the shared list; prints its exit code, keeps its output.
onboard() {
    mkdir -p "$work/$1"
    : > "$AIJ_CALLS"
    (cd "$work/$1" && PATH="$work/bin:$PATH" bash -c '
        set -euo pipefail
        source "$1"
        jail_onboard "$2" "${JAIL_COMMON_ARGS[@]}" --env MARKER=1' _ "$HERE/jail-common.sh" "$2") > "$work/out" 2>&1 \
        && echo 0 || echo $?
}
profile_of() { cat "$HOME/.config/ai-jail/projects/$1-key.toml" 2>/dev/null || true; }

# --- 1. a project never onboarded -------------------------------------------------
check "1: a project never onboarded is onboarded" "$(onboard fresh claude)" "0"
check "1:   marked onboarding_complete = true in the profile --init named" \
    "$(profile_of fresh | grep -c '^onboarding_complete = true$')" "1"
check "1:   with nothing else in the profile changed" \
    "$(profile_of fresh | grep -c '^agent_state = true$') $(profile_of fresh | grep -c '^onboarding_complete')" "1 1"
check "1:   --init ran once, for the harness" "$(grep -c $'\t--init\tclaude$' "$AIJ_CALLS")" "1"
check "1:   with the launch's arguments, --no-save-config aside, which --init refuses" \
    "$(grep $'\t--init\t' "$AIJ_CALLS" | grep -c $'^--network\t--agent-state\t--no-display\t--no-docker\t.*--env\tMARKER=1\t--init\tclaude$')" "1"
check "1:   status was read with the launch's arguments, --no-save-config included" \
    "$(grep -c $'^--network\t--agent-state\t--no-save-config\t.*--env\tMARKER=1\tstatus\t--json\t--\tclaude$' "$AIJ_CALLS")" "2"
check "1:   and nothing was launched" "$(grep -vc $'\tstatus\t\|\t--init\t' "$AIJ_CALLS" || true)" "0"
check "1:   saying once that it onboarded the project" "$(grep -c 'onboarded' "$work/out")" "1"

# --- 2. a project already onboarded ---------------------------------------------------
before="$(profile_of fresh)"
check "2: a project already onboarded is left alone" "$(onboard fresh codex)" "0"
check "2:   no --init" "$(grep -c -- '--init' "$AIJ_CALLS" || true)" "0"
check "2:   the profile unchanged" "$(profile_of fresh)" "$before"
check "2:   and nothing said" "$(cat "$work/out")" ""

# --- 3. what stays, refused with ai-jail's words ----------------------------------------
code="$(AIJ_BLOCKER='backend_unavailable:bwrap failed trusted binary validation' onboard fresh opencode)"
check "3: a blocker that stays is refused" "$code" "1"
check "3:   naming its code and its message, as ai-jail gave them" \
    "$(grep -c 'refused.*backend_unavailable: bwrap failed trusted binary validation' "$work/out")" "1"

code="$(AIJ_BLOCKER='backend_unavailable:no bwrap' onboard other claude)"
check "3: a project onboarded with a blocker left is refused too" "$code" "1"
check "3:   naming the blocker left, not the onboarding it did" \
    "$(grep -c 'backend_unavailable: no bwrap' "$work/out") $(grep -c 'onboarding_required' "$work/out")" "1 0"

code="$(AIJ_INIT_FAIL='Config directory /x must have mode 0700' onboard unwritable claude)"
check "3: a profile that cannot be written is refused" "$code" "1"
check "3:   with ai-jail's words" "$(grep -c 'must have mode 0700' "$work/out")" "1"

code="$(AIJ_STATUS_FAIL='unknown option --json' onboard broken claude)"
check "3: a status that cannot be read is refused, not taken for nothing to do" "$code" "1"
check "3:   with ai-jail's words" "$(grep -c 'unknown option --json' "$work/out")" "1"

code="$(AIJ_IGNORES_MARK=1 onboard renamed claude)"
check "3: a profile marked onboarded that still reports onboarding_required is refused" "$code" "1"
check "3:   naming the field and the blocker" \
    "$(grep -c 'onboarding_complete' "$work/out") $(grep -c 'onboarding_required' "$work/out")" "1 1"

# --- two agents starting at once in a project never onboarded -----------------------------
mkdir -p "$work/both"
: > "$AIJ_CALLS"
for h in claude codex; do
    (cd "$work/both" && PATH="$work/bin:$PATH" bash -c 'set -euo pipefail; source "$1"; jail_onboard "$2" "${JAIL_COMMON_ARGS[@]}"' \
        _ "$HERE/jail-common.sh" "$h") > "$work/both-$h" 2>&1 &
done
wait_codes=""
for job in $(jobs -p); do wait "$job" && wait_codes+="0 " || wait_codes+="$? "; done
check "two agents started at once in a fresh project both start" "$wait_codes" "0 0 "
check "  and the project is onboarded once" "$(grep -c -- '--init' "$AIJ_CALLS")" "1"

if [ "$failures" -gt 0 ]; then
    echo "jail-onboard.test: $failures failure(s)"
    exit 1
fi
echo "jail-onboard.test: a project never onboarded is onboarded with the launch's grants and marked; one already onboarded is left alone; a blocker that stays, a profile that cannot be written and a status that cannot be read are refused with ai-jail's words."
