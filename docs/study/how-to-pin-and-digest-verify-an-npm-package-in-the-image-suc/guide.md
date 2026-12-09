# Pinning and digest-verifying an npm package in the image, without freezing updates

The developer's line from the retro of 2026-12-08: *"Fixar dependências npm: como fixar e verificar o
digest de um pacote npm na imagem, como o codex, sem travar as atualizações."*

## The problem

The image installs three agent CLIs from npm with no version at all:

- `RUN npm install -g @anthropic-ai/claude-code` at `core/Dockerfile.frag:522`;
- `RUN npm install -g @openai/codex` at `core/Dockerfile.frag:533`;
- `RUN npm install -g opencode-ai` at `core/Dockerfile.frag:543`.

That is deliberate. `docs/RULES.md:41-59` records it as this repository's one exception to the
inherited rule "pin a version and verify a digest": a pinned CLI froze at whatever number someone
last typed, and a regression in an agent CLI shows itself at once, where one in the sandbox does
not. The exception names its cost as "two rebuilds of the same commit can install different agent
versions" (`docs/RULES.md:56-58`).

On 2026-12-09 a different cost showed up, one the exception does not name. In the first attempt of
the CI run for #520 (run 48196711632, job `core-booted`):

- at 02:04:10 UTC the build ran `npm install -g @openai/codex` and printed `added 1 package in 2s`;
  the step was `DONE`, and the image built;
- at 02:06:43 `core/booted.test.sh:620` ran `codex --version` in the booted container, and codex
  died with `Error: Missing optional dependency @openai/codex-linux-x64. Reinstall Codex: npm
  install -g @openai/codex@latest`, thrown from `bin/codex.js:108`.

The registry's own timestamps (`npm view @openai/codex time --json`) put `0.175.0` at
02:00:04.501 and `0.175.0-linux-x64` at 02:00:35.281. The install ran three and a half minutes
after both existed, and still got only the first.

So the question is wider than "how do I pin". It is: how does the image keep "always the newest
agent CLI" and still never ship one that is half there, and how would a digest fit into an
install that has no version to attach a digest to.

## Fundamentals

### What `@openai/codex` actually is

`npm view @openai/codex@0.175.0 optionalDependencies bin --json` shows the shape:

```
"optionalDependencies": {
  "@openai/codex-linux-x64":   "npm:@openai/codex@0.175.0-linux-x64",
  "@openai/codex-linux-arm64": "npm:@openai/codex@0.175.0-linux-arm64",
  ... darwin and win32 the same way ...
},
"bin": { "codex": "bin/codex.js" }
```

The package named `@openai/codex` is a small JavaScript launcher. The Rust binary that does the
work lives in a platform package, and each platform package is **another version of the same
package**: `0.175.0-linux-x64` is a version of `@openai/codex`, reached through an npm alias
(`npm:<name>@<version>`). One release is therefore seven publishes to one package name, the
launcher and six platforms, a few minutes apart. For 0.175.0 the launcher went first and the last
platform landed 5 m 36 s after it.

At run time `bin/codex.js` looks for the platform package that matches the machine and throws the
error above when it is not installed.

### What npm does with an optional dependency it cannot get

`optionalDependencies` means "install it if you can, and carry on if you cannot". npm's
documentation for `package.json` says so directly: a dependency there is one where npm should
proceed if it cannot be found or fails to install. That is how a single package serves six
platforms: on Linux x64 the five others are skipped because their `os`/`cpu` fields do not match.
The same mechanism skips the one that *does* match if npm cannot resolve it, and it does so
without failing the install. `added 1 package` is npm reporting exactly that.

### Why an install three and a half minutes late saw a half-published release

