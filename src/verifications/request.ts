/**
 * A verification request's contract, as the extension writes it (task
 * fo3.1.2).
 *
 * **Not a copy: the same file the verify skill reads in the container.**
 * esbuild bundles `request.mjs` from `core/plugin/agent-container/verifications/`,
 * so the command that writes a request and the skill that reads it cannot
 * disagree about where a project's requests are or what is in them.
 */
export { githubName, releaseProblem, requestPath, requestText, REQUEST_FORMAT } from '../../core/plugin/agent-container/verifications/request.mjs'
export type { ProjectName, RequestItem } from '../../core/plugin/agent-container/verifications/request.mjs'
