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

# The import (task sap.2.1). Once agreed, the conventions govern every change
# the agent writes, so the project's CLAUDE.md imports them, as it imports
# docs/RULES.md. The ways that fails, in each language:
#
#   - **INITIALIZATION.md loses the import**, so the agreed document is one
#     the agent reads only when it remembers to.
#   - **it comes before the gate**, telling the agent to import a file that
#     has not been agreed, or does not exist yet.
#   - **it is softened into a link**, which is read on demand: the reason it is
#     an import has to be said, or the next edit makes it a link to save space.
#
# lang ; the import's own words ; the gate's own words ; why it is an import
while IFS=';' read -r lang import_mark gate_mark why; do
    init="$ROOT/$lang/INITIALIZATION.md"
    import_at="$( { grep -nF -m1 -- "$import_mark" "$init" || true; } | cut -d: -f1)"
    gate_at="$( { grep -nF -m1 -- "$gate_mark" "$init" || true; } | cut -d: -f1)"
    check "$lang: INITIALIZATION.md has the project's CLAUDE.md import @docs/CONVENTIONS.md" \
        "$([ -n "$import_at" ] && echo yes || echo no)" "yes"
    check "$lang: the import comes after the conventions gate" \
        "$([ -n "$import_at" ] && [ -n "$gate_at" ] && [ "$gate_at" -lt "$import_at" ] && echo yes || echo no)" "yes"
    import_para="$(awk -v s="${import_at:-0}" 'NR >= s && s > 0 { if ($0 == "") exit; print }' "$init")"
    check "$lang: it says why it is an import and not a link" \
        "$(tr '\n' ' ' <<<"$import_para" | grep -qF -- "$why" && echo yes || echo no)" "yes"
done <<'TABLE'
en;**Once the conventions are agreed, the project's `CLAUDE.md` imports `@docs/CONVENTIONS.md`**;**`docs/CONVENTIONS.md` is proposed once the SRS is agreed**;an import and not a link
pt-BR;**Quando as convenções estão acordadas, o `CLAUDE.md` do projeto importa `@docs/CONVENTIONS.md`**;**O `docs/CONVENTIONS.md` é proposto quando a SRS está acordada**;um import e não um link
TABLE

# The ceremonies (task sap.2.2). The review shows each task against the
# project's conventions as well as its criterion, and the refinement is the
# only way a convention changes. The ways that fails:
#
#   - **a rule is lost from one language, or from one skill**: WORKING-DAY.md
#     says it and the skill the agent actually runs does not, or the reverse.
#   - **the review blocks**: the developer decides, accepting anyway with the
#     exception in their words or reopening; the agent names, and stops there.
#   - **a project with no docs/CONVENTIONS.md is treated otherwise**: it
#     reviews and refines as before, told once that there is nothing to check.
#
# file ; marker ; what it must also say (comma-separated) — read as one paragraph
SKILLS="${CONVENTIONS_SKILLS_ROOT:-$HERE/../../core/plugin/agent-container/skills}"
while IFS=';' read -r file marker musts; do
    case "$file" in skills/*) f="$SKILLS/${file#skills/}" ;; *) f="$ROOT/$file" ;; esac
    at="$( { grep -nF -m1 -- "$marker" "$f" 2>/dev/null || true; } | cut -d: -f1)"
    check "$file: has $marker" "$([ -n "$at" ] && echo yes || echo no)" "yes"
    para="$(awk -v s="${at:-0}" 'NR >= s && s > 0 { if ($0 == "") exit; print }' "$f" 2>/dev/null | tr '\n' ' ')"
    IFS=, read -r -a want <<<"$musts"
    for m in "${want[@]}"; do
        check "$file: $marker says '$m'" "$(grep -qF -- "$m" <<<"$para" && echo yes || echo no)" "yes"
    done
done <<'TABLE'
skills/review/SKILL.md;**Against the project's conventions.**;docs/CONVENTIONS.md,name each convention,accept anyway,the exception in their words,reopen,You block nothing,no conventions to check against
skills/refine/SKILL.md;**A convention changes only through a task.**;under a story or a debt,names the convention,`docs/CONVENTIONS.md` changes in that task's pull request,after the developer agrees
en/WORKING-DAY.md;**The review shows each task against the project's conventions**;names each convention,accepts it anyway,the exception in their words,reopens it,blocks nothing,no `docs/CONVENTIONS.md`
en/WORKING-DAY.md;**A convention changes only through a task agreed at the refinement**;under a story or a debt,names the convention,in that task's pull request
pt-BR/WORKING-DAY.md;**A review mostra cada task contra as convenções do projeto**;nomeia cada convenção,aceita mesmo assim,a exceção nas palavras dele,reabre,não bloqueia nada,sem `docs/CONVENTIONS.md`
pt-BR/WORKING-DAY.md;**Uma convenção só muda por uma task acordada no refinement**;sob uma estória ou um débito,nomeia a convenção,no pull request dessa task
TABLE

# The review and pre-commit run the guard where the project is checked (sap.3.2).
while IFS=';' read -r file marker; do
    case "$file" in skills/*) f="$SKILLS/${file#skills/}" ;; *) f="$ROOT/$file" ;; esac
    check "$file: $marker" "$(tr '\n' ' ' < "$f" | grep -Fq -- "$marker" && echo yes || echo no)" "yes"
done <<'TABLE'
skills/review/SKILL.md;run `check-conventions` once
skills/review/SKILL.md;Show the result beside the tasks
en/WORKING-DAY.md;the review runs `check-conventions` once
en/WORKING-DAY.md;shows the result beside the tasks
pt-BR/WORKING-DAY.md;a review roda `check-conventions` uma vez
pt-BR/WORKING-DAY.md;mostra o resultado junto das tasks
en/INITIALIZATION.md;`.githooks/pre-commit` calls `check-conventions` from `PATH`
en/INITIALIZATION.md;explain that the agent container provides it
pt-BR/INITIALIZATION.md;`.githooks/pre-commit` chama `check-conventions` pelo `PATH`
pt-BR/INITIALIZATION.md;explique que o container dos agentes fornece o comando
TABLE

# The same agreed gate belongs in every document that lists the chain (x1t).
PROJECT_ROOT="$HERE/../.."
while IFS='|' read -r file chain; do
    case "$file" in
        en/*|pt-BR/*) f="$ROOT/$file" ;;
        *) f="$PROJECT_ROOT/$file" ;;
    esac
    check "$file: conventions come after the SRS and before the epic" \
        "$(if [ -f "$f" ] && grep -Fq -- "$chain" <<< "$(tr '\n' ' ' < "$f")"; then echo yes; else echo no; fi)" "yes"
done <<'TABLE'
CLAUDE.md|Charter, then SRS, then conventions, then epic
assets/project/CLAUDE.md|Charter, then SRS, then conventions, then epic
en/RULES.md|charter, SRS, conventions, epic
en/TASKS.md|charter, SRS, conventions, epic
pt-BR/RULES.md|termo de abertura, SRS, convenções, épico
pt-BR/TASKS.md|termo de abertura, SRS, convenções, épico
TABLE

if [ "$failures" -gt 0 ]; then
    echo "conventions-template.test: $failures failure(s)"
    exit 1
fi
echo "conventions-template.test: the conventions template exists in both languages, with its four sections, and every convention carries Rule:, Why:, Example: and Held by: in English, held by a command or review only, and marked as an example to replace; INITIALIZATION.md and WORKFLOW.md, in both languages, place its gate after the SRS and before the first epic, and the project's CLAUDE.md imports the agreed document; the review names each convention a task departs from without blocking it, and a convention changes only through a task agreed at the refinement."