npm resolves a version from the package's *packument*, the JSON document listing every version.
The registry serves it through a CDN; on 2026-12-09 a request for
`https://registry.npmjs.org/@openai%2fcodex` with the install `Accept` header answered
`cache-control: public, max-age=300` and `cf-cache-status: HIT`. A packument cached between 02:00:04
and 02:00:35 lists `0.175.0` and its `latest` tag but not `0.175.0-linux-x64`, and may be served for
up to five minutes. An install at 02:04:10 falls inside that window. (inference: the run's logs do
not show which packument npm received; the timing and the headers fit, and `npm install --loglevel
http` during a release would show it.)

### What a digest means in npm

Every published tarball has an `integrity` field, a Subresource Integrity string such as
`sha512-sKjmKQ…` (that one is `0.175.0`'s launcher, from `npm view @openai/codex@0.175.0
dist.integrity`). npm verifies a downloaded tarball against it. A **lockfile**
(`package-lock.json`) records the resolved version *and* the integrity of every package in the tree,
optional ones included, and `npm ci` installs exactly that tree and refuses on a mismatch. That is
npm's equivalent of the `sha256sum -c` lines the image uses for its other downloads (ai-jail at
`core/Dockerfile.frag:615`, ai-memory at `:692`, beads at `:814`).

`npm install -g <name>` takes no lockfile, so a global install has no digest to check against
anything you wrote down. A digest needs a version first.

## What goes wrong without it

- **A broken CLI ships, silently.** The build is green; the image is wrong. In CI, `booted.test.sh`
  caught it because it runs `codex --version` (`core/booted.test.sh:620`). A project's own rebuild
  runs no such test: the developer finds out when codex fails to start, with an error that tells
  them to reinstall something they never installed.
- **The failure points at the wrong change.** #520 was a change to how codex reaches ai-memory.
  Its CI went red in a codex test, which is exactly where a reviewer would look for a bug in that
  change. Only the error text and the registry's timestamps showed it was the registry.
- **The same window exists for the other two CLIs** in the shape of their packaging. Whether
  `claude-code` or `opencode-ai` use per-platform optional dependencies is not checked here
  (inference: `npm view <name> optionalDependencies` answers it for each).
- **Without a version, nothing can be verified.** The image proves ai-jail is the artifact it
  meant, byte for byte; for the agent CLIs it can prove nothing about what it got. The exception
  accepts that on purpose, and that is fine as long as the failure it allows is loud.

## How the project solves it

Today it does not, beyond the CI test that happened to catch it:

- The three `RUN npm install -g` lines (`core/Dockerfile.frag:522`, `:533`, `:543`) check nothing
  after installing.
- `core/booted.test.sh:618-624` starts `claude --version` and `codex --version` at once in the
  booted container; that is what failed on #520, and only in CI.
- Debt `jvsl_env_agents_container-o71`, recorded at the refinement of 2026-12-08, holds the fix
  to be planned.

The repository already has two patterns worth comparing:

- **Pinned and digest-checked**, for everything that is not an agent CLI: a version in the URL
  and a sha256 beside it, as for ai-jail at `core/Dockerfile.frag:613-618`. The build fails on
  any other byte.
- **Unpinned but verified**, for `agy`: `core/build/fetch-agy.sh:25-40` reads Google's manifest,
  which names the current version, its URL and its sha512, and checks the archive against that
  sha512. Newest every time, and still a digest. It works because the publisher hands out version
  and hash together, in one document.

npm offers the same pairing: the packument gives each version together with its integrity. What
the npm path lacks is a check that the release is **whole** before it is taken.

## Trade-offs

### Recorded decisions

- The agent CLIs are unpinned, on purpose (`docs/RULES.md:41-59`, `core/Dockerfile.frag:500-521`).
  Any fix that brings back a hand-edited version number reverses that decision and has to argue
  it there first ("Widening it is a decision, not a precedent", `docs/RULES.md:59`).
- Everything else is pinned with a digest, and a pin bump is a deliberate step with the release
  notes read (`docs/agent/en/RULES.md`, "Dependencies fetched at build time").

### Implicit decisions

- The build trusts npm's exit code as proof that the CLI works. On 2026-12-09 that proof was
  wrong.
- A project's rebuild is trusted to be as good as CI's. CI has `booted.test.sh`; a project does
  not.

### What the agent found, and the shapes it leaves to weigh

1. **Fail loudly in the build.** Follow each install with the CLI's own smoke check (`codex
   --version`) in the same `RUN`, so a half-published release fails the build, naming itself,
   instead of shipping. Cheapest; keeps "newest"; retrying the job works once the CDN catches up.
   It does not add a digest.
2. **Retry only this failure.** Wrap 1 in a loop that waits and reinstalls when the smoke check
   fails, a few minutes at most. Turns most of these into a slower green build. It hides a real,
   lasting break for as long as the loop runs, so it needs a cap and a message.
3. **Take the newest release that is old enough to be whole.** Resolve the version first, from the
   packument's `time` field, as the newest whose launcher and every platform version have existed
   for some hours; then `npm install -g @openai/codex@<that version>`. Still no hand-edited number,
   and the version is known before install, so its `dist.integrity` can be read and logged. npm's
   `--before=<date>` does the date filter for a whole tree (`npm config ls -l` shows `before =
   null` in npm 10.9.9 here). Some package managers have a minimum-release-age setting for exactly
   this (inference: check the pnpm and npm changelogs for `minimumReleaseAge` /
   `min-release-age`). Cost: hours behind the newest, which the exception was written to avoid.
4. **A lockfile, bumped by a bot.** A tiny `package.json` and `package-lock.json` per CLI in the
   tree, installed with `npm ci`, every integrity checked; Renovate or Dependabot opens a pull
   request on each release. This is a real pin with a real digest, and the bump stops being
   manual. It is also exactly what the exception removed: two builds of one commit now install the
   same thing, and a fix in the CLI waits for a merge. Your study on GitHub Actions
   (`docs/study/como-fixar-github-actions-por-sha-sem-transformar-cada-bump/guide.md`) is the same
   trade, worked through for Actions.

1 is almost free and closes the silent failure. 3 and 4 add a digest at the price of lag. 2 is a
comfort on top of 1, not a replacement for it.

## Sources

- npm Docs, `package.json`, section "optionalDependencies":
  https://docs.npmjs.com/cli/v10/configuring-npm/package-json#optionaldependencies
- npm Docs, `package-lock.json` and the `integrity` field:
  https://docs.npmjs.com/cli/v10/configuring-npm/package-lock-json
- npm Docs, `npm ci`: https://docs.npmjs.com/cli/v10/commands/npm-ci
- npm Docs, config `before`: https://docs.npmjs.com/cli/v10/using-npm/config#before
- W3C, Subresource Integrity (the format of `integrity`): https://www.w3.org/TR/SRI/
- The registry itself: `npm view @openai/codex@0.175.0 optionalDependencies dist.integrity bin
  --json`, `npm view @openai/codex time --json`, `npm view @openai/codex dist-tags --json`, and the
  headers of `https://registry.npmjs.org/@openai%2fcodex`, all read on 2026-12-09.
- CI run 48196711632, attempt 1, job `core-booted`: `gh run view 48196711632 --attempt 1
  --log-failed`.
- In this repository: `core/Dockerfile.frag:500-543`, `:613-618`; `core/build/fetch-agy.sh:25-40`;
  `core/booted.test.sh:618-624`; `docs/RULES.md:41-59`.

## Points for the post

- The build was green and the image was broken: `added 1 package` was npm reporting the bug.
- One npm package, seven publishes: how a platform binary rides in as an optional dependency, and
  why "optional" means "skipped quietly" when the one you need is missing.
- Three and a half minutes late and still too early: a five-minute CDN cache on the version list
  stretches a 31-second publish gap.
- "Unpinned" and "unverified" are two decisions. `agy` is unpinned and still digest-checked; the
  npm CLIs could be too.
- What the cheapest fix buys: a smoke check in the same `RUN` turns a silent ship into a loud
  build failure, without giving up "always the newest".
