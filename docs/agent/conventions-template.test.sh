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

# The gate (task sap.1.2). The ways that fails, in each language:
#
#   - **INITIALIZATION.md loses the gate**, so a project initialized in that
#     language goes from its SRS to its first epic with no conventions agreed.
#   - **the gate sits at the wrong point**: before the SRS's Security grilling,
#     which it follows, or after "Ending initialization", by which time the
#     first epic may be written.
#   - **WORKFLOW.md's chain does not name it**: the table, the opening list or
#     the count of gates still says the old chain, and whoever reads the table
#     skips the gate the prose describes.
#
# lang ; INITIALIZATION's SRS-grilling paragraph ; its closing heading ; the gate's
#   own words ; "no epic before" ; WORKFLOW's table row ; its opening list ; the count
# (';' because a table row holds '|')
while IFS=';' read -r lang srs_mark end_mark gate_mark no_epic row chain count; do
    init="$ROOT/$lang/INITIALIZATION.md"
    flow="$ROOT/$lang/WORKFLOW.md"
    line_of() { { grep -nF -m1 -- "$1" "$2" || true; } | cut -d: -f1; }
    srs_at="$(line_of "$srs_mark" "$init")"
    gate_at="$(line_of "$gate_mark" "$init")"
    end_at="$(line_of "$end_mark" "$init")"
    check "$lang: INITIALIZATION.md has the conventions gate" "$([ -n "$gate_at" ] && echo yes || echo no)" "yes"
    check "$lang: the gate comes after the SRS grilling and before the end of initialization" \
        "$([ -n "$gate_at" ] && [ -n "$srs_at" ] && [ -n "$end_at" ] && [ "$srs_at" -lt "$gate_at" ] && [ "$gate_at" -lt "$end_at" ] && echo yes || echo no)" "yes"
    gate_para="$(awk -v s="${gate_at:-0}" 'NR >= s && s > 0 { if ($0 == "") exit; print }' "$init")"
    check "$lang: the gate proposes docs/CONVENTIONS.md from the template" \
        "$(grep -qF 'docs/CONVENTIONS.md' <<<"$gate_para" && grep -qF '(CONVENTIONS-TEMPLATE.md)' <<<"$gate_para" && echo yes || echo no)" "yes"
    check "$lang: the gate holds back the first epic" "$(grep -qF "$no_epic" <<<"$gate_para" && echo yes || echo no)" "yes"
    srs_row="$(line_of '| **SRS** |' "$flow")"
    conv_row="$(line_of "$row" "$flow")"
    check "$lang: WORKFLOW.md's chain has the conventions row right after the SRS's" \
        "$([ -n "$srs_row" ] && [ -n "$conv_row" ] && [ "$conv_row" -eq $((srs_row + 1)) ] && echo yes || echo no)" "yes"
    check "$lang: WORKFLOW.md's conventions row points at the template" \
        "$(grep -F -- "$row" "$flow" | grep -qF 'docs/CONVENTIONS.md' && echo yes || echo no)" "yes"
    check "$lang: WORKFLOW.md lists the conventions in the chain" "$(grep -qF -- "$chain" "$flow" && echo yes || echo no)" "yes"
    check "$lang: WORKFLOW.md counts the conventions gate" "$(grep -qF -- "$count" "$flow" && echo yes || echo no)" "yes"
done <<'TABLE'
en;**The SRS grilling includes its Security section**;## Ending initialization;**`docs/CONVENTIONS.md` is proposed once the SRS is agreed**;No epic is written before;| **Conventions** |;charter, SRS, conventions, epic, story, task, code;Five documents, five gates.
pt-BR;**O grilling da SRS inclui a sua seção Segurança**;## Encerrando a inicialização;**O `docs/CONVENTIONS.md` é proposto quando a SRS está acordada**;Nenhum épico é escrito antes;| **Convenções** |;termo de abertura, SRS, convenções, épico, estória, task, código;Cinco documentos, cinco gates.
TABLE

if [ "$failures" -gt 0 ]; then
    echo "conventions-template.test: $failures failure(s)"
    exit 1
fi
echo "conventions-template.test: the conventions template exists in both languages, with its four sections, and every convention carries Rule:, Why:, Example: and Held by: in English, held by a command or review only, and marked as an example to replace; INITIALIZATION.md and WORKFLOW.md, in both languages, place its gate after the SRS and before the first epic."
