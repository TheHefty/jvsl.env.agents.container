# The base carries the conventions this template depends on and no editor.
#
# **It used to be the code-server image**, and five things arrived with it that
# are installed nowhere in the template: s6-overlay, the `abc` user, PUID/PGID,
# `/config` as that user's home, and the `cont-init` mechanism. They did not
# come from code-server — the code-server image is itself built on this family,
# `ghcr.io/linuxserver/baseimage-ubuntu:noble`. So removing the editor is a
# changed FROM rather than a reimplementation of five mechanisms, which is a
# correction to what the charter first estimated.
#
# **The digest is the pin and the tag is a label.** `trixie` moves; the digest
# does not. The cost, accepted deliberately: on a bump the diff shows a digest
# changing and the tag standing still, so the commit message has to say what
# moved because the diff cannot.
#
# core/image.test.sh asserts each of the five, because a base swap is exactly
# when one of them disappears quietly — and each would be diagnosed somewhere
# else. PUID/PGID unapplied reads as a host permissions problem.
FROM ghcr.io/linuxserver/baseimage-debian:trixie@sha256:277fe892c46a57688442df06a49ce662e0ddafde16802aaff695cc341d082412

# Avoids interactive prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive

USER root

RUN install -d -o root -g root -m 0700 /etc/jvsl/github-app

# 1. System dependencies, Bubblewrap, Socat and Docker tools.
#
# **`libssl-dev` is the one of the launcher's five libraries that stayed.** The
# other four — `libwebkit2gtk-4.1-dev`, `libxdo-dev`,
# `libayatana-appindicator3-dev`, `librsvg2-dev` — existed only so the bundled
# launcher's crate could be `cargo check`ed from inside the container, and went
# with it. `libssl-dev` is in Tauri's prerequisite list too, but it is also what
# any Rust crate linking OpenSSL needs, and the `rust` stack is selectable: the
# cost of being wrong about it is `cannot find -lssl` forty seconds into
# somebody's build, which is the failure mode this image is not supposed to
# ship. `build-essential` stays for the same reason, and `file` because it is a
# tool rather than a development library.
#
# `uidmap`/`rootlesskit`/`slirp4netns`/`fuse-overlayfs` are what make the
# nested *rootless* Docker daemon possible (see section 4 below and
# docs/OVERVIEW.md's "Why the container is this permissive"): this image
# deliberately no longer mounts the host's Docker socket, so `docker` inside
# talks to a daemon running unprivileged as `abc` instead of to the host's.
# All four come from Ubuntu's own repos — Docker's `docker-ce-rootless-extras`
# package (the usual source, which also ships `dockerd-rootless.sh`) is only
# in Docker's own apt repo, which this template doesn't add, so the launcher
# is written out by hand in core/services/ instead.
#
# `docker-buildx` is not optional decoration: current `docker compose build`
# defaults to Bake, which needs buildx, and warns "Docker Compose is configured
# to build using Bake, but buildx isn't installed" without it. Its predecessor
# path is already deprecated ("support for internal compose builder will be
# removed in next release"), so compose builds would simply stop working here.
# It ships as a CLI plugin at /usr/libexec/docker/cli-plugins/, the same place
# `docker-compose` lands, so `docker` finds it with no extra wiring.
#
# Installing it exposed a second, separate defect, fixed in
# core/services/svc-dockerd-rootless/run rather than here — noted because the
# first diagnosis of it, recorded in this comment, was wrong. buildx wants a
# state directory at $DOCKER_CONFIG/buildx, which defaults to
# /config/.docker/buildx, and that mkdir failed with "permission denied" for the
# ai-jail'd agent. This comment concluded the agent should point DOCKER_CONFIG
# somewhere writable, treating it as the sandbox's problem. Measuring instead of
# reasoning showed otherwise: ai-jail binds /config/.docker **rw** and grants it
# (the socket inside needs write access to connect at all), but the directory
# itself was owned by root, the only child of /config that was — the daemon
# service's `mkdir -p .../run` created the parent on its way to the socket dir
# and the following `chown -R` only reached the leaf. So it was this image's
# problem after all, and a directory nobody but root could write was going to
# surface again in some other tool sooner or later.
# 0.1 Puts back the manual-page directory the base image deletes.
#
# `baseimage-debian` ends with `rm -rf … /usr/share/man`. `baseimage-ubuntu`,
# which this image was built on until the editor was removed, does not — and
# that single difference is what broke `stack-build (java)` on the first run
# after the base swap:
#
#   update-alternatives: error: error creating symbolic link
#     '/usr/share/man/man1/java.1.gz.dpkg-tmp': No such file or directory
#   dpkg: error processing package openjdk-21-jre-headless (--configure)
#
# A package that registers a manual page as an alternative fails its
# post-installation script when the directory is absent, and `dpkg` then fails
# the whole transaction. It is not specific to the JDK, which is why this is
# here rather than in the java fragment: any stack installing anything with a
# man alternative would meet it.
#
# Only `man1` is created. The rest of the hierarchy is not needed and putting
# the manual pages themselves back would undo a deliberate slimming of the base
# for the sake of documentation nobody reads inside a container.
RUN mkdir -p /usr/share/man/man1

