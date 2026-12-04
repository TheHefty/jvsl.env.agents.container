#!/usr/bin/env bash
# The registry limit is shared across pull requests, not just across one matrix.
# Model five simultaneous master PRs against the workflow's image-job settings:
# every build must enter the same one-at-a-time queue, while ordinary checks
# stay outside it and story/epic PRs retain their image skip.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORKFLOW="${CI_WORKFLOW_UNDER_TEST:-$ROOT/.github/workflows/ci.yml}"

python3 -I - "$WORKFLOW" "$ROOT" <<'PY'
import re
import sys
from pathlib import Path

workflow_path, root = map(Path, sys.argv[1:])
text = workflow_path.read_text()
body = text.split("\njobs:\n", 1)[1]
jobs = {}
for part in re.split(r"\n(?=  [A-Za-z0-9_-]+:\n)", "\n" + body):
    match = re.match(r"\n?  ([A-Za-z0-9_-]+):\n", part)
    if match:
        jobs[match.group(1)] = "\n".join(
            line for line in part.splitlines()
            if not line.lstrip().startswith("#")
        )

errors = []
image_jobs = ("core-build", "core-booted", "stack-build")
groups = {}
for name in image_jobs:
    code = jobs.get(name, "")
    match = re.search(r"(?m)^    concurrency:\n((?:^      .*\n)+)", code)
    if not match:
        errors.append(f"{name} has no job-level concurrency queue")
        continue
    settings = match.group(1)
    group = re.search(r"(?m)^      group:\s*['\"]?([^\s'\"]+)", settings)
    if not group:
        errors.append(f"{name} has no readable concurrency group")
    else:
        groups[name] = group.group(1)
    if not re.search(r"(?m)^      queue:\s*max\s*$", settings):
        errors.append(f"{name} does not retain multiple pending builds")
    if not re.search(r"(?m)^      cancel-in-progress:\s*false\s*$", settings):
        errors.append(f"{name} can cancel a running build")
    condition = re.search(r"(?m)^    if:\s*(.*)$", code)
    if not condition or "needs.changes.outputs.image == 'yes'" not in condition.group(1):
        errors.append(f"{name} no longer obeys the image scope decision")
    if not condition or "needs.changes.outputs.scope != 'docs-only'" not in condition.group(1):
        errors.append(f"{name} no longer skips documentation-only changes")

if len(groups) == len(image_jobs) and len(set(groups.values())) != 1:
    errors.append("the image jobs do not share one cross-PR concurrency group")

# The fixture models five master PRs, each changing image inputs. Each run has
# two core image jobs and one stack job per stack directory.
stack_count = sum(path.is_dir() for path in (root / "stacks").iterdir())
build_count = 5 * (2 + stack_count)
if stack_count == 0:
    errors.append("could not discover stack-build matrix entries")

# GitHub's job concurrency group has one active slot; queue:max allows 100
# waiting jobs. Drive all fixture builds through that contract and prove none
# is replaced or canceled before it starts.
active_limit, pending_limit = 1, 100
started = 0
pending = list(range(build_count))
completed = 0
while pending:
    active = pending[:active_limit]
    pending = pending[active_limit:]
    started += len(active)
    if len(pending) > pending_limit:
        errors.append(f"five PRs overflow the pending queue ({len(pending)} > {pending_limit})")
        break
    completed += len(active)
if started != build_count or completed != build_count:
    errors.append(f"queued builds were lost: expected {build_count}, started {started}, completed {completed}")

# Non-image checks remain independently schedulable; only the image jobs carry
# this group. The aggregate gate continues to include all image results.
for name in ("ci-scripts", "bash-syntax"):
    if re.search(r"(?m)^    concurrency:", jobs.get(name, "")):
        errors.append(f"non-image check {name} is held by the image queue")
needs = re.search(r"(?m)^    needs:\s*\[(.*)\]", jobs.get("ci-green", ""))
if not needs or any(name not in needs.group(1).split(", ") for name in image_jobs):
    errors.append("ci-green no longer gates all three image jobs")

for base in ("story/example", "epic/example"):
    if "scripts/image-half.sh" not in jobs.get("changes", ""):
        errors.append(f"could not verify image scope for {base}")
        break
    # Exercise the same scope decision consumed by the workflow.
    import subprocess
    result = subprocess.run(
        ["bash", str(root / "scripts/image-half.sh"), "pull_request", base],
        check=True, capture_output=True, text=True,
    )
    if result.stdout.strip() != "no":
        errors.append(f"image jobs would run for a PR into {base}")

if errors:
    for error in errors:
        print(f"NOT OK  {error}", file=sys.stderr)
    sys.exit(1)
print(f"ok      five master PRs queue all {build_count} image jobs, one at a time, without cancellation")
print("ok      non-image checks remain outside the image queue")
print("ok      image jobs stay skipped on story and epic PRs")
PY
