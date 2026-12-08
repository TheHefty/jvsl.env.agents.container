# Epic: each project in a monorepo carries its own chain of documents

**In a monorepo, each project it declares has its own charter, SRS, conventions and planning, beside
the documents the root keeps for the whole.**

Proposed for the SRS gate on 2026-12-08, from the refinement of that day.

### The problem

The chain — charter, SRS, conventions, epic, story, task — is written for one project, and lives at
one place: `docs/CHARTER.md`, `docs/SRS/`, `docs/CONVENTIONS.md`, `docs/PLANNING/` at the
repository's root (`docs/agent/en/WORKFLOW.md`, the table of links). A monorepo holding several
projects that solve different problems has to put all of them in that one chain: one charter that
cannot say what any single project is for, one SRS that mixes their requirements, one set of
conventions for code written in different languages. Nothing in the rules says where a project's own
documents go, so each monorepo invents a place, or does without.

**Decided by João Lima before any story** (the refinement of 2026-12-08):

- **A project is declared, not guessed.** The project's manifest lists the monorepo's projects by
  name and path, and Configure asks for them. A folder is not a project because of its name or
  because it happens to hold a `docs/`.
- **The full chain per project.** Each declared project carries its own charter, SRS, conventions
  and planning under `<its path>/docs/`, laid out as the root's are. The root keeps a charter for the
  whole monorepo and the conventions every project shares.
- **One tracker, tagged.** The monorepo keeps one tracker at its root. Each epic names the project it
  belongs to with a label; an epic about the whole monorepo carries none.
- **The rules and Configure, not the skills.** The rules say where every document lives, and
  Configure declares the projects and lays out their documents. The ceremonies and their scripts keep
  reading the root's documents.

**Out of scope, and said so:** the skills do not change. `refine-propose` still checks the root's
SRS for its Security section, planning and refine do not filter by a project's label, and
`agent-container:conventions` drafts the root's conventions only. A story under a project's epic is
therefore checked against the root's threat model until a later epic carries the chain into the
skills. A tracker per project is not offered.

**Deadline and hours:** none — the charter sets no deadline or hours budget.

Threat model: unchanged — it moves where documents live and adds a manifest field the extension
already reads and writes; no new credential, mount, network path or role. The developer's answer at
the refinement of 2026-12-08.

| # | Story | Why in that order |
|---|---|---|
| 1 | a monorepo declares its projects in its manifest | what the other two read |
| 2 | each declared project gets its own chain of documents | needs the declaration from story 1 |
| 3 | the rules say where each document of a monorepo lives | says in words what stories 1 and 2 build |

## Story 1: a monorepo declares its projects in its manifest

What it adds:
- Configure asks whether the repository is a monorepo and, if it is, for each project's name and
  path. The answers go in the project's manifest.
- A path that does not exist, is outside the repository, or is declared twice is refused, naming it.
- A repository that answers no, or never answers, changes nothing.

Threat model: unchanged.

```gherkin
Scenario: a monorepo names its projects by answering
  Given a repository opened in the extension
  When the developer answers Configure's monorepo question with two projects and their paths
  Then the manifest lists both projects with their paths

Scenario: a project path outside the repository is refused
  Given a repository opened in the extension
  When the developer declares a project whose path is outside the repository
  Then Configure refuses it naming the path
  And the manifest is not changed

Scenario: a repository that is not a monorepo is not changed
  Given a repository whose manifest declares no projects
  When Configure runs
  Then no project's documents are laid out
```

## Story 2: each declared project gets its own chain of documents

What it adds:
- For each declared project, Configure lays out `<path>/docs/` from the image's templates, in the
  documentation's language: `CHARTER.md`, `SRS/`, `CONVENTIONS.md` and `PLANNING/`.
- A document that already exists is never overwritten; Configure says which it left alone.
- The root keeps its own charter, for the whole, and its conventions, shared by every project.

Threat model: unchanged.

```gherkin
Scenario: a declared project receives its documents
  Given a monorepo whose manifest declares a project at apps/web
  When Configure lays out its documents
  Then apps/web/docs holds a charter, an SRS, conventions and a planning folder from the templates

Scenario: a project's existing charter is kept
  Given a declared project whose charter was already written
  When Configure lays out its documents
  Then the charter is unchanged
  And Configure names it as left alone
```

## Story 3: the rules say where each document of a monorepo lives

What it adds:
- `RULES.md` and `WORKFLOW.md`, in both languages, say that in a monorepo each declared project
  carries its own chain under its path, that the root keeps the whole's charter and the shared
  conventions, and that an epic carries its project's label.
- They say what this epic leaves out: the ceremonies still read the root's documents.

Threat model: unchanged.

```gherkin
Scenario: the rules name where a project's documents live
  Given the rules in either language
  When a reader looks up where a monorepo project's charter goes
  Then the rules name the project's own docs folder
  And they name the root's charter as the one for the whole
```
