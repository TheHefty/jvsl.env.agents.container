#!/usr/bin/env bash
# Shadows the beads CLI so that closing a task goes through the review, and a
# story or a debt through its verification. Installed
# at /usr/local/bin/bd; the real binary is at /usr/local/lib/jvsl/bd, off PATH.
#
# Debt a-task-can-be-closed-without-the-reviews-acceptance (gh-363). The rules
# say a task is done when the developer accepts it at the review, and closes
# when its pull request merges. On 2026-11-11 the agent closed twelve tasks
# with a plain `bd close` right after their merges, none of them accepted, and
# nothing refused it: the gate was a sentence in RULES.md. This makes it a gate.
#
# `bd duplicate <id> --of <canonical>` and `bd supersede <id> --with <new>`
# close <id> too (debt 5jq: on 2026-12-02 duplicate closed an unverified debt
# past this gate), so they are held to the same terms; the canonical item and
# the replacement are not closed and are not checked.
#
# Every other verb that closes is held to them too (task 5jq.2). Each candidate
# was run against bd 1.3.1, the image's pin, in a throwaway database, on an
# open task, story and debt; 5jq's notes have the table. These closed all
# three, and are gated here:
#   todo done <id>...            is bd close
#   batch                        its `close <id>` lines, and `update <id>
#                                status=<s>` when <s> closes; read from -f,
#                                --file or standard input, which is kept and
#                                handed to bd as it came
#   update --status <s>          when <s> is closed or any status of bd's done
#                                category: a project can add one with
#                                `bd config set status.custom "<name>:done"`
#   duplicates --auto-merge      the duplicates its own --dry-run --json names
#                                in suggested_sources; never the target
# These were checked and did not close an open item: set-state, import, create
# --status closed (it makes a new item), unclaim, reclaim, and gate resolve,
# which refuses anything that is not a gate. epic close-eligible closes only an
# epic with no child open, which is this gate's own rule for an epic.
#
# A task closes only if it carries one of:
#   accepted  — the review accepted it; review-settle closes it on the merge
#   proposed  — a draft the developer rejected; refine-reject closes it
#   dropped   — abandoned with the developer's yes and a reason; review-drop
#   study     — a study topic, done when its post is published; study-move
# A story (feature) or a debt (bug) closes only if it carries one of:
#   verified  — the developer said it was verified live; refine-verify (asi.2)
#   proposed  — a draft the developer rejected; refine-reject closes it
# On 2026-11-11 a debt was closed as soon as its last task merged, unverified.
# An epic is outside the labels: it closes once none of its children is open,
# as `bd list --parent <id> --status all` reads them.
# Anything else is refused, naming the item and the way through. Several ids
# close all or none. `--force` is bd's own flag for its own gates and does not
# get past this one. A tracker that cannot be read refuses rather than lets
# through: a gate that opens when it cannot see is not a gate.
#
# Every other command is handed to the real binary untouched, by exec, so its
# output, its exit code and its --json are bd's own: the plugin's scripts read
# them.
#
# What this does not stop: the real binary called by its absolute path, like
# /usr/bin/claude for the claude wrapper; `bd delete`, which removes rather
# than closes; and **`bd sql`**, which writes any status to any row and is out
# of a wrapper's reach: reading arbitrary SQL for what it closes is not a gate
# anyone could trust. The net under all three is review-bypassed, which the
# review prints: each task closed since the last review without accepted,
# dropped, proposed or study. It reads tasks whose status is closed, so a
# story or a debt closed that way, or a task put in a custom done status, is
# not on it.
set -uo pipefail

REAL="${BD_REAL:-/usr/local/lib/jvsl/bd}"
if [ ! -x "$REAL" ]; then
    echo "bd: the real beads binary is not at $REAL, so nothing was run. The image installs it there; this wrapper is /usr/local/bin/bd." >&2
    exit 127
fi

# Global flags that take a value, so their value is never read as the subcommand.
global_value() { case "$1" in --actor|--database|--db|-C|--directory|--dolt-auto-commit|--mem-profile) return 0 ;; esac; return 1; }

args=("$@")
n=${#args[@]}
i=0
while [ "$i" -lt "$n" ]; do
    a="${args[$i]}"
    case "$a" in
        -*) if global_value "$a"; then i=$((i + 2)); else i=$((i + 1)); fi ;;
        *) break ;;
    esac
done
sub="${args[$i]:-}"
rest=("${args[@]:$((i + 1))}")

# Help closes nothing, whatever else is on the line.
for a in "${rest[@]}"; do
    case "$a" in -h|--help) exec "$REAL" "$@" ;; esac
done

