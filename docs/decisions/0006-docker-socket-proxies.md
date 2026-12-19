# 0006: No container gets the Docker socket; a read-only proxy instead

**Date:** 2026-11-30 · **Status:** accepted, running

## Context

Two containers need the Docker API: Homepage (to show whether each container is running) and Diun (to compare running images with the newest versions). The usual way is to mount `/var/run/docker.sock` into them, but write access to that socket is root on the host in practice: anything that can talk to it can start a privileged container with the host's disk mounted.

## Decision

- **`dockerproxy`** ([Tecnativa docker-socket-proxy](https://github.com/Tecnativa/docker-socket-proxy)) is the only container that mounts the socket. It allows `CONTAINERS=1` and `IMAGES=1` (read-only listing) with `POST=0`, so no create, start, stop, exec, image pull or volume call gets through.
- Homepage and Diun talk to `tcp://dockerproxy:2375` and mount nothing.
- The proxy publishes no port; only containers on the stack's network can reach it.

## Consequences

- A compromise of Homepage or Diun can read container and image metadata but can't change anything or reach the host.
- One small extra container to keep updated.
- Anything added later that needs to *act* on containers (restart, update) gets its own proxy with only that permission, rather than widening this one.
