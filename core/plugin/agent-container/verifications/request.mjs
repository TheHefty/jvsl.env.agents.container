// A verification request's contract (epic what-a-release-changed-is-verified-
// in-each-project-by-the-agent-there; task fo3.1.2).
//
// The extension, on the host, writes one request per project the developer
// names, under ~/.claude/agent-container/verifications/requests/, which every
// container binds read-only. The verify skill (fo3.2) reads it in that
// project's container. One file, read by both sides, the way IDEA.md's
// contract is, so the two cannot disagree about where a project's requests
// are or what is in them.
//
// **A project is named by its GitHub owner/repo, read from its origin.** The
// container sees its workspace as /config/workspace, whatever the folder on
// the host is called, so the folder's name is nothing it can read. The origin
// is: the workspace is the host folder bound in, so the extension and the
// agent read the same .git/config (agreed with the developer on 2026-11-28).
//
//   requests/<owner>/<repo>/<release>.json
//
//   { "format": 1, "project": "<owner>/<repo>", "release": "2.4.0",
//     "requested_at": "<ISO time>",
//     "items": [{ "id", "title", "kind": "story" | "debt", "scenarios" }] }
//
// `scenarios` is the item's acceptance criteria as the tracker holds them, the
// Gherkin the agent runs as checks. One request per release: asking again at
// the same release replaces it, another release's is left alone.
//
// Nothing here touches the filesystem: the extension writes a WSL project's
// queue through the distro, and brings the text.

export const REQUEST_FORMAT = 1

// GitHub's own alphabet for owners and repositories. `.` and `..` are in it
// and would climb out of the queue, so they are refused by name below.
const SEGMENT = '[A-Za-z0-9_.-]+'
const GITHUB = new RegExp(
  `^(?:https://github\\.com/|git@github\\.com:|ssh://git@github\\.com/)(${SEGMENT})/(${SEGMENT}?)(?:\\.git)?/?$`,
)

/** The GitHub owner/repo an origin URL names, or undefined for anything that is not one. */
export function githubName(url) {
  const m = GITHUB.exec(url ?? '')
  if (m === null) return undefined
  const [, owner, repo] = m
  if (!owner || !repo || /^\.+$/.test(owner) || /^\.+$/.test(repo)) return undefined
  return { owner, repo }
}

const VERSION = /^v?(\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?)$/

/** What is wrong with `release` as a release name, or undefined when it is a version. */
export function releaseProblem(release) {
  return VERSION.test(release) && !release.includes('..')
    ? undefined
    : `"${release}" is not a release: a version such as 2.4.0 is expected`
}

const plain = (release) => {
  const m = VERSION.exec(release)
  if (m === null || release.includes('..')) throw new Error(releaseProblem(release))
  return m[1]
}

/** Where a project's request for a release is, relative to the requests folder, with `/` between parts. */
export function requestPath(name, release) {
  return `${name.owner}/${name.repo}/${plain(release)}.json`
}

/** The request's text, as written to the file. */
export function requestText({ project, release, requestedAt, items }) {
  return `${JSON.stringify({
    format: REQUEST_FORMAT,
    project: `${project.owner}/${project.repo}`,
    release: plain(release),
    requested_at: requestedAt,
    items: items.map(({ id, title, kind, scenarios }) => ({ id, title, kind, scenarios })),
  }, null, 2)}\n`
}
