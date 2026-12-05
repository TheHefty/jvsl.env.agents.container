# Limiting CI concurrency without delaying pull requests

The developer's line, from the retro of 2026-11-26: *Como limitar a concorrência do CI sem atrasar
os PRs.* This guide is the material to study before writing about it. It is not the post.

## The problem

On 2026-11-26 six pull requests (#398–#403) were opened within half an hour, and each one that
touched code started this repository's whole pipeline. Then each merge started it again on
`master`. The runs that evening, from `gh run list --workflow CI`:

| started (UTC) | event | branch |
|---|---|---|
| 22:30 – 22:59 | pull_request | the six task branches, one run each |
| 23:09, 23:10, 23:12, 23:12 | push | `master`, four merges in three minutes |
| 23:13 | pull_request | `feat/editor-measures-service`, after master was merged into it |
| 23:39, 23:39 | push | `master`, two more merges |

At 23:00:58Z the `core-booted` job of #403 failed in "docker build core only" with
`429 Too Many Requests` on a blob of `ghcr.io/linuxserver/baseimage-debian`. That job had logged in:
its log shows `Login Succeeded` at 22:59:48Z, seventy seconds earlier. A rerun passed. Nothing in the
change was wrong. The registry was refusing the burst.

So the question has two halves. **How many heavy jobs are in flight at once**, which is what the
registry saw. **How long a pull request waits for `ci-green`**, which is what the developer sees.
Any limit trades one against the other. The work is to find the limits that cut the first without
growing the second.

## Fundamentals

**What one run costs here.** `.github/workflows/ci.yml` defines 39 jobs. The heavy ones pull the
base image and run `docker build`:

- `core-build` (`.github/workflows/ci.yml:578`);
- `core-booted` (`.github/workflows/ci.yml:629`), which builds core a second time on purpose
  (`.github/workflows/ci.yml:636-641`);
- `stack-build` (`.github/workflows/ci.yml:725`), a matrix with one job per stack
  (`.github/workflows/ci.yml:737-740`, `fail-fast: false`). There are ten stacks under `stacks/`.

That makes at least twelve pulls of the same base image per run (`core/Dockerfile.frag:19` pins it
by digest). Six runs in half an hour, plus the merges, is well over a hundred pulls of one image
from one repository's runners.

**The scope gate already removes whole runs' worth of builds.** `scripts/changed-scope.sh` lets a
Markdown-only change skip every image job. The `changes` job pipes the paths from
`scripts/changed-paths.sh` into it (`.github/workflows/ci.yml:36-52`). That limits *what* runs. It
does nothing about *how many runs at once*.

**GitHub Actions has two native controls for "how many at once".**

1. **`concurrency`**, at workflow or job level. A *group* is any string or expression, and "at most
   one running job or workflow in a concurrency group at any time" is allowed. A new run queued in a
   group replaces the run already *pending* there. That is the default `queue: single`, and
   `queue: max` keeps up to 100 pending. `cancel-in-progress: true` also cancels the one *running*.
   It cannot be combined with `queue: max`. The documented pattern for pull requests is
   `group: ${{ github.workflow }}-${{ github.head_ref || github.run_id }}`: `head_ref` exists only
   on `pull_request`, so other events fall back to the unique `run_id` and never cancel each other.
   Group names must be unique across workflows, or one workflow cancels the other's runs.
2. **`strategy.max-parallel`**, on a matrix job: "the maximum number of jobs that can run
   simultaneously … even if there are runners available". Without it, the matrix runs as wide as the
   runners allow. That default is not stated on the page read (inference); check the
   `jobs.<job_id>.strategy.max-parallel` entry of the workflow syntax reference.

**What the registry limits.** GitHub's Container registry documentation describes anonymous and
`GITHUB_TOKEN` access, but publishes no pull rate limit (inference: the limit exists, as the 429
shows, and its numbers are not documented on the page read; check GitHub's registry and API
rate-limit pages, or the response headers of a refused pull). The 2026-11-04 incident was anonymous
pulls (`scripts/ci-image-pulls-are-authenticated.test.sh:1-8`). The 2026-11-26 one was
authenticated. Authenticating raised the ceiling, and a large enough burst still reaches it.

## What goes wrong without it

- **A burst fails for the registry's reason, not the change's.** A red `core-booted` reads as a
  broken build until someone opens the log. Here it cost a rerun and a delayed merge for #403.
- **Superseded runs keep spending.** With no `concurrency` anywhere in `.github/workflows/` (no
  match for `concurrency` in any of the three workflow files), a second push to a pull request does
  not stop the first run. #401 ran its whole pipeline twice, once before and once after `master` was
  merged into it, and both ran to the end.
- **`master` runs pile up after merges.** Four pushes to `master` in three minutes produced four full
  runs. Only the last one describes the branch as it now is. The earlier three still pulled the
  image twelve times each.
- **Retries make the burst worse.** A rerun of a 429 job adds pulls to the burst that caused it.
  The image already retries its own fetches (#395, `scripts/every-fetch-retries.test.sh`), but a
  pull of the base image happens before any of that code runs.

## How the project solves it

Today, partly, and only on two of the three axes:

- **Fewer runs that build:** the scope gate (`scripts/changed-scope.sh`,
  `.github/workflows/ci.yml:36-52`) and a skipped job counting as green
  (`scripts/ci-green.sh:5-11`, `:27`).
- **A higher ceiling per pull:** every image-building job logs in to ghcr.io before it pulls, token
  on stdin, and a failed login only warns (`.github/workflows/ci.yml:751-758`, guarded by
  `scripts/ci-image-pulls-are-authenticated.test.sh`).
- **Nothing on how many at once.** No `concurrency`, no `max-parallel`.

What the documented controls would do here, worked through:

1. **Cancel superseded pull-request runs.** At workflow level,
   `concurrency: { group: ci-${{ github.head_ref || github.run_id }}, cancel-in-progress: true }`.
   A push to a pull request stops that pull request's previous run. Pushes to `master` fall back to
   `run_id` and are never cancelled. That keeps every merge's run, which matters because a run on
   `master` is the record of what the branch was. Effect on 2026-11-26: #401's first run would have
   stopped when the merge was pushed. No pull request waits longer, because the run that is
   cancelled is one nobody will read.
2. **Cap the matrix.** `max-parallel` on `stack-build` spreads its ten pulls over time. This one
   *does* delay a pull request: ten stacks at `max-parallel: 5` take roughly two rounds of the
   slowest stack instead of one (inference: the stack builds are not equally long; measure with
   `gh run view --json jobs` before choosing the number).
3. **Serialise `master` without cancelling it.** A group such as
   `ci-master` with `cancel-in-progress: false` runs one `master` run at a time and keeps only the
   newest pending one. The four 23:09–23:12 runs would have become one running and one pending, with
   two dropped. Whether dropping an intermediate `master` run is acceptable is a decision. It means
   some merge commits never get their own green check.
4. **Pull once, use many times.** Export the base image once per run and load it in each job, or
   use a registry mirror or cache. `.github/workflows/ci.yml:636-641` records why the project did not
   share the *built* image between jobs: "a multi-gigabyte tarball through the artifact store, which
   is not obviously cheaper and is certainly less legible". The base image alone is smaller than the
   built one (inference: compare `docker image inspect` sizes), so the same reasoning has to be
   redone for it, not assumed.

## Trade-offs

**Recorded decisions.**

- The second core build in `core-booted` is paid deliberately, so a red says which half broke
  (`.github/workflows/ci.yml:636-641`).
- `pull_request` has no branch filter, deliberately, so stacked and epic/story pull requests get CI
  (`.github/workflows/ci.yml:16-21`, guarded by `scripts/ci-runs-on-epic-and-story-bases.test.sh`).
  A `concurrency` group must not quietly reintroduce what the filter was removed to avoid. A group
  keyed on the *base* branch, for example, would make pull requests into one epic cancel each other.
- `ci-green` fails on `cancelled` (`scripts/ci-green.sh:10-11`). A run cancelled by
  `cancel-in-progress` reports a red `ci-green` for its commit. On a pull request that is harmless,
  because the newer run reports for the newer head. On `master` it would leave a red check on a
  commit that was fine, which is one more reason never to cancel `master` runs.

**Implicit decisions** (made by not choosing):

- Unbounded parallelism, by having no `concurrency` and no `max-parallel`. Fastest when the
  registry cooperates, and fragile when several pull requests land together, which the epic workflow
  agreed in #398 makes more common: tasks into a story, stories into an epic, each a pull request.
- Every merge's `master` run is kept and runs in full.

**What the agent discovered** (2026-11-26):

- Authentication did not prevent the 429. The ceiling moved, and the burst reached it anyway.
- The burst came as much from merges as from pull requests: six of the evening's thirteen runs were
  pushes to `master`.

The axis to keep in view: options 1 and 3 cost no pull request any time, option 2 costs time on
every pull request that builds, and option 4 costs complexity in the workflow.

## Sources

- GitHub Docs, *Control the concurrency of workflows and jobs*:
  https://docs.github.com/en/actions/writing-workflows/choosing-what-your-workflow-does/control-the-concurrency-of-workflows-and-jobs
- GitHub Docs, *Running variations of jobs in a workflow* (`max-parallel`, `fail-fast`):
  https://docs.github.com/en/actions/writing-workflows/choosing-what-your-workflow-does/running-variations-of-jobs-in-a-workflow
- GitHub Docs, *Workflow syntax for GitHub Actions* (`concurrency`, `strategy`):
  https://docs.github.com/en/actions/writing-workflows/workflow-syntax-for-github-actions
- GitHub Docs, *Working with the Container registry*:
  https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry
- This repository: `.github/workflows/ci.yml`, `scripts/changed-scope.sh`, `scripts/changed-paths.sh`,
  `scripts/ci-green.sh`, `scripts/ci-image-pulls-are-authenticated.test.sh`; the run of #403's
  `core-booted` on 2026-11-26 (job 140209968269); the 2026-11-04 incident, run 41776574299, and
  commit 9873ad0 (#359).

## Points for the post

- The 429 that happened *after* `Login Succeeded`: authentication raises a ceiling, it does not
  remove one.
- Count the pulls, not the runs: one run here is twelve pulls of one image, and a merge is a run too.
- `concurrency` keyed on `head_ref || run_id` cancels only what nobody will read, which is why it
  costs a pull request no time, and why it leaves `master` alone.
- `max-parallel` is the one control that trades a pull request's wait for the registry's peace.
  Measure the stacks before picking the number.
- A cancelled run is red to a gate that counts `cancelled` as failure, so cancelling `master` runs is
  not free.