# Whether a status closes: closed, or any status bd puts in the done category,
# which a project can add with `bd config set status.custom "<name>:done"`. The
# built-in ones are known; anything else is looked up once, and a lookup that
# fails refuses rather than lets through.
statuses=""
is_done() {
    case "$1" in
        closed) return 0 ;;
        open|in_progress|blocked|deferred|pinned|hooked) return 1 ;;
    esac
    if [ -z "$statuses" ]; then
        local err; err="$(mktemp)"
        if ! statuses="$("$REAL" statuses --json 2>"$err")"; then
            echo "bd: refused: could not read bd's statuses to tell whether '$1' closes, so nothing was changed. bd said: $(tail -n 1 "$err")" >&2
            rm -f "$err"; exit 1
        fi
        rm -f "$err"
    fi
    jq -e --arg s "$1" '[(.built_in_statuses // [])[], (.custom_statuses // [])[]] | any(.name == $s and .category == "done")' \
        <<<"$statuses" >/dev/null 2>&1
}

ids=()
done_status=""   # the status an update closes with
batch_input=""   # where batch's commands are, when it reads them from standard input
case "$sub" in
    close|done)
        # Close's flags that take a value; every other flag is a switch.
        j=0
        while [ "$j" -lt "${#rest[@]}" ]; do
            a="${rest[$j]}"
            case "$a" in
                -r|--reason|--reason-file|--session) j=$((j + 2)) ;;
                -*) j=$((j + 1)) ;;
                *) ids+=("$a"); j=$((j + 1)) ;;
            esac
        done
        ;;
    update)
        closing=no
        for ((j = 0; j < ${#rest[@]}; j++)); do
            status=""
            case "${rest[$j]}" in
                --status=*) status="${rest[$j]#--status=}" ;;
                --status|-s) status="${rest[$((j + 1))]:-}" ;;
            esac
            if [ -n "$status" ] && is_done "$status"; then closing=yes; done_status="$status"; fi
        done
        [ "$closing" = yes ] || exec "$REAL" "$@"
        # update takes its ids first, before its flags (`bd update <id> [flags]`).
        for a in "${rest[@]}"; do
            case "$a" in -*) break ;; *) ids+=("$a") ;; esac
        done
        ;;
    duplicate|supersede)
        # Debt 5jq: both close the item they are given — duplicate closes the
        # duplicate, supersede the superseded one — so they are held to close's
        # terms. Their flag's value is the canonical item or the replacement,
        # which is not closed and so not checked.
        j=0
        while [ "$j" -lt "${#rest[@]}" ]; do
            a="${rest[$j]}"
            case "$a" in
                --of|--with) j=$((j + 2)) ;;
                -*) if global_value "$a"; then j=$((j + 2)); else j=$((j + 1)); fi ;;
                *) ids+=("$a"); j=$((j + 1)) ;;
            esac
        done
        ;;
    todo)
        # `bd todo done <id>...` is `bd close` (task 5jq.2); every other todo
        # verb lists or creates.
        [ "${rest[0]:-}" = "done" ] || exec "$REAL" "$@"
        j=1
        while [ "$j" -lt "${#rest[@]}" ]; do
            a="${rest[$j]}"
            case "$a" in
                --reason) j=$((j + 2)) ;;
                -*) if global_value "$a"; then j=$((j + 2)); else j=$((j + 1)); fi ;;
                *) ids+=("$a"); j=$((j + 1)) ;;
            esac
        done
        ;;
    batch)
        # `bd batch` runs `close <id>` and `update <id> status=<s>` lines from
        # -f/--file or standard input (task 5jq.2). Every id a line closes is
        # held to close's terms; standard input is kept, and handed to bd as it
        # came.
        file=""
        for ((j = 0; j < ${#rest[@]}; j++)); do
            case "${rest[$j]}" in
                -f|--file) file="${rest[$((j + 1))]:-}" ;;
                --file=*) file="${rest[$j]#--file=}" ;;
            esac
        done
        if [ -z "$file" ]; then
            batch_input="$(mktemp)"
            cat > "$batch_input"
            file="$batch_input"
        elif [ ! -r "$file" ]; then
            echo "bd: refused: cannot read the batch file $file, so nothing was run." >&2
            exit 1
        fi
        while IFS= read -r line || [ -n "$line" ]; do
            read -r op id more <<<"$line"
            id="${id//\"/}"
            case "$op" in
                close) [ -n "$id" ] && ids+=("$id") ;;
                update)
                    for tok in $more; do
                        tok="${tok//\"/}"
                        case "$tok" in status=*) if is_done "${tok#status=}"; then ids+=("$id"); fi ;; esac
                    done ;;
            esac
        done < "$file"
        ;;
    duplicates)
        # `bd duplicates --auto-merge` closes the duplicates it chooses (task
        # 5jq.2). Its own dry run says which: suggested_sources, never the
        # target. A plan that cannot be read refuses.
        merge=no
        for a in "${rest[@]}"; do
            case "$a" in --auto-merge) merge=yes ;; --dry-run) exec "$REAL" "$@" ;; esac
        done
        [ "$merge" = yes ] || exec "$REAL" "$@"
        err="$(mktemp)"
        if ! plan="$("$REAL" duplicates --dry-run --json 2>"$err")"; then
            echo "bd: refused: could not read which duplicates --auto-merge would close, so nothing was merged. bd said: $(tail -n 1 "$err")" >&2
            rm -f "$err"; exit 1
        fi
        rm -f "$err"
        if ! jq -e 'type == "object"' <<<"$plan" >/dev/null 2>&1; then
            echo "bd: refused: could not read which duplicates --auto-merge would close from bd's answer, so nothing was merged." >&2
            exit 1
        fi
        mapfile -t ids < <(jq -r '.groups[]?.suggested_sources[]?' <<<"$plan")
        ;;
    *) exec "$REAL" "$@" ;;
