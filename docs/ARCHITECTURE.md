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

The service renews ten minutes before expiry. If a request fails, it keeps the
previous token until its expiry and retries after a minute. The service logs
local diagnostics and HTTP status codes. It omits credentials and response
bodies from its logs. Without configured IDs, it reports that fact and parks.

See [the GitHub App epic](SRS/epics-and-stories/the-agent-acts-on-github-as-the-app-its-project-names.md)
for the app configuration and jail integration.
