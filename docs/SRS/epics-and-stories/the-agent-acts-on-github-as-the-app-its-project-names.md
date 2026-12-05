# Epic: the agent acts on GitHub as the App its project names

**In a project that names a GitHub App, the agent acts on GitHub as that App, never as the developer.**

From GitHub #447. Proposed for the SRS gate on 2026-12-04.

### The problem

The agent works in the container with the developer's own `gh` login: `core/bin/jail-common.sh` maps
the whole `~/.config/gh` into the jail, so `hosts.yml` crosses with it. That login is usually admin
on the project. Whatever the agent can be talked into doing, it does as the owner: it merges pull
requests, pushes past rulesets that let admins bypass, changes repository settings, and dispatches
workflows.

A project can already narrow this on GitHub's side, by giving the agent a GitHub App that holds
contents and pull requests write and nothing else, and by requiring the owner's approval on the
default branch. What it cannot decide is how the App's credential reaches the agent: a project's
`.ai-jail` can tighten the map and never widen it, and a credential crosses as a file, never as a
variable. That part is the image's, which is why it is an epic here.

**Decided by João Lima before any story** (the grilling of 2026-12-04):

- **Opt-in, per project.** A project that names an App gets it, and the developer's login no longer
  reaches that project's jail. A project that names none keeps today's behaviour — **and says so
  once at boot**: that the agent acts on GitHub as the owner, and how to give it an App. The default
  is kept, never invisible.
- **Named by answering.** The App ID, the installation ID and the key's path on the host are asked in
  the extension's Configure flow and kept in the project's manifest, as every other setting is.
- **The key is read by no process the developer's user runs.** Builds and terminals run as the same
  user as the jail, so a key the jail could read would be readable by every build. A service outside
  the jail, running as root, holds the key readable by root only and mints the installation token;
  the jail maps the folder the token is written to, read-only. This is the shape of the editor's
  measures (T6).
- **Tokens are minted by a script in the image**, signing the App's JWT with `openssl` and asking
  GitHub for an installation token with `curl`. No new dependency to pin.

**Deadline and hours:** none — this repository's charter predates the rule and records neither, and the developer judged the work to fit.

Threat model: amended in this pull request — the Security section's T1 control changes and a new T7 is added, in the developer's words at the grilling of 2026-12-04. The App's key is new data in the container, and the agent's GitHub credential is a new path into the jail.

| # | Story | Why in that order |
|---|---|---|
| 1 | a project names its GitHub App and the container receives the key | what the other two read |
| 2 | the agent's GitHub credential is the App's hour-long token | needs the key from story 1 |
| 3 | the container says when the agent acts as the owner, and why a token was not made | needs both: it speaks for each |

## Story 1: a project names its GitHub App and the container receives the key

What it adds:
- Configure asks whether the agent acts on GitHub as an App, and for its App ID, installation ID and
  the key's path on the host. The answers go in the project's manifest; the key itself never does.
- The extension binds the key into that project's container, read-only, where only root can read it.
- A project that answers no, or never answers, changes nothing.

Threat model: amended in this pull request — T7.

```gherkin
Scenario: a project names its App by answering
  Given a project opened in the extension
  When the developer answers Configure's GitHub App question with an App ID, an installation ID and a key on the host
  Then the project's manifest holds the two IDs and the key's host path
  And the manifest holds no key material

Scenario: the key reaches the container readable by root only
  Given a project whose manifest names a GitHub App
  When its container starts
  Then the App's key is in the container, readable by root alone
  And the developer's user cannot read it, inside the jail or outside

Scenario: a project that names no App is not changed
  Given a project whose manifest names no GitHub App
  When its container starts
  Then no App key is bound into it
```

## Story 2: the agent's GitHub credential is the App's hour-long token

What it adds:
- A root service outside the jail mints an installation token from the key, valid for one hour, and
  writes it to a folder of its own before the last one expires.
- In a project that names an App, the jail maps that folder read-only, and the agent's `gh` and git
  credential helper use the token, from a configuration directory of their own.
- In such a project, the developer's `~/.config/gh` is not mapped into the jail.

Threat model: amended in this pull request — T1 and T7.

```gherkin
Scenario: the agent pushes as the App
  Given a project whose manifest names a GitHub App installed on its repository
  When the agent pushes a branch from inside the jail
  Then GitHub records the push as made by the App

Scenario: the developer's login does not reach the jail
  Given a project whose manifest names a GitHub App
  When the agent asks gh who it is authenticated as
  Then gh names the App
  And the developer's hosts.yml cannot be read from inside the jail

Scenario: the token is renewed before it expires
  Given a project whose manifest names a GitHub App
  And an agent session that outlives one token
  When the agent pushes after the first hour
  Then the push succeeds with a newer token
```

## Story 3: the container says when the agent acts as the owner, and why a token was not made

What it adds:
- At boot, a project that names no App says once, where the developer looks: that the agent acts on
  GitHub as the owner, and how to name an App in Configure.
- When a token cannot be made — the key unreadable, GitHub refusing it, no network — the service
  says so, naming the key's path, the App and installation IDs and GitHub's answer, and the agent's
  next GitHub call fails with that reason instead of a bare 401.

Threat model: unchanged — it reports on what stories 1 and 2 add, and adds no surface, data or role.

```gherkin
Scenario: a project with no App says the agent acts as the owner
  Given a project whose manifest names no GitHub App
  When its container starts
  Then the boot log says once that the agent acts on GitHub as the owner
  And it says how to name an App in Configure

Scenario: a token that could not be made names why
  Given a project whose manifest names a GitHub App whose key GitHub refuses
  When the agent pushes from inside the jail
  Then the push fails naming the key's path and the App's IDs
  And GitHub's own answer is quoted
```
