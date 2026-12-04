# Epic: the Antigravity CLI runs in the container, sandboxed like the other agents

**`agy`, Google's Antigravity CLI, is in every image, behind the same ai-jail wrapper as `claude`,
`codex` and `opencode`, with its login on the persistent volume.**

Proposed for the SRS gate on 2026-12-04, at the refinement.

### The problem

Google replaced Gemini CLI with the Antigravity CLI, `agy`, in May 2026: a standalone binary, no
Node.js, installed by a script that reads a per-platform manifest and verifies the archive's sha512.
The developer wants it in the environment beside Claude, Codex and OpenCode, held by the same jail.

What was found before the grilling, on 2026-12-04:

- **The manifest is the release channel.** `install.sh` reads
  `https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests/<platform>.json`,
  which names a version, a versioned archive URL on `storage.googleapis.com/antigravity-public/` and
  its sha512 (1.5.24 that day, for `linux_amd64` and `linux_arm64`). The script then runs
  `agy install`, which edits shell profiles.
- **ai-jail 2.6.4 has a `gemini` preset**, and `agy` keeps its state in
  `~/.gemini/antigravity-cli/`.
- **Not known yet**, and left to a spike that is thrown away: how `agy` keeps its login without a
  system keyring (on a desktop it uses Secret Service), how its auto-updater is turned off, and
  whether it reads `AGENTS.md` and discovers skills in `~/.agents/skills`.

**Decided by João Lima before any story** (the grilling of 2026-12-04):

| | chosen | over |
|---|---|---|
| version | unpinned: at each image build, the manifest is read and the archive it names is downloaded and checked against the sha512 it gives — no remote script runs | Google's `install.sh` piped to bash; installing on first use into the volume; a pinned version and digest |
| projects | every image, like the other agents | a Configure switch per project |
| login | kept on the persistent volume under `~/.gemini`, surviving rebuilds; if the spike finds `agy` cannot keep it without a keyring, the story says so rather than faking it | signing in each session |
| self-update | turned off, a newer `agy` coming with the next rebuild; if it cannot be turned off, it fails quietly, once, not on every run | left to try and fail |
| rules | the project's `AGENTS.md`, read natively if `agy` does, and the image's skills | `MODES.md` and `RULES.md` written into `agy`'s own location |
| its Google login | a Google account used only for `agy`, never the developer's own — the threat model's T8 | the developer's account, accepted as `~/.codex/auth.json` is |

**Deadline and hours:** none — this repository's charter predates the rule and records neither, and the developer judged the work to fit.

Threat model: amended in this pull request — a Google account login is named among what has value, and a new T8 records its control, in the developer's words at the grilling of 2026-12-04.

| # | Story | Why in that order |
|---|---|---|
| 1 | `agy` is installed from Google's manifest and runs sandboxed, keeping its login | the CLI, its wrapper and its login |
| 2 | `agy` reads the project's `AGENTS.md` and discovers the image's skills | needs `agy` running in the jail |

## Story 1: `agy` is installed from Google's manifest and runs sandboxed, keeping its login

What it adds:
- The core fragment reads the manifest for the image's platform, downloads the archive it names,
  checks it against the sha512 it gives, and installs the binary. A manifest that cannot be read, or
  an archive whose sha512 differs, fails the build naming the URL and both values.
- `agy` on PATH is a wrapper that runs it under ai-jail with the `gemini` preset, as `codex.sh` and
  `opencode.sh` do; `/usr/bin/agy` stays reachable by path for a deliberate unjailed run.
- Its login lives under `~/.gemini` on the persistent volume and survives a rebuild.
- The auto-updater is off.
- The first run says, once, that `agy` is to be signed in with a Google account used only for it.

Threat model: amended in this pull request — T8.

```gherkin
Scenario: the image carries agy at the version the manifest named
  Given the manifest for the image's platform names a version, an archive and its sha512
  When the image's build fetches agy
  Then agy reports that version
  And the archive matched the sha512 the manifest gave

Scenario: an archive that does not match fails the build
  Given a manifest whose sha512 does not match the archive it names
  When the image's build fetches agy
  Then the build fails naming the archive's URL and both hashes

Scenario: agy runs inside the jail
  Given a container built with agy
  When the developer runs agy
  Then it runs under ai-jail with the gemini preset

Scenario: agy's login survives a rebuild
  Given agy signed in inside the container
  When the container is rebuilt from a new image
  Then agy starts already signed in

Scenario: agy does not try to replace itself
  Given a container built with agy
  When agy starts with a newer version published
  Then it does not try to update itself
  And it says nothing about an update on every start

Scenario: the first run asks for an account used only for agy
  Given a container where agy has never been signed in
  When the developer first runs agy
  Then it says once to sign in with a Google account used only for agy
```

## Story 2: `agy` reads the project's `AGENTS.md` and discovers the image's skills

What it adds:
- `agy` reads the project's `AGENTS.md`, as Codex and OpenCode do, if it reads it natively; if it
  does not, the story says how it is pointed at it.
- The image's skills reach `agy` the way they reach Codex and OpenCode, and the skill-discovery
  checks in `core/image.test.sh` and `core/booted.test.sh` include `agy`.

Threat model: unchanged — it points `agy` at files the other agents already read.

```gherkin
Scenario: agy works by the project's AGENTS.md
  Given a project whose AGENTS.md carries its rules
  When agy starts in that project
  Then the rules in AGENTS.md are in its context

Scenario: agy discovers the image's skills
  Given a container built with agy
  When agy lists the skills it can use
  Then the image's skills are among them
```