# python3-minimal is here for check-gherkin-steps (task tqt.1.1), a python3
# script on PATH: the base image carries no python3, and nothing else in core
# brings one (measured on 2026-12-04 by simulating this list on the pinned
# base). The python stack still owns `python3`: its update-alternatives
# replaces the /usr/bin/python3 symlink this installs, which was measured too,
# and the script runs on either interpreter.
#
# procps is here because Codex needs `ps` to start its background server, and
# the base image does not ship it: Codex stopped at start without it on
# 2026-10-07 (the debt the-image-has-no-ps in the tracker). core/image.test.sh
# asserts that ps runs.
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    curl \
    git \
    git-lfs \
    gnupg \
    htop \
    jq \
    less \
    nano \
    sudo \
    unzip \
    vim \
    wget \
    zip \
    bubblewrap \
    socat \
    libcap2-bin \
    docker.io \
    docker-cli \
    docker-compose \
    docker-buildx \
    bind9-dnsutils \
    uidmap \
    rootlesskit \
    slirp4netns \
    fuse-overlayfs \
    iproute2 \
    iptables \
    nftables \
    file \
    libssl-dev \
    procps \
    python3-minimal \
    xz-utils \
    && rm -rf /var/lib/apt/lists/*

# 1.0.2 shellcheck, the shell half of the lint this repository and its projects
# run before a commit (story lint-and-hooks-guard-every-change). The hook
# refuses rather than skipping when it is absent, and this repository is
# developed inside this image.
#
# **Pinned by version and digest, not taken from Debian's archive.** CI's
# runner had 0.9.0 and trixie packages another, and two versions disagree about
# what is a finding, so a hook would pass what CI refuses. core/shellcheck.pin
# is the one place the version and its sha256 are written; CI reads the same
# file, and scripts/lint-shell.sh refuses any other version. xz-utils, above,
# is what unpacks the release.
COPY core/shellcheck.pin /tmp/shellcheck.pin
RUN read -r version sha < /tmp/shellcheck.pin \
    && curl -fL --no-progress-meter --proto '=https' --tlsv1.2 \
         --retry 5 --retry-all-errors --retry-delay 5 --connect-timeout 15 \
         "https://github.com/koalaman/shellcheck/releases/download/v${version}/shellcheck-v${version}.linux.x86_64.tar.xz" -o /tmp/shellcheck.tar.xz \
    && echo "${sha}  /tmp/shellcheck.tar.xz" | sha256sum -c - \
    && tar -xJf /tmp/shellcheck.tar.xz -C /tmp \
    && install -m 0755 "/tmp/shellcheck-v${version}/shellcheck" /usr/local/bin/shellcheck \
    && rm -rf /tmp/shellcheck.tar.xz "/tmp/shellcheck-v${version}" /tmp/shellcheck.pin

# docker-cli, above, is named because in trixie docker.io only *recommends* it,
# and every install here is --no-install-recommends: from the switch to this base
# (ad2e9ee) until issue #169 the nested daemon answered on DOCKER_HOST while no
# `docker` existed, and every tool that asked for it concluded there was no
# Docker. docker-compose and docker-buildx install their plugins under
# /usr/libexec/docker/cli-plugins, which the client finds once it is there.
# bind9-dnsutils is `dig` and `nslookup` (trixie no longer has dnsutils).

# 1.0.1 The libraries a browser a project downloads loads (issue #154).
#
# **In every image, not in a stack, and that was the operator's decision on
# 2026-10-08.** A browser suite that cannot load its browser fails on every spec
# before a step runs, which reads as a broken change rather than a missing
# library: kotodori's WebdriverIO suite did, after moving to this image. A stack
# would carry the same silent failure for every project that forgot to select
# it; the cost of this way is roughly 100 MB of X11, audio and printing in
# images that never start a browser.
#
# **They used to arrive by accident**, with the code-server base that ad2e9ee
# replaced, the way libx11-xcb1 once did for the android stack. The list is what
# `ldd` reported missing for Chrome for Testing 155.0.8059.39 and its
# chromedriver in this image on 2026-10-08; core/image.test.sh asks the loader
# for each of their sonames. The t64 names are trixie's, after the 64-bit
# time_t transition.
RUN apt-get update && apt-get install -y --no-install-recommends \
    libasound2t64 \
    libatk-bridge2.0-0t64 \
    libatk1.0-0t64 \
    libatspi2.0-0t64 \
    libcairo2 \
    libcups2t64 \
    libgbm1 \
    libnspr4 \
    libnss3 \
    libpango-1.0-0 \
    libx11-6 \
    libxcb1 \
    libxcomposite1 \
    libxdamage1 \
    libxext6 \
    libxfixes3 \
    libxkbcommon0 \
    libxrandr2 \
    && rm -rf /var/lib/apt/lists/*

# 1.0.1 The font a browser a project downloads needs for CJK text (#219).
#
# With only DejaVu here, headless Chromium — what Playwright screenshots with —
# drew every Chinese, Japanese and Korean character as an empty box. WenQuanYi
# Micro Hei covers all four languages in 1.5 MB, and Chromium finds it per
# character by coverage, so it needs none of the preferences its package ships.
# **Those are excluded, before the install, so an upgrade cannot bring them
# back**: besides rules for lang=zh they prefer it for sans-serif and monospace
# unconditionally, which could put it ahead of DejaVu for Latin text and move
# every visual baseline a project has. The file stays in conf.avail for a
# project that wants it.
#
# **What it does not buy:** Japanese is drawn in a Chinese design and widths only
# approximate a device's. A project that needs exact rendering adds
# fonts-noto-cjk to its manifest's packages. core/image.test.sh asserts both the
# coverage and that sans-serif, serif and monospace are still DejaVu.
RUN printf 'path-exclude=/etc/fonts/conf.d/65-wqy-microhei.conf\n' > /etc/dpkg/dpkg.cfg.d/no-wqy-preferences
RUN apt-get update && apt-get install -y --no-install-recommends \
    fontconfig \
    fonts-wqy-microhei \
    && fc-cache -f \
    && rm -rf /var/lib/apt/lists/*

# 1.1 Installs Rust (stable, via rustup) system-wide, so the CLI/agent and
# user 'abc' both have `cargo`.
#
# **This is not the launcher's, and it is the thing most likely to be deleted
# by mistake** — it sits in the same section as the launcher's libraries and
# used to be justified by it. Two things depend on it now: the `rust` stack,
# which selects a toolchain rather than installing rustup itself, and the
# agent's sandbox, which is handed `RUSTUP_HOME` because a `cargo` on PATH
# without it is a shim that cannot find the toolchain it shims.
ENV RUSTUP_HOME=/usr/local/rustup \
    CARGO_HOME=/usr/local/cargo \
    PATH=/usr/local/cargo/bin:$PATH
# **rustup-init itself, pinned and checked, instead of sh.rustup.rs piped into
# sh.** The installer script fetched and ran whatever was published that day,
# as root. The binary below is the release's own, checked against the sha256
# static.rust-lang.org publishes beside it (measured on 2026-10-07). The
# `stable` toolchain it installs still moves on a rebuild: rustup checks every
# component against the channel manifest's hashes, so the bytes are verified,
# but the version is not pinned, and that is a separate decision.
ARG RUSTUP_VERSION=1.29.1
ARG RUSTUP_INIT_SHA256=dda7234360b7f578ca8b0ddcb80145646fa61a67c1720a5abc7051b35c9fcb71
RUN curl -fL --no-progress-meter --proto '=https' --tlsv1.2 --retry 5 --retry-all-errors \
         -o /tmp/rustup-init \
         "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/x86_64-unknown-linux-gnu/rustup-init" \
    && echo "${RUSTUP_INIT_SHA256}  /tmp/rustup-init" | sha256sum -c - \
    && chmod +x /tmp/rustup-init \
    && /tmp/rustup-init -y --profile minimal --default-toolchain stable \
    && rm -f /tmp/rustup-init \
    && chmod -R a+w $RUSTUP_HOME $CARGO_HOME

# 1.1.1 The mount points ai-jail's toolchain caches bind onto, which cargo only
# creates on its first download.
#
# **Without them the agent's sandbox does not open at all.** ai-jail v2.5.0
# turned on dev-toolchain cache persistence by default: it reads CARGO_HOME and
# binds $CARGO_HOME/registry and $CARGO_HOME/git read-write to a jail-owned store
# under ~/.local/share/ai-jail/cache/ — on the /config volume, so the cache
# survives rebuilds. /usr is read-only inside the jail, so bwrap cannot create
# a missing mount point there, and the jail died before `claude` opened. Found
# by the operator on 2026-10-06, after the old pin changed, after every
# flag the wrappers pass had been checked and nothing had been run.
#
# **A widening, decided rather than inherited.** The operator chose to use the
# feature rather than pass --no-toolchains: the agent gets a writable cache store
# of its own, never the host's real caches, which ai-jail does not bind. Only
# cargo needs this — it is the one toolchain home this image sets outside $HOME;
# go, npm, gradle and the rest default under $HOME, where bwrap can create the
# mount point itself.
RUN mkdir -p $CARGO_HOME/registry $CARGO_HOME/git \
    && chmod a+w $CARGO_HOME/registry $CARGO_HOME/git

# 1.2 Registers Git LFS's filters system-wide rather than per-repo. The
# `git-lfs` package above only provides the binary; without this the filters
# live in a repo's own .git/config, which for a bind-mounted workspace was
# written on the host, before this image existed. A repo that already tracks
# LFS files then checks out as bare pointer stubs and `git worktree add` fails
# in post-checkout — both silently, since git treats a missing filter as a
# no-op rather than an error. `--system` writes to /etc/gitconfig, so every
# repo mounted in gets working smudge/clean/pre-push/post-checkout filters
# with no per-project step.
RUN git lfs install --system

# 2. Installs Node.js 22 (LTS) — required by the Claude Code CLI
#
# **What nodesource's setup_22.x did, done by hand**, instead of piping it into
# bash as root (measured on 2026-10-07): a signing key, one deb822 source and an
# apt pin. The key is vendored, as the php stack does with sury's; its
# fingerprint is 6F71 F525 2828 41EE DAF8 51B4 2F59 B5F9 9B1B E0B4
# (NSolid <nsolid-gpg@nodesource.com>). stacks/node writes its own version over
# the same source.
COPY core/nodesource.asc /usr/share/keyrings/nodesource.asc
RUN printf 'Types: deb\nURIs: https://deb.nodesource.com/node_22.x\nSuites: nodistro\nComponents: main\nArchitectures: %s\nSigned-By: /usr/share/keyrings/nodesource.asc\n' \
        "$(dpkg --print-architecture)" > /etc/apt/sources.list.d/nodesource.sources \
    && printf 'Package: nodejs\nPin: origin deb.nodesource.com\nPin-Priority: 600\n' > /etc/apt/preferences.d/nodejs \
    && apt-get update \
    && apt-get install -y nodejs \
    && rm -rf /var/lib/apt/lists/*

# 3. Installs the GitHub CLI (gh)
#
# **The key is carried, not fetched** (gh-331, debt
# the-github-cli-keyring-is-fetched-unverified). A key in /etc/apt/keyrings
# decides what apt installs as root, so a curl of it with nothing checked was
# the one unverified download that verifies everything after it. Like
# core/nodesource.asc, it is the keyring cli.github.com publishes, exported
# armored on 2026-11-04 — its sha256 that day was 6084d5d7bd8e2884… — holding
# the two keys cli/cli's docs/install_linux.md lists, fingerprints checked
# against it:
#   2C6106201985B60E6C7AC87323F3D4EA75716059  2022-09-06, expired 2026-09-05
#   7F38BBB59D064DBCB3D84D725612B36462313325  2026-04-07, no expiry
# **When GitHub rotates again** the build fails at apt-get update naming the
# key, which is the point. Refresh it deliberately: download the keyring,
# check its fingerprints against that document, `gpg --armor --export` it over
# this file, and update the list above.
COPY core/githubcli-archive-keyring.asc /etc/apt/keyrings/githubcli-archive-keyring.asc
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && chmod 644 /etc/apt/keyrings/githubcli-archive-keyring.asc \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.asc] https://cli.github.com/packages stable main" | tee /etc/apt/sources.list.d/github-cli.list > /dev/null \
    && apt-get update \
    && apt-get install -y --no-install-recommends gh \
    && rm -rf /var/lib/apt/lists/*

# 4. Nested *rootless* Docker daemon, replacing the host-socket DooD this
# image used to do — see core/services/svc-dockerd-rootless/run for the full
# reasoning, and docs/OVERVIEW.md for what it fixes. `abc` is deliberately NOT
# in the 'docker' group any more: there is no host socket to be granted access
# to, and the nested daemon's socket is owned by `abc` directly. No
# passwordless sudo either: removed after confirming ai-jail's own sandboxing
# doesn't require root, and no SUDO_PASSWORD is configured for a real one.
#
# The subuid/subgid ranges are what newuidmap/newgidmap (from `uidmap`) hand to
# rootlesskit for the daemon's user namespace. They're keyed by *name*, not by
# uid, which matters here: LinuxServer's init rewrites abc's numeric uid to
# whatever PUID says at container start, so a name-keyed entry keeps working
# where a numeric one would silently stop matching.
RUN echo "abc:100000:65536" > /etc/subuid \
    && echo "abc:100000:65536" > /etc/subgid

# `docker`/`docker compose` inside the container talk to the nested daemon.
# Fixed path (not $XDG_RUNTIME_DIR/docker.sock) so this doesn't embed a
# PUID-dependent uid — see the service's own comments.
ENV DOCKER_HOST=unix:///config/.docker/run/docker.sock

COPY core/services/svc-dockerd-rootless /etc/s6-overlay/s6-rc.d/svc-dockerd-rootless
RUN chmod +x /etc/s6-overlay/s6-rc.d/svc-dockerd-rootless/run \
    && touch /etc/s6-overlay/s6-rc.d/user/contents.d/svc-dockerd-rootless

# 5. Ensures each agent's state directory exists and belongs to user 'abc'.
# ai-jail maps into the sandbox only the paths that already exist, so a
# directory missing here is not created inside the jail — it is simply absent,
# and the agent starts at onboarding on every single run with nothing saying
# why. That is exactly what ~/.claude.json did before section 6.1.
RUN mkdir -p /config/.claude /config/.codex \
    && chown -R abc:abc /config/.claude /config/.codex

# **And the same thing again at boot, because the line above is not enough.**
# It writes under /config, which is exactly the case section 5.0 below describes
# and excludes itself from: a named volume is seeded from the image only on its
# *first* mount, and a tmpfs is never seeded at all. So a project whose volume
# predates this line never sees these directories, and the symptom is the one
# this section's own comment warns about — the agent starting at onboarding on
# every run with nothing saying why.
#
# The build-time mkdir is kept rather than replaced: it is correct for a volume
# created empty, costs nothing otherwise, and leaves the image honest when read
# on its own. See docs/DEBTS/agent-state-directory-is-lost-under-the-mount/.
COPY core/cont-init/45-agent-state-dirs.sh /custom-cont-init.d/45-agent-state-dirs.sh
COPY core/cont-init/46-agent-skills.sh /custom-cont-init.d/46-agent-skills.sh
# Points the project's git at its .githooks, whose pre-commit holds Markdown
# under the size limit, when nothing else was chosen (story
# the-markdown-size-check-runs-on-every-commit-in-a-project).
COPY core/cont-init/48-github-app.sh /custom-cont-init.d/48-github-app.sh
COPY core/bin/github-app-gh.sh /usr/local/bin/gh
RUN chmod +x /custom-cont-init.d/48-github-app.sh /usr/local/bin/gh

COPY core/cont-init/47-git-hooks-path.sh /custom-cont-init.d/47-git-hooks-path.sh
RUN chmod +x /custom-cont-init.d/45-agent-state-dirs.sh /custom-cont-init.d/46-agent-skills.sh /custom-cont-init.d/47-git-hooks-path.sh

# 5.0 A login shell for 'abc'. The base image gives it /bin/false, which was
# sound while the only way in was an editor running inside the container as
# 'abc' already, never logging in. It stopped being sound the moment something
# *connects* as that user: a host editor attaching over the dev container
# protocol opens a shell, gets /bin/false, and presents a session that looks
# broken rather than one that was refused.
#
# In the Dockerfile and not in a cont-init hook, deliberately. /etc/passwd is
# not under /config, so the problem a boot hook would exist to work around — a
# named volume is seeded from the image only on its first mount, so anything
# written into /config at build time never reaches an environment that already
# exists — does not apply: a rebuild is both necessary and sufficient. A hook
# would run on every boot to change nothing.
#
# What this gives up, recorded because it is a loosening and not housekeeping:
# `su abc` from root now yields a shell. The container runs no sshd and already
# hands out interactive shells through the editor, so it widens little — but it
# widens something.
RUN usermod -s /bin/bash abc

# 5.0.1 LinuxServer custom-cont-init.d hook, giving the editor's and gpg's
# state directories back to 'abc' when an earlier connection left them owned by
# somebody else. Numbered below the others because nothing depends on it and it
# depends on nothing — it repairs state, it does not create any.
#
# It exists because the fix above only *prevents*: /config is a named volume,
# seeded from the image on its first mount alone, so a directory a root session
# created there outlives every rebuild. The reasoning is at the top of the
# script, with what it deliberately does not do.
COPY core/cont-init/10-state-ownership.sh /custom-cont-init.d/10-state-ownership.sh
RUN chmod +x /custom-cont-init.d/10-state-ownership.sh

# 5.0.2 Git asks **this container's** GitHub CLI for credentials, and nothing
# belonging to the person at the keyboard. A helper inherited from the host does
# not fail: it makes a `push` authenticate as somebody else.
#
# Two halves, because a fix only sticks in one place for each file. This one is
# the system-wide configuration, which belongs to the image: removing it here is
# true before any boot, and a rebuild is both necessary and sufficient. The
# user's own /config/.gitconfig lives on the named volume — Docker seeds that
# from the image only on its first mount — so it is asserted at boot by the hook
# below instead.
#
# Removed rather than emptied: git simply reads no system configuration, which
# is the state wanted, and an empty file invites something to append to it. What
# this does not cover is something writing /etc/gitconfig at *runtime*; the
# container tooling can be told to put its helper there by a setting this image
# does not control. That is named as a known gap in the task rather than guarded
# against here.
RUN rm -f /etc/gitconfig

COPY core/cont-init/15-git-credential-helper.sh /custom-cont-init.d/15-git-credential-helper.sh
RUN chmod +x /custom-cont-init.d/15-git-credential-helper.sh

# 5.0.3 LinuxServer custom-cont-init.d hook, removing the previous editor's own
# state from a volume that still carries it: `/config/extensions` and the
# `User`/`Machine`/`logs` trees under `/config/data`.
#
# **The only script here that deletes data a person did not ask to have
# deleted**, on the one volume that survives every rebuild — so it removes a
# directory only when it can recognise it as that editor's, refuses to follow a
# symlink, reports what it removed with a size, and is silent on a volume that
# never had any of it. Its own file says why each of those is a decision.
#
# A hook and not a RUN because the state is on the volume: Docker seeds a named
# volume from the image once, on first mount, so nothing the build writes
# reaches an environment that already exists.
COPY core/cont-init/30-editor-leftovers.sh /custom-cont-init.d/30-editor-leftovers.sh
RUN chmod +x /custom-cont-init.d/30-editor-leftovers.sh

# A stack added after a project's first container brings its extension: the
# editor installs the image's extensions once and marks it on the persistent
# volume, and this removes that mark when the image's list changes. It reads
# /opt/jvsl/devcontainer-metadata.json, which the composer writes beside the
# label. Debt a-stack-added-later-never-brings-its-extension.
# The decisions log's helper (task djy.1.1), sourced by 35-editor-extensions,
# 36-editor-settings and the reaper, so what each decided is one line in
# /config/.local/state/jvsl/decisions.log, bounded to it and one .1.
COPY core/decisions/decisions.sh /usr/local/lib/jvsl/decisions.sh
# jvsl-decisions shows that log grouped by boot, the newest first, and inside the
# agent's sandbox, which does not map it, says so (task djy.2.1). Each boot
# begins its group with the line 11-boot-begins writes, with the image's release.
COPY core/decisions/jvsl-decisions.sh /usr/local/bin/jvsl-decisions
COPY core/cont-init/11-boot-begins.sh /custom-cont-init.d/11-boot-begins.sh
RUN chmod +x /usr/local/bin/jvsl-decisions /custom-cont-init.d/11-boot-begins.sh
COPY core/cont-init/35-editor-extensions.sh /custom-cont-init.d/35-editor-extensions.sh
RUN chmod +x /custom-cont-init.d/35-editor-extensions.sh

# The image's editor settings reach an editor that already exists: Dev
# Containers writes Machine settings once, on the persistent volume, and this
# writes the image's settings on every boot, keeping any the developer changed.
# It reads the same /opt/jvsl/devcontainer-metadata.json. Debt rjj.
COPY core/cont-init/36-editor-settings.sh /custom-cont-init.d/36-editor-settings.sh
RUN chmod +x /custom-cont-init.d/36-editor-settings.sh

# 5.1 LinuxServer custom-cont-init.d hook, aligning the in-container 'kvm'
# group's gid with the host device's — only acts when the caller passed
# KVM_GID (i.e. the host exposed /dev/kvm; see stacks/android/Dockerfile.frag,
# and the extension, which passes `--device /dev/kvm` when the host has it). A no-op cont-init step on any host/stack
# that doesn't need it. (There used to be a sibling script doing the same for
# the host Docker socket's gid; it went away with the socket itself — see
# section 4.)
COPY core/cont-init/20-kvm-gid.sh /custom-cont-init.d/20-kvm-gid.sh
RUN chmod +x /custom-cont-init.d/20-kvm-gid.sh

# 6. Installs the agent CLIs, unpinned.
#
# **These were pinned from 2026-08-30 to 2026-10-06, and the pin was removed
# deliberately rather than forgotten.** What it bought was the property the
# inherited rules ask for — the image not changing under a project on a rebuild
# that changed nothing in it. What it cost was an agent CLI frozen at whatever
# number somebody last typed, missing fixes, for as long as nobody remembered to
# bump it.
#
# **The two kinds of dependency are not the same risk, and only the agent CLIs
# are unpinned** — this one, Codex's and OpenCode's below. `ai-jail` and `ai-memory` keep their tag *and* their digest in
# section 7, because a regression in the sandbox is silent: the environment lost
# its network once to an ai-jail release that made it opt-in, and presented as a
# host fault that did not exist. A regression in an agent CLI is in front of
# somebody immediately.
#
# **The cost is accepted and real:** two rebuilds of the same commit can now
# install different agent versions, and a failure that appears after a rebuild
# has one more candidate cause. `npm list -g` names what is actually installed,
# which is where to look first.
#
# Recorded in docs/RULES.md ("The agent CLIs are installed unpinned, as an
# exception") as this repository's exception to the inherited "pin a version"
# rule, rather than left as a Dockerfile that quietly disagrees with the rules
# it ships. Until 2026-11-04 this line said so and the record did not exist
# (debt the-unpinned-agent-clis-cite-a-rules-exception-that-was-never-written).
RUN npm install -g @anthropic-ai/claude-code

# 6.0 The OpenAI Codex CLI, sandboxed the same way and by the same wrapper
# machinery — see section 7.1. ai-jail has known it as a preset since before
# this image shipped it, and --agent-state already maps ~/.codex beside
# ~/.claude, so nothing about the sandbox had to be widened to add it.
#
# It needs no equivalent of CLAUDE_CONFIG_DIR below: everything Codex keeps —
# config.toml, auth.json, history, sessions — lives under ~/.codex, which is
# /config/.codex here and is on the persistent volume. The problem 6.1 exists to
# solve was a *second* file one level up, and Codex does not have one.
RUN npm install -g @openai/codex

# 6.0.1 The OpenCode CLI, the third agent, sandboxed by the same wrapper
# machinery (story opencode-is-installed-and-runs-sandboxed-keeping-its-login).
# Unpinned for the same reason as the two above, decided by the operator on
# 2026-10-30. ai-jail carries an `opencode` preset, and --agent-state maps
# ~/.config/opencode and ~/.local/share/opencode, so nothing about the sandbox
# was widened. Its login and sessions live under ~/.local/share/opencode, on
# the persistent volume; core/cont-init/45-agent-state-dirs.sh creates both
# directories at boot, since ai-jail maps only what already exists.
RUN npm install -g opencode-ai

# 6.0.2 The Antigravity CLI, `agy` (story agy-is-installed-from-google-s-
# manifest-and-runs-sandboxed-keeping-its-login, task 6ol.1.2), from Google's
# manifest for the image's architecture: the archive it names, checked against
# the sha512 it gives, installed at /usr/bin/agy. No remote script runs, and
# `agy install`, which edits shell profiles, is not run. Unpinned like the three
# above; the hash is what fails the build on a replaced asset. The script is
# copied in, run and removed in one step, so neither it nor the 300 MB archive
# stays in a layer. Section 7 installs the sandbox wrapper ahead of it on PATH.
COPY core/build/fetch-agy.sh /tmp/fetch-agy.sh
RUN bash /tmp/fetch-agy.sh "$(dpkg --print-architecture)" /usr/bin/agy \
    && rm /tmp/fetch-agy.sh

# 6.1 Keeps the CLI's whole state inside /config/.claude — the directory
# `start` bind-mounts from the host — instead of only its credentials. By
# default the credentials land in ~/.claude (mounted, so they survive) but
# ~/.claude.json (onboarding state, preferences, OAuth account) sits one
# level up in a path nothing mounts, so it never persisted. Worse in
# combination with ai-jail: it maps into the sandbox only the paths that
# already exist, so the missing ~/.claude.json was never mapped, every
# `ai-jail claude` wrote a fresh one inside the sandbox's ephemeral home,
# and the full onboarding came back on every single run. Pointing
# CLAUDE_CONFIG_DIR at the mounted directory puts both files in the same
# place and closes that loop.
ENV CLAUDE_CONFIG_DIR=/config/.claude

# The core extensions, which are the ones that are not about a language: file
# icons, Gherkin (feature files are how a project's acceptance criteria are
# written and reviewed, whatever it is written in), and a database client (the
# services a dev environment brings up nearly always include one, and reaching
# it otherwise means a terminal client installed by hand in every project).
#
# **Every id is verified against the registry the editor installs from**, which
# is now the Marketplace rather than Open VSX: the image no longer runs an
# editor, so the only list is the one the label declares and the only registry
# that matters is the host editor's. `scripts/declared-extensions.test.sh`
# queries it, in a job gated on a declaration having changed.
#
# While both lists existed they were allowed to differ where an id resolved on
# only one registry — which is what `.NET` does, and the reason
# `ms-dotnettools.csharp` replaced a fork that existed because the first-party
# extension is licensed for Microsoft's own build of the editor.

# The default editor settings that used to be seeded here are gone with
# code-server. One of them survived, and it is in core/devcontainer.json rather
# than in a file this image copies: `workbench.iconTheme`, because the
# `file-icons` extension the label declares is installed and invisible without
# it. The rule is that a setting reaches the label only if something the label
# installs needs it, which the other six did not satisfy — see the epic
# the-image-stops-being-code-servers in the tracker.

# 7. Installs ai-jail (akitaonrails/ai-jail), which keeps trusted project policy outside the checkout
#
# Pinned to a release, where this step used to fetch `releases/latest`. ai-jail
# ships security-default migrations in ordinary minor releases — v1.18.0
# (2026-08-16) turned network, agent state, GPU, display and the rest into
# explicit opt-ins in one go — so tracking latest means the sandbox the image
# builds can change underneath a project on a rebuild that changed nothing else.
# It already did: the network default flipping is what sent an agent in a freshly
# rebuilt image looking for a WSL networking fault that was never there.
#
# The digest is checked rather than trusted from the release page, because a tag
# is a moving target — assets can be replaced without the URL changing. Bump the
# two together, and read the release notes on the way: this dependency's minor
# versions are where its threat model changes.
#
# v3.7.1 (task mfn.1.1): the asset's .sha256 and the release notes agree on the
# digest. ai-jail 3 opens an access checklist in a project it has not onboarded,
# and the wrappers answer it before launching (jail_onboard, core/bin/jail-common.sh).
RUN curl -fsSL --retry 5 --retry-all-errors --retry-delay 5 --connect-timeout 15 \
    https://github.com/akitaonrails/ai-jail/releases/download/v3.7.1/ai-jail-linux-x86_64.tar.gz -o /tmp/ai-jail.tar.gz \
    && echo "acb38f314bb067d18844ce2d3d2f172e67bfe014b7b8a457e38c9a26e020d0ef  /tmp/ai-jail.tar.gz" | sha256sum -c - \
    && tar -xzf /tmp/ai-jail.tar.gz -C /usr/local/bin \
    && rm /tmp/ai-jail.tar.gz \
    && chmod +x /usr/local/bin/ai-jail

# 7.1 Makes the sandbox the default rather than something to remember: the
# `claude` that PATH resolves is the wrapper, which re-execs the real CLI
# inside ai-jail. It is named claude.sh in the tree so CI's `bash -n` sweep
# (which globs *.sh, plus the three extensionless executables by name) covers
# it, and renamed on the way in because PATH is what has to read `claude`.
# Why it passes the flags it passes is argued in the script itself.
#
# The flags themselves are almost all shared between the agents, so they live
# once in core/bin/jail-common.sh, which both wrappers source. Two copies of a
# flag list is two sandboxes that disagree the first time somebody edits one,
# and they disagree silently — a wrapper with the wrong flags does not error, it
# produces a tool inside the jail that behaves as if it were misconfigured.
# jail-common.sh is not on PATH because it is not a command.
COPY core/bin/jail-common.sh /usr/local/lib/jail-common.sh

# The Markdown size check, on PATH for every project (FR-127). A project moved
# off the code-server template ran it from the submodule in its pre-commit; it
# now calls `check-md-size`, and in a window connected to the container the
# editor's git runs here. core/image.test.sh asserts it runs.
COPY core/bin/check-md-size.sh /usr/local/bin/check-md-size
RUN chmod +x /usr/local/bin/check-md-size

# Finds a Gherkin step text used in more than one role (task tqt.1.1), beside
# it, for a project to wire to its own pre-commit. python3 is declared above.
# core/booted.test.sh runs it.
COPY core/bin/check-gherkin-steps.py /usr/local/bin/check-gherkin-steps
RUN chmod +x /usr/local/bin/check-gherkin-steps

# The conventions guard, beside it (task sap.3.1): runs what each convention in
# a project's docs/CONVENTIONS.md names as holding it, from the repository it
# is run in. The review and a project's pre-commit call it from PATH.
# core/image.test.sh asserts it runs.
COPY core/bin/check-conventions.sh /usr/local/bin/check-conventions
RUN chmod +x /usr/local/bin/check-conventions

COPY core/bin/claude.sh /usr/local/bin/claude
COPY core/bin/codex.sh /usr/local/bin/codex
COPY core/bin/opencode.sh /usr/local/bin/opencode
COPY core/bin/agy.sh /usr/local/bin/agy
RUN chmod +x /usr/local/bin/claude /usr/local/bin/codex /usr/local/bin/opencode /usr/local/bin/agy

# The plugin the claude wrapper loads with --plugin-dir: the ceremonies of a
# working day with the agent, each added by its own story, and needs-tracker,
# the refusal each runs first. Codex and OpenCode discover its skills through
# links into /config/.agents/skills, reconciled at boot. Read-only under
# /opt/jvsl, which the sandbox sees, because ~/.claude in the container is the
# developer's own, bound from the host, and the image writes nothing there. Its
# tests are not shipped.
COPY core/plugin/agent-container /opt/jvsl/plugins/agent-container
RUN rm -f /opt/jvsl/plugins/agent-container/bin/*.test.sh /opt/jvsl/plugins/agent-container/bin/*-fixture.sh /opt/jvsl/plugins/agent-container/bin/*-stubs.sh \
    && chmod 0755 /opt/jvsl/plugins/agent-container/bin/*

# 7.2 Installs ai-memory (akitaonrails/ai-memory), long-term memory shared
# across sessions and across agent CLIs, and wires it up as an s6 service plus
# a boot hook. Pinned and digest-checked for the same reason ai-jail is, above.
#
# The tarball is not a lone binary: it carries the vendored hook sources, docs
# and packaging alongside it, so it is unpacked to a scratch directory and only
# the two things this image needs are installed. /usr/local/share/ai-memory is
# not an arbitrary choice — it is where `install-hooks` looks for those sources
# by default.
#
# v3.7.2 (task j1v.1.1); the tarball's layout is 2.0.1's, so the install lines
# are unchanged. A version may migrate the store on its first start, and an
# older binary then writes into the migrated store without understanding it, so
# the boot hook (core/cont-init/40-ai-memory.sh) archives the store with tar
# before a version it has not stamped serves it. `ai-memory backup` cannot be
# that archive: measured on 2.0.1 and 3.7.2, it asks the running server, and the
# server starting is the migration. Undone by putting the older image back and
# extracting the archive over an emptied store.
RUN curl -fsSL --retry 5 --retry-all-errors --retry-delay 5 --connect-timeout 15 \
    https://github.com/akitaonrails/ai-memory/releases/download/v3.7.2/ai-memory-linux-x86_64.tar.gz -o /tmp/ai-memory.tar.gz \
    && echo "9949a2e5819e43b8adc7a553c9519d43d15319072e6243ad32448ccd904649d8  /tmp/ai-memory.tar.gz" | sha256sum -c - \
    && mkdir -p /tmp/ai-memory-unpack /usr/local/share/ai-memory \
    && tar -xzf /tmp/ai-memory.tar.gz -C /tmp/ai-memory-unpack \
    && install -m 0755 /tmp/ai-memory-unpack/ai-memory /usr/local/bin/ai-memory \
    && cp -r /tmp/ai-memory-unpack/hooks /usr/local/share/ai-memory/hooks \
    && rm -rf /tmp/ai-memory-unpack /tmp/ai-memory.tar.gz

# The store goes on the persistent volume rather than the platform default
# (~/.local/share/ai-memory): it is the memory itself, and it has to outlive the
# image rebuild that follows every stack change. Set as ENV rather than passed
# per command so the server, the boot hook and any manual `ai-memory` call in a
# terminal all agree on one location without repeating the flag.
ENV AI_MEMORY_DATA_DIR=/config/ai-memory

# Where the boot hook's archives go, one full copy of the store per version
# change, each named <from>-to-<to>-<date>.tar.gz (task j1v.1.1). 2.0 also wrote
# its own archive here before migrating the wiki to the Open Knowledge Format,
# gated on writing it and reading it back. Upstream sends that to $HOME unless it detects a container through
# /.dockerenv or /run/.containerenv; this image has neither, so the default
# would be taken by accident. It also must not sit inside $AI_MEMORY_DATA_DIR,
# which upstream rejects — hence a sibling rather than a child.
ENV AI_MEMORY_BACKUP_DIR=/config/ai-memory-backups

COPY core/services/svc-ai-memory /etc/s6-overlay/s6-rc.d/svc-ai-memory
RUN chmod +x /etc/s6-overlay/s6-rc.d/svc-ai-memory/run \
    && touch /etc/s6-overlay/s6-rc.d/user/contents.d/svc-ai-memory

COPY core/cont-init/40-ai-memory.sh /custom-cont-init.d/40-ai-memory.sh
# Turns codex's ai-memory entry into the stdio bridge after install-mcp writes
# it, so no variable carries the token (debt c4s). Not on PATH: not a command.
COPY core/bin/codex-mcp-bridge.sh /usr/local/lib/codex-mcp-bridge.sh
RUN chmod +x /custom-cont-init.d/40-ai-memory.sh /usr/local/lib/codex-mcp-bridge.sh

# The reaper (#186): every five minutes, as abc, it runs each kind in
# /usr/local/lib/jvsl/reapers.d and logs what each reaped, to docker logs and
# to /config/.local/state/jvsl/decisions.log (task djy.1.1). The kinds come with their own
# stories; the directory exists from the start so a kind is one COPY. A project
# switches it off with "reaper": false in its manifest. See its run script.
COPY core/services/svc-reaper /etc/s6-overlay/s6-rc.d/svc-reaper
RUN chmod +x /etc/s6-overlay/s6-rc.d/svc-reaper/run \
    && touch /etc/s6-overlay/s6-rc.d/user/contents.d/svc-reaper \
    && mkdir -p /usr/local/lib/jvsl/reapers.d

# The editor's measures (task 8u9.1.1): every 30 s, as abc, the resident memory
# of the Java language server, the Gradle daemon and the VS Code server and only
# each JVM's -X/-XX arguments; every ten minutes the size of ~/.gradle and
# ~/.vscode-server. Written by rename to /config/.local/state/jvsl/measures/,
# outside the jail, so the agent reads a file instead of the processes. The
# .test.sh beside it is not copied. See its run script.
# The GitHub App signer reads the configured App's private key as root and
# publishes short-lived installation credentials under /run.
COPY core/services/svc-github-app/run core/services/svc-github-app/type /etc/s6-overlay/s6-rc.d/svc-github-app/
COPY core/services/svc-github-app/dependencies.d /etc/s6-overlay/s6-rc.d/svc-github-app/dependencies.d
RUN chmod +x /etc/s6-overlay/s6-rc.d/svc-github-app/run \
    && touch /etc/s6-overlay/s6-rc.d/user/contents.d/svc-github-app

COPY core/services/svc-measures/run core/services/svc-measures/type /etc/s6-overlay/s6-rc.d/svc-measures/
COPY core/services/svc-measures/dependencies.d /etc/s6-overlay/s6-rc.d/svc-measures/dependencies.d
RUN chmod +x /etc/s6-overlay/s6-rc.d/svc-measures/run \
    && touch /etc/s6-overlay/s6-rc.d/user/contents.d/svc-measures

# The reaper's browser-tests kind, in core because browser tests are not one
# stack's: a dead WebdriverIO run's Chrome, chromedriver, runner and Vite server,
# found by their process group, and the Chrome profiles in /tmp nothing holds.
# Beside reapers.d and not in it: it is sourced by the kinds that stop
# processes, so the start-time check before each signal is written once.
COPY core/reapers/reaper-lib.sh /usr/local/lib/jvsl/reaper-lib.sh
COPY core/reapers/browser-tests /usr/local/lib/jvsl/reapers.d/browser-tests
RUN chmod 0755 /usr/local/lib/jvsl/reapers.d/browser-tests

# The reaper's sandbox-tmp kind (#220): each live ai-jail session's /tmp is a
# tmpfs of its own, charged to the container's memory and emptied by nothing
# while the session lives. Reached from here through /proc/<init>/root/tmp;
# entries untouched for a day and held by nothing go. The container's own /tmp
# is not swept: sandboxes are mounted from files in it.
COPY core/reapers/sandbox-tmp /usr/local/lib/jvsl/reapers.d/sandbox-tmp
RUN chmod 0755 /usr/local/lib/jvsl/reapers.d/sandbox-tmp

# 7.3 Installs beads (steveyegge/beads), the work tracker, and the boot hook
# that initialises one for a project that asked. Pinned and digest-checked for
# the same reason ai-jail and ai-memory are, above.
#
# **The largest single thing this image fetches: 50.8 MB compressed.** The
# storage engine is compiled into the binary — `bd init` runs Dolt in-process,
# so there is no service, no port and no resident memory, and the whole cost is
# this download. Recorded as a number so a future bump is read against one.
#
# **And the number CI pays is eleven times that.** Every stack build composes
# core plus one stack, so a full run downloads this file once per stack and once
# for core — about 560 MB from GitHub releases, in parallel. That showed up on
# the first run carrying it: one of the eleven got `curl: (22) … error: 500`
# while the other ten succeeded. It is transient and it is not free, and the
# next person wondering why a build failed on a URL that plainly works should
# find this paragraph before they go looking for a cause in the Dockerfile.
#
# **The project's own install script is not used, and that is the rule rather
# than a preference about this project.** A script fetched and piped to a shell
# verifies nothing about what it fetched; the release publishes checksums.txt
# precisely so it does not have to be trusted blind.
#
# The binary ships whether a project opts in or not: the image is one artefact,
# and only the database is conditional.
# **The retry flags are not decoration, and this line has already proved it.**
# Two runs failed with `curl: (22) The requested URL returned error: 500` from
# GitHub releases while the other ten builds fetching the same file succeeded —
# transient, server-side, and fatal to a build several minutes in.
#
# `--retry-all-errors` is the one that matters here: plain `--retry` does not
# retry an HTTP 500, which is exactly what we are getting. `--connect-timeout`
# is what makes any of it useful, for the reason stacks/android/Dockerfile.frag
# sets out at length — curl's default connect timeout is around two minutes, so
# without it the retries mostly wait. The speed-limit pair catches the other
# half: a connection that opens and then stalls is not a failure curl retries on
# its own.
#
# Copied from the android stack rather than from ai-memory, which is the idiom
# this should have had from the start: ai-memory's tarball is small enough that
# a hiccup is rare, and this one is 50.8 MB fetched eleven times a run.
RUN curl -fL --no-progress-meter --proto '=https' --tlsv1.2 \
         --retry 5 --retry-all-errors --retry-delay 5 \
         --connect-timeout 15 --speed-limit 1024 --speed-time 30 \
         https://github.com/steveyegge/beads/releases/download/v1.3.1/beads_1.3.1_linux_amd64.tar.gz -o /tmp/beads.tar.gz \
    && echo "3219443a9734b89b93fb16ee8d65844759fa1b3cd3cf139c606b7353cfb0715c  /tmp/beads.tar.gz" | sha256sum -c - \
    && mkdir -p /tmp/beads-unpack \
    && tar -xzf /tmp/beads.tar.gz -C /tmp/beads-unpack \
    && install -D -m 0755 "$(find /tmp/beads-unpack -name bd -type f | head -1)" /usr/local/lib/jvsl/bd \
    && rm -rf /tmp/beads-unpack /tmp/beads.tar.gz

# 7.3.0 `bd` on PATH is a wrapper; the binary above is off PATH, at
# /usr/local/lib/jvsl/bd. Debt a-task-can-be-closed-without-the-reviews-
# acceptance (gh-363): the agent closed twelve tasks nobody had accepted, with a
# plain `bd close`, and nothing refused it. The wrapper refuses to close a task
# that is not accepted, a rejected proposal, dropped or a study topic, and
# hands every other command to the binary untouched — see core/bin/bd.sh.
# Named bd.sh in the tree for the same reason claude.sh is.
COPY core/bin/bd.sh /usr/local/bin/bd
RUN chmod 0755 /usr/local/bin/bd

COPY core/cont-init/45-beads.sh /custom-cont-init.d/45-beads.sh
RUN chmod +x /custom-cont-init.d/45-beads.sh

# 7.3.1 bd's usage metrics are off. **bd ships them on**: the name of every
# command run, its version and the platform, keyed by a machine-derived id.
# Measured on 2026-10-07, after dozens of commands had already reported from
# this environment. The operator decided that nothing leaves the machine without
# a decision, as with ai-memory's provider. bd honours DO_NOT_TRACK, the common
# convention, and this covers the boot hook and a person's terminal. The agent's
# sandbox clears its environment, so core/bin/jail-common.sh passes it again.
ENV DO_NOT_TRACK=1

# 6. The normative documents, and the hook that puts two of them where the agent
# loads them from.
#
# **They travel in the image rather than in a project.** A project used to vendor
# the template as a submodule and import them from inside it; a project now
# installs an extension, and what the extension carries is baked here. A rule
# corrected upstream reaches a project when it rebuilds rather than when somebody
# remembers to copy it, which is the property the submodule arrangement had and
# the only one worth keeping from it.
#
# All twenty-seven are carried. The hook writes two to `~/.claude/rules/`, which
# load with no import at all; the rest stay here to be read when they are the
# subject, INITIALIZATION.md above all — 13.7 KB about a moment that happens
# once, which has no business resident in every session.
COPY docs/agent /opt/jvsl/docs/agent
COPY core/cont-init/50-agent-rules.sh /custom-cont-init.d/50-agent-rules.sh
RUN chmod +x /custom-cont-init.d/50-agent-rules.sh

# The image stays as root: LinuxServer's s6-overlay needs to start as root
# so it can then apply PUID/PGID and drop privileges to user 'abc'.
# Stack fragments (stacks/*/Dockerfile.frag) are concatenated after this
# block as additional RUN steps — this doesn't affect USER root, which is
# only resolved at runtime by s6-overlay.

