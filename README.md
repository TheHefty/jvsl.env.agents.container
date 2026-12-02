# Agent Containers

![Agent Containers icon](icon.png)

A Visual Studio Code extension that gives every project its own development container, built for
working with AI coding agents. It composes the image from the stacks a project needs, builds it,
writes the dev container configuration, and reopens the window inside it.

Installing the extension is the only setup a project needs. The image's definitions ship inside the
extension, so a project carries no template, no submodule and no setup script.

## Why

- **The editor stays on the host.** Only the toolchains, the agents and a nested Docker daemon run
  inside the container, under its CPU and memory limits. The editor is never starved by a build it
  is displaying.
- **Agents run sandboxed by default.** Claude Code, the OpenAI Codex CLI and OpenCode start inside
  [`ai-jail`](https://github.com/akitaonrails/ai-jail), which confines them to the workspace.
- **One project, one container.** Each project declares its stacks, versions and resource limits in
  a small manifest at its root, and gets its own image and its own Docker daemon. Claude Code's
  sign-in and settings come from the host's `~/.claude` (the distro user's, for a project in WSL),
  so they are set up once, not per project. Codex's and OpenCode's logins live on the project's own
  `/config` volume instead, so each project signs in to them once and keeps it across rebuilds.

## Requirements

| | |
|---|---|
| **Host** | Linux, with Docker; or Windows, with the project in a WSL distro (Docker in the distro or from Docker Desktop) or on the Windows filesystem (through Docker Desktop, without which opening it is refused, naming what to install or start). macOS is not supported |
| **Editor** | Microsoft's build of Visual Studio Code, 1.90 or newer |
| **Extension** | [Dev Containers](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers), installed automatically as a dependency |

Dev Containers is licensed only for Microsoft's build of VS Code, which is why other builds are not
supported.

## Installation

The extension is distributed as a `.vsix` package. Build it from source:

```sh
npm ci
npm run package
code --install-extension jvsl-env-agents-container.vsix
```

CI also publishes the package as a build artifact named `vsix` on every run that changes code.

## Getting started

Open the Command Palette and run one of:

| Command | What it does |
|---|---|
| **Agent Container: Create a Project…** | Asks for stacks, versions, limits and a location. It writes the project, initialises git, builds the image and reopens the window inside the container |
| **Agent Container: Open a Project…** | Opens an existing folder. A folder without a manifest goes through the same questions a new project answers |
| **Agent Container: Build the Image** | Composes and builds the image in a terminal, without reopening the window |
| **Agent Container: Configure Stacks and Limits** | Changes the project's stacks and resource limits |
| **Agent Container: Show What Was Detected** | Reports what the extension read about the host and the project |
| **Agent Container: Show the Work** | Opens the project's tracker as a board, read-only, when the manifest turns the tracker on |

The same entries are available from the **Agent Container** view in the Explorer.

Beside it, the **Study** view lists the project's study topics: the guides the study skill builds
under `docs/study/`, each with its state in the tracker. Two commands go with it:

| Command | What it does |
|---|---|
| **Agent Container: Open a Study Topic** | Opens a topic's guide in a page, with its state and the moves the developer can make on it |
| **Agent Container: Read the Study Topics Again** | Re-reads `docs/study/` and refreshes the view |

## The project manifest

A project is described by `.agent-container.stack.json` at its root. The extension writes it and
keeps it up to date, and it can also be edited by hand:

```json
{
  "node": "22",
  "python": "3.12",
  "limits": {
    "cpus": 4,
    "memory": "6g"
  }
}
```

Each stack is a key, and its value is the version to install. Limits apply to the whole container.

A project that needs system packages from Debian lists them, and every build installs them:

```json
{
  "cpp": "14",
  "packages": ["libsdl2-dev"]
}
```

Only package names are accepted (lower case, digits, `+`, `.` and `-`). Anything else stops the
build before it starts, because the install runs as root. The agent cannot install packages inside
the container, and a package installed there by hand would not survive a rebuild.

## Stacks

`android` · `cpp` · `dotnet` · `golang` · `java` · `node` · `php` · `python` · `ruby` · `rust`

Each stack lives in [`stacks/`](stacks/) with the versions it offers, the image fragment that
installs it, and the editor extensions it recommends. A stack added there becomes available to
every project.

