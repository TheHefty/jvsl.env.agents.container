# Architecture

## GitHub App credentials

The host extension reads the project's manifest during configuration generation.
It binds the App key read-only at `/etc/jvsl/github-app/key.pem` and puts the App
and installation IDs in the container's environment. Changing the workspace
manifest inside a running container cannot change those IDs. The private key
lives behind a directory accessible only to root.

The root s6 service `svc-github-app` signs a short-lived JWT and uses it to
request an installation token from GitHub. It publishes the token, expiry, and
GitHub CLI configuration under `/run/jvsl/github-app`. Stable file paths follow
a relative symlink that the service switches by rename after preparing all
three files. The runtime directory is owned by root and readable by the `abc`
group. It contains no copy of the key.

When the container has App IDs, its jail wrappers map that runtime directory
read-only and set `GH_CONFIG_DIR` to it. Git's existing credential helper
continues to call `gh`, so it reads the same current token. The developer's
GitHub CLI configuration is only mapped in containers without an App.

The service renews ten minutes before expiry. If a request fails, it keeps the
previous token until its expiry and retries after a minute. The service logs
the key path and both IDs, with the HTTP status and a redacted API message
when GitHub answers. It writes that diagnosis to the decisions log and the
read-only runtime's `error` file. The `gh` wrapper displays it when App mode is
configured and no credential is available. A successful issuance clears the
error. Without configured IDs, the service parks and a boot hook records
that the agent uses the owner's GitHub identity.

See [the GitHub App epic](SRS/epics-and-stories/the-agent-acts-on-github-as-the-app-its-project-names.md)
for the app configuration and jail integration.

## ai-memory authentication

For an opted-in project, the boot hook initializes the store and enables
bearer authentication before the loopback service starts. It parks the service
if setup fails. Existing data stays on the persistent volume, as does the
credential in `/config/ai-memory/auth-tokens/default`.

Claude's MCP bridge and the hooks read credentials from disk. Codex's wrapper
reads the token from the store and passes only the environment variable name
to ai-jail. ai-jail 3.7.1 supplies bwrap options through a file descriptor,
which keeps the token value out of process arguments.
