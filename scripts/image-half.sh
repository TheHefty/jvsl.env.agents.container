#!/usr/bin/env bash
# image-half.sh <event> <base_ref>: prints `yes` when CI's image half — the core
# and stack image builds, their in-image checks and the booted tests — runs for
# this event, `no` when it is skipped on purpose.
#
# Why this exists: on 2026-12-02 five story-into-epic pull requests opened
# within a minute, each running about ten image builds that pull the base image
# from ghcr.io, and eleven builds failed on 429 Too Many Requests (debt
# several-image-pull-requests-open-at-once-hit-ghcr-ios-rate-limit, task 3yc.1).
# A story or an epic reaches master only through a pull request into master,
# and that pull request builds the image: building it on the way there spent
# the registry's limit on a check that runs again before it matters.
#
# **It skips only what the chain makes: a pull request into story/<…> or
# epic/<…>.** Everything else builds — a pull request into master, a push, an
# event it does not know, a base it was not given, and a pull request into any
# other branch. That last one is deliberate: a pull request stacked on a feature
# branch is retargeted to master when its base merges, and a retarget fires no
# new run, so it would reach master with the image never built and ci-green
# green. Like changed-scope.sh, it fails in the expensive direction.
#
# `skipped` is green to ci-green, which is what lets the skipped half pass.
set -uo pipefail

event="${1:-}"
base="${2:-}"
base="${base#refs/heads/}"

if [ "$event" = pull_request ]; then
    case "$base" in
        story/?*|epic/?*)
            echo no
            exit 0
            ;;
    esac
fi
echo yes