## What every image includes

| | |
|---|---|
| **Agents** | Claude Code, the OpenAI Codex CLI and OpenCode, each started through `ai-jail` |
| **Toolchain base** | Debian trixie, Git with LFS, the GitHub CLI, Node.js and Rust |
| **Containers** | A nested, rootless Docker daemon, so builds never reach the host's Docker socket |
| **Long-term memory** | [`ai-memory`](https://github.com/akitaonrails/ai-memory), enabled per project by an `.ai-memory.toml` file |
| **Work tracker** | [`beads`](https://github.com/steveyegge/beads), enabled per project with `"beads": true` in the manifest |
| **Reaper** | A service that every five minutes removes what dead runs left behind, each kind of leftover being an executable in `/usr/local/lib/jvsl/reapers.d`. Every image has one for what a dead browser-test run leaves (Chrome, chromedriver, the runner, Vite, and unused profiles in `/tmp`), and the java stack adds two: Testcontainers containers that no live JVM could still own, and Kotlin daemons or Java language servers whose owner is gone. Every removal is one line in `docker logs` and in `/config/.local/state/jvsl/decisions.log`, the log the boot hooks write their decisions to as well; `jvsl-decisions`, in a terminal of the container, shows it grouped by boot, the newest first. Switched off per project with `"reaper": false` in the manifest |
| **Editor measures** | A service that publishes, for the agent to read without seeing a process, the resident memory of the Java language server, the Gradle daemon and the VS Code server with only each JVM's `-X`/`-XX` arguments (every 30 seconds), and the size of `~/.gradle`, `~/.vscode-server` and their first-level folders (every ten minutes), to `/config/.local/state/jvsl/measures/editor.json`, a folder the agents' sandbox maps read-only and nothing else beside it |
| **Working agreements** | The normative documents in [`docs/agent/`](docs/agent/), in English and Portuguese, installed where the agents read them |

Tools downloaded from release pages (`ai-jail`, `ai-memory`, `beads` and `shellcheck`) are pinned to
a version and verified against a checksum. The agent CLIs are deliberately unpinned and install their latest
release on each build.

## Security model

- **The jail confines the filesystem against an agent that does not use Docker; the boundary that
  contains is the container's.** The nested rootless Docker daemon's socket is mapped into the
  sandbox, and through it an agent can start a container that reaches the container's own root
  filesystem — writing `.vscode/` through the jail's read-only map among it. What this protects is
  the host from the container's workload, not the container from code somebody chose to run in it;
  see [SECURITY.md](SECURITY.md).
- **The host's identity stays out of the agents' reach.** The SSH agent, the host's git credential
  helper and the host's `~/.gitconfig` never reach the container. The editor itself forwards a GPG
  agent and an X11 socket when it attaches, and no setting disables that; the agents' sandbox keeps
  both out of the agents' reach, but other processes in the container can see them.
- **Workspace Trust stays on.** The extension never disables it.
- **The agents' sandbox can be tightened by a project, never widened.** A project's `.ai-jail` file
  may restrict it further. Anything that grants more is decided in the image.
- **Credentials reach an agent as files, never as environment variables.** A variable passed into
  the sandbox would be readable from the process table by anything else in the container.

## Development

```sh
npm test             # unit tests
npm run typecheck    # type checking (the test runner strips types without checking them)
npm run test:bundle  # builds the bundle and checks what the package contains
npm run package      # builds the .vsix
npm run lint         # ESLint with type-aware rules, and shellcheck over every shell script
```

`npm ci` enables the git hooks in [`.githooks/`](.githooks/): the pre-commit runs the lint, the
pre-push the type check, the unit tests and the bundle. CI runs the same lint as a required job.

Shell scripts are tested by a `*.test.sh` beside each one. Every test has a job in
[`.github/workflows/ci.yml`](.github/workflows/ci.yml), and CI also builds an image for each stack
and runs that stack's own checks inside it.

## Documentation

- [`docs/CHARTER.md`](docs/CHARTER.md): what the project is for and what it deliberately does not do
- [`docs/SRS/`](docs/SRS/): requirements, epics and stories
- [`docs/agent/`](docs/agent/): how work is done here, and in every project that uses the image

## Licence

MIT. See [`LICENSE`](LICENSE).
