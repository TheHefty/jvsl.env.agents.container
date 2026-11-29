export declare const REQUEST_FORMAT: 1

export interface ProjectName {
  owner: string
  repo: string
}

export interface RequestItem {
  id: string
  title: string
  kind: 'story' | 'debt'
  /** The item's acceptance criteria, the Gherkin the agent runs as checks. */
  scenarios: string
}

/** The GitHub owner/repo an origin URL names, or undefined for anything that is not one. */
export declare function githubName(url: string | undefined): ProjectName | undefined
/** What is wrong with `release` as a release name, or undefined when it is a version. */
export declare function releaseProblem(release: string): string | undefined
/** Where a project's request for a release is, relative to the requests folder. Throws on a release that is not a version. */
export declare function requestPath(name: ProjectName, release: string): string
/** The request's text, as written to the file. Throws on a release that is not a version. */
export declare function requestText(request: {
  project: ProjectName
  release: string
  requestedAt: string
  items: readonly RequestItem[]
}): string
