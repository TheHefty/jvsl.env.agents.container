#!/usr/bin/env bash
# The image half of CI runs only where a change is about to reach master (debt
# several-image-pull-requests-open-at-once-hit-ghcr-ios-rate-limit, task 3yc.1).
#
# On 2026-12-02 five story-into-epic pull requests opened within a minute, each
# running about ten image builds that pull the base image from ghcr.io; eleven
# failed on 429 Too Many Requests and none could merge. A story or epic branch
# reaches master only through a pull request into master, and that one builds
# the image, so building it on the way there is what the registry was paying for.
#
# The three ways this fails worst, each held here:
#   1. the image is never built before master: a pull request into master, a
#      push, an event this does not know, a base it cannot read, or one
#      retargeted from a stacked branch — all of them must build;
#   2. an image job added later, or an existing one, that does not read the
#      decision, so story pull requests pull from ghcr.io again;
#   3. the base read in the wrong shape — refs/heads/story/x, or a name that
#      only starts like one — skipping the image into master.
#
# CI_YML and IMAGE_HALF point this at other files, which is how each shape was
# first seen to fail it.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IMAGE_HALF="${IMAGE_HALF:-$HERE/image-half.sh}"
CI_YML="${CI_YML:-$HERE/../.github/workflows/ci.yml}"

failures=0
check() {  # name event base want
    local got
    got="$(bash "$IMAGE_HALF" "$2" "$3" 2>/dev/null)"
    if [ "$got" = "$4" ]; then
        echo "ok      $1 -> $got"
    else
        echo "NOT OK  $1: wanted $4, got '$got'" >&2; failures=$((failures + 1))
    fi
}

# --- the case this exists for: no image into a story or an epic.
check "a pull request into a story branch" pull_request story/an-epic/a-story no
check "a pull request into an epic branch" pull_request epic/an-epic no
check "the same, as a full ref" pull_request refs/heads/story/an-epic/a-story no

# --- 1. everything on the way to master builds.
check "a pull request into master" pull_request master yes
check "a push to master" push "" yes
check "a pull request stacked on a feature branch, which may be retargeted to master with no new run" \
    pull_request feat/something yes
check "a pull request whose base could not be read" pull_request "" yes
check "an event this does not know" workflow_dispatch story/an-epic/a-story yes
check "no arguments at all" "" "" yes

# --- 3. only the shapes the chain makes skip.
check "a branch named story, with no epic under it" pull_request story yes
check "a branch whose name only starts like one" pull_request storyboard/x yes
check "an epic prefix further down the name" pull_request feat/epic/x yes

# --- 2. the workflow reads the decision, and every image job obeys it.
python3 -I - "$CI_YML" <<'PY' || failures=$((failures + 1))
import re, sys
text = open(sys.argv[1]).read()
body = text.split('\njobs:\n', 1)[1]
jobs = {}
for part in re.split(r'\n(?=  [A-Za-z0-9_-]+:\n)', '\n' + body):
    m = re.match(r'\n?  ([A-Za-z0-9_-]+):\n', part)
    if m:
        jobs[m.group(1)] = '\n'.join(l for l in part.split('\n') if not l.strip().startswith('#'))
failures = []
changes = jobs.get('changes', '')
if not re.search(r'image:\s*\$\{\{\s*steps\.\w+\.outputs\.image\s*\}\}', changes):
    failures.append('2: the changes job has no image output')
if not re.search(r'scripts/image-half\.sh\s+"\$\{\{\s*github\.event_name\s*\}\}"\s+"\$\{\{\s*github\.base_ref\s*\}\}"', changes):
    failures.append('3: the changes job does not decide the image half with image-half.sh from the event name and the pull request\'s base_ref')
if 'image=' not in changes or 'GITHUB_OUTPUT' not in changes:
    failures.append('2: the changes job never writes image= to its output')
# An image job: one that builds or runs an image, or feeds the one that does.
image_jobs = [n for n, code in jobs.items() if 'docker build' in code] + ['discover-stacks']
for name in image_jobs:
    code = jobs.get(name)
    if code is None:
        failures.append(f'2: no job named {name}')
        continue
    cond = re.search(r'\n    if:\s*(.*)', code)
    cond = cond.group(1) if cond else ''
    if "needs.changes.outputs.image == 'yes'" not in cond:
        failures.append(f"2: {name} builds the image but its if: does not read needs.changes.outputs.image == 'yes': {cond or '(none)'}")
    if "needs.changes.outputs.scope != 'docs-only'" not in cond:
        failures.append(f"2: {name} no longer skips a docs-only change: {cond or '(none)'}")
if len(image_jobs) < 4:
    failures.append(f'found {len(image_jobs)} image job(s); expected at least 4 (core-build, core-booted, discover-stacks, stack-build) — this check is not reading the file it thinks it is')
for f in failures:
    print('NOT OK  ' + f, file=sys.stderr)
if failures:
    sys.exit(1)
print(f'ok      every image job ({", ".join(sorted(image_jobs))}) reads the decision, and still skips a docs-only change')
PY

if [ "$failures" -gt 0 ]; then
    echo "image-half.test: $failures failure(s)"
    exit 1
fi
echo "image-half.test: the image is built on every way to master, and skipped only into a story or an epic."
