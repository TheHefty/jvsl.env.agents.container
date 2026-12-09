#!/usr/bin/env bash
# The rules say where each document of a monorepo lives (story sgl.3, task
# sgl.3.1, epic each-project-in-a-monorepo-carries-its-own-chain-of-documents).
#
# Configure declares a monorepo's projects in the manifest and lays out each
# one's charter, SRS, conventions and planning under its own path (sgl.1.1,
# sgl.2.1). Without the words, an agent working in a monorepo writes a
# project's charter at the root, or a second root charter, and nothing says
# which is which. The ways it fails, checked here in both languages:
#
#   - **the subsection is missing**, so where a project's documents go is
#     written nowhere an agent reads;
#   - **it does not name the project's own docs/, or the root's charter for
#     the whole** — the two things the story's scenario looks up;
#   - **it drops the label or the out-of-scope line**: the tracker rule and
#     the fact that the ceremonies still read the root's documents;
#   - **RULES does not point to it**, so the rule is reachable only by
#     someone already reading WORKFLOW;
#   - **the languages drift** — parity sees headings; this sees the words.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

failures=0
check() {
    if [ "$2" = "$3" ]; then echo "ok   $1"; else
        echo "FAIL $1"; echo "     expected: $3"; echo "     got:      $2"; failures=$((failures + 1)); fi
}
# section <file> <level> <heading>: the text under that heading, to the next
# heading of the same level or higher. Empty when the heading is absent.
section() {
    awk -v lvl="$2" -v want="$3" '
        /^#+ / { n = index($0, " ") - 1
                 if (on && n <= lvl) exit
                 if (n == lvl && substr($0, n + 2) == want) { on = 1; next } }
        on { print }' "$1"
}
has() { grep -ciF -- "$2" <<<"$1" || true; }
yes_if() { [ "$1" -gt 0 ] && echo yes || echo no; }

# lang | subsection | rules section | manifest | own docs | root charter | shared conventions | label | still read the root
while IFS='|' read -r lang sub theme manifest own root shared label scope; do
    s="$(section "$HERE/$lang/WORKFLOW.md" 3 "$sub")"
    check "$lang: WORKFLOW has \"$sub\"" "$(yes_if "${#s}")" "yes"
    check "$lang: a project is declared in the manifest's projects" "$(yes_if "$(has "$s" "$manifest")")" "yes"
    check "$lang: its documents live under its own path's docs/" "$(yes_if "$(has "$s" "$own")")" "yes"
    check "$lang: the root's charter is the one for the whole" "$(yes_if "$(has "$s" "$root")")" "yes"
    check "$lang: the root keeps the shared conventions" "$(yes_if "$(has "$s" "$shared")")" "yes"
    check "$lang: an epic carries its project's label" "$(yes_if "$(has "$s" "$label")")" "yes"
    check "$lang: the ceremonies still read the root's documents, said so" "$(yes_if "$(has "$s" "$scope")")" "yes"
    r="$(section "$HERE/$lang/RULES.md" 3 "$theme")"
    check "$lang: RULES points to it from \"$theme\"" "$(yes_if "$(has "$r" "$sub")")" "yes"
done <<'TABLE'
en|A monorepo's projects|Work has a theme|`projects`|`<its path>/docs/`|charter for the whole|conventions every project shares|label|still read the root's
pt-BR|Os projetos de um monorepo|Trabalho tem um tema|`projects`|`<caminho dele>/docs/`|termo de abertura do todo|convenções que todos os projetos compartilham|label|continuam lendo os da raiz
TABLE

if [ "$failures" -gt 0 ]; then echo "monorepo-chain.test: $failures failure(s)"; exit 1; fi
echo "monorepo-chain.test: both languages say where a monorepo project's documents live, and RULES points there."
