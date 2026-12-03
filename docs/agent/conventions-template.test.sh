#!/usr/bin/env bash
# The conventions template, in both languages (epic a-projects-code-conventions-
# are-agreed-in-a-document-the-agent-works-by; story sap.1, task sap.1.1).
#
# A project writes its docs/CONVENTIONS.md from this template, and a script
# (story sap.3, check-conventions) reads what it writes. So the shape is a
# contract, not a style. The ways that fails, checked here, in both languages:
#
#   - **the template is missing in one language**, so a project initialized in
#     it has nothing to write from.
#   - **a section is lost**, so a project's conventions silently stop covering
#     naming, errors, comments and tests, or logs and dependencies.
#   - **a convention loses a field, or the fields are translated**: Rule:, Why:,
#     Example: and Held by: stay in English in every language, as
#     `Deadline and hours:` does, because a script reads them.
#   - **a Held by: is neither a command nor review only**: a lint rule is named
#     with the command that runs it, so check-conventions always has something
#     to run (decided at the refinement of 2026-12-03).
#   - **an example is taken for a real convention**: each is marked as one to
#     replace.
#
# CONVENTIONS_TEMPLATE_ROOT points this at another docs/agent tree.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="${CONVENTIONS_TEMPLATE_ROOT:-$HERE}"

failures=0
check() {
    if [ "$2" = "$3" ]; then echo "ok   $1"; else
        echo "FAIL $1"; echo "     expected: $3"; echo "     got:      $2"; failures=$((failures + 1)); fi
}

# lang | the four sections, comma-separated | the marker of an example to replace
while IFS='|' read -r lang sections marker; do
    f="$ROOT/$lang/CONVENTIONS-TEMPLATE.md"
    check "$lang: CONVENTIONS-TEMPLATE.md exists" "$([ -f "$f" ] && echo yes || echo no)" "yes"
    [ -f "$f" ] || continue
    IFS=, read -r -a want <<<"$sections"
    for s in "${want[@]}"; do
        check "$lang: has the section '$s'" "$(grep -cxF "## $s" "$f" || true)" "1"
    done
    # Every convention: a ### heading, then the four fields in order, each once.
    report="$(awk '
        function flush() {
            if (name != "") {
                got = ""
                for (i = 1; i <= n; i++) got = got (i > 1 ? "," : "") seen[i]
                held_ok = (held ~ /^`[^`]+`/ || held == "`review only`") ? "ok" : "bad"
                print name "|" got "|" held_ok "|" (example ? "marked" : "unmarked")
            }
            name = ""; n = 0; held = ""; example = 0
        }
        /^### / { flush(); name = substr($0, 5); next }
        /^## /  { flush(); next }
        name != "" && /^\*\*(Rule|Why|Example|Held by):\*\*/ {
            f = $0; sub(/^\*\*/, "", f); sub(/:\*\*.*/, "", f); seen[++n] = f
            if (f == "Held by") { held = $0; sub(/^\*\*Held by:\*\* */, "", held) }
        }
        name != "" && index($0, MARKER) { example = 1 }
        END { flush() }' MARKER="$marker" "$f")"
    check "$lang: at least one convention per section" "$(grep -c '' <<<"$report" | tr -d ' ')" "${#want[@]}"
    while IFS='|' read -r name fields held example; do
        [ -n "$name" ] || continue
        check "$lang: '$name' has Rule:, Why:, Example:, Held by:, in that order, in English" "$fields" "Rule,Why,Example,Held by"
        check "$lang: '$name' is held by a command in backticks or \`review only\`" "$held" "ok"
        check "$lang: '$name' is marked as an example to replace" "$example" "marked"
    done <<<"$report"
    check "$lang: a lint rule is shown named with the command that runs it" \
        "$(grep -qE '^\*\*Held by:\*\* `[^`]+` .*(rule|regra) ' "$f" && echo yes || echo no)" "yes"
done <<'TABLE'
en|Naming and formatting,Errors and messages,Comments and tests,Logs and dependencies|An example: replace it
pt-BR|Nomes e formatação,Erros e mensagens,Comentários e testes,Logs e dependências|Um exemplo: substitua-o
TABLE

if [ "$failures" -gt 0 ]; then
    echo "conventions-template.test: $failures failure(s)"
    exit 1
fi
echo "conventions-template.test: the conventions template exists in both languages, with its four sections, and every convention carries Rule:, Why:, Example: and Held by: in English, held by a command or review only, and marked as an example to replace."