esac

# Replays batch's standard input to the real bd, or hands it over untouched.
hand_over() {
    if [ -n "$batch_input" ]; then
        exec 3<"$batch_input"; rm -f "$batch_input"
        exec "$REAL" "$@" <&3 3<&-
    fi
    exec "$REAL" "$@"
}

if [ "${#ids[@]}" -eq 0 ]; then
    case "$sub" in batch|duplicates) hand_over "$@" ;; esac
    echo "bd: refused: no id given to close. Outside a terminal bd refuses that itself; in one it would close whatever was touched last, which no gate can check. Name the id." >&2
    exit 1
fi

refused=0
for id in "${ids[@]}"; do
    before="$refused"
    err="$(mktemp)"
    if ! shown="$("$REAL" show "$id" --json 2>"$err")"; then
        echo "bd: refused: could not read $id from the tracker, so nothing was closed. bd said: $(tail -n 1 "$err")" >&2
        rm -f "$err"; refused=1; continue
    fi
    rm -f "$err"
    read -r type allowed verified < <(jq -r '(.[0] // .) as $it | ($it.labels // []) as $l
        | "\($it.issue_type // "-") \(if ($l | map(select(. == "accepted" or . == "proposed" or . == "dropped" or . == "study")) | length) > 0 then "yes" else "no" end) \(if ($l | map(select(. == "verified" or . == "proposed")) | length) > 0 then "yes" else "no" end)"' <<<"$shown" 2>/dev/null) \
        || { echo "bd: refused: could not read $id's type and labels from bd's answer, so nothing was closed." >&2; refused=1; continue; }
    case "$type" in
        task)
            if [ "$allowed" != yes ]; then
                echo "bd: refused: $id is a task that was not accepted in review, so nothing was closed. A task closes when the developer accepts it at the review and its pull request merges: review-accept, then review-settle. To abandon it, with the developer's yes and a reason: review-drop $id \"<why>\"." >&2
                refused=1
            fi
            ;;
        feature|bug)
            if [ "$verified" != yes ]; then
                kind=story; [ "$type" = bug ] && kind=debt
                echo "bd: refused: $id is a $kind that was not verified, so nothing was closed. A story or a debt closes when the developer says it was verified live, at the refine's \"Awaiting verification\": refine-verify $id \"<how it was verified>\" labels it verified and closes it." >&2
                refused=1
            fi
            ;;
        epic)
            err="$(mktemp)"
            if ! kids="$("$REAL" list --parent "$id" --status all --json 2>"$err")"; then
                echo "bd: refused: could not read $id's children from the tracker, so nothing was closed. bd said: $(tail -n 1 "$err")" >&2
                rm -f "$err"; refused=1; continue
            fi
            rm -f "$err"
            if ! open="$(jq -r '[.[] | select(.status != "closed") | .id] | join(", ")' <<<"$kids" 2>/dev/null)"; then
                echo "bd: refused: could not read $id's children from bd's answer, so nothing was closed." >&2
                refused=1; continue
            fi
            if [ -n "$open" ]; then
                echo "bd: refused: $id is an epic with children still open ($open), so nothing was closed. An epic closes once none of its stories is open." >&2
                refused=1
            fi
            ;;
    esac
    if [ "$refused" != "$before" ]; then
        case "$sub" in
            update) [ "$done_status" = closed ] || echo "bd: '$done_status' is a status of bd's done category, so update --status $done_status closes $id and is held to close's terms." >&2 ;;
            duplicate|supersede|todo|batch|duplicates) echo "bd: $sub closes $id, so it is held to close's terms. A duplicate with nothing of its own done closes honestly as what it is: review-drop for a task, refine-reject for a draft, refine-verify for a story or a debt once verified." >&2 ;;
        esac
    fi
done
if [ "$refused" -ne 0 ]; then
    [ -z "$batch_input" ] || rm -f "$batch_input"
    exit 1
fi
hand_over "$@"