# Which is exactly why a dev container client has to be told something the
# image's USER does not say. Left to itself, a client connects as USER — root —
# and the first connection writes root-owned state into /config, which is a
# persistent volume: the damage outlives every rebuild. Observed, not feared.
#
# `remoteUser` governs only the client's own processes (its server, terminals,
# tasks, debuggers), which is the whole scope wanted here.
#
# **`containerUser` is deliberately absent, and must stay absent.** It sets the
# user the container is *started* as, and the paragraph above is why that has to
# be root. Declaring it would stop the container booting at all, with an error
# naming neither this label nor s6. It is not written down as root either: a
# field a later reader completes because it looks half-filled is worse than a
# comment saying why it is not there. core/check-devcontainer-metadata.sh enforces the
# absence rather than trusting this paragraph to be read.
#
# **Exactly one fragment may declare this key.** The fragments are concatenated
# into one Dockerfile, and a LABEL whose key is already set replaces it rather
# than merging — so a stack declaring its own would take remoteUser away for
# that stack alone, silently. Letting several parts contribute (the remote
# editor's per-stack extensions will want to) needs a mechanism that does not
# exist yet; until it does, a second declaration is a bug, and the same test
# catches it.
# The devcontainer.metadata label is not declared here any more. It is composed
# from core/devcontainer.json and each selected stack's, and emitted by
# the composer (src/build/compose.ts) as the last line of the generated Dockerfile —
# the only position a later LABEL cannot replace. core/devcontainer.json is
# where this image's own entry lives now.

# The release that built this image (fo3.2.2), for the verify skill: it reports
# the release a container is on, and only the image can say it. The workspace
# path is the same everywhere, and the configuration can be regenerated by a
# newer extension while the image stays the one an older one built.
#
# **Passed by the build, never guessed.** The extension passes its own version
# as JVSL_RELEASE and CI passes package.json's; a build that passes none fails
# here, naming it, rather than writing an empty or a default release.
#
# **At the end of core, and that costs something on purpose.** A changed build
# argument misses the cache from the first RUN after it, so every stack layer
# composed after core is rebuilt when the extension's release changes. Chosen
# over the composer's tail on 2026-12-01, keeping the record in core's own
# fragment, where the task put it.
ARG JVSL_RELEASE
RUN test -n "${JVSL_RELEASE}" || { echo "core: no JVSL_RELEASE build argument, so this image would not know which release built it. Pass --build-arg JVSL_RELEASE=<the extension's version>; the extension's build does." >&2; exit 1; }; \
    mkdir -p /opt/jvsl && printf '%s\n' "${JVSL_RELEASE}" > /opt/jvsl/release
