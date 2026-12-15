# Threat model: docker-wait-for-dependencies
<!-- threat-model-format: 1 -->

## System
A minimal Alpine container image whose entrypoint waits for TCP ports or shell commands to succeed before a Docker Compose stack continues.
It ships as `drevops/docker-wait-for-dependencies` on Docker Hub and `ghcr.io/drevops/docker-wait-for-dependencies` on GHCR, for `linux/amd64` and `linux/arm64`.
Operators consume it as a dependency gate in their own Compose files; it runs no server and opens no listening port.
What ships: `Dockerfile` and `entrypoint.sh`. Tests (`tests/`), lint config, `package.json` and docs do not ship in the image.

## Principals
- P1 Outside contributor: anyone who opens a pull request, including from a fork. Controls: the code, tests and workflow files in their branch. Trusted for: nothing.
- P2 Network services the container probes: the hosts named in `host:port` targets and the endpoints a command target contacts. Controls: whether a port accepts connections and what a command such as `curl` receives. Trusted for: nothing.
- P3 Operator: the person who writes the Compose file that runs the image. Controls: the container command (targets), `SLEEP_LENGTH`, `TIMEOUT_LENGTH`, `SUMMARY_ENABLED`, `DEBUG` and `user:`. Trusted for: running arbitrary shell commands in the container, by design.
- P4 Maintainer: holder of write, maintain or admin role on the repository. Controls: merges to `main`, repository variables (`DOCKER_IMAGE`, `RELEASE_VERSION_SCHEME`, `CI_*_IGNORE_FAILURE`) and secrets. Trusted for: publishing images; only maintain and admin can create tags (assumed from the `tags` ruleset described in `CLAUDE.md`).
- P5 Upstream dependency publishers: the publishers of the GitHub Actions, Docker images, npm packages and kcov source that Renovate tracks. Controls: the content of new releases, which Renovate automerges into `main` after `minimumReleaseAge` in `renovate.json`, and which then run in the canary push job. Trusted for: nothing beyond the pinned digest or commit.

## Assets
- A1 Published images and their tags on Docker Hub and GHCR: a malicious push reaches every stack that pulls `latest`, `canary` or a version tag.
- A2 Registry credentials: `DOCKER_USER` / `DOCKER_PASS` secrets and the `GITHUB_TOKEN` with `packages: write` in the push jobs.
- A3 Build provenance attestations: a forged or missing attestation lets a tampered image pass `gh attestation verify`.
- A4 The operator's stack ordering: a probe that reports ready too early, or never times out, starts dependents against unready services.

## Wanted
- W1 A pull request from P1 reaches registry credentials, `packages: write`, or a push to Docker Hub or GHCR. Where: S3. Why: A1 and A2 are the highest-impact assets. (assumed)
- W2 A target that `is_host_port()` accepts but that runs through `bash -c`, or a `host:port` target whose host or port reaches `nc` as an option. Where: S1. Why: the parser decides between a fixed command and a shell. (assumed)
- W3 A probe that exits 0 without the dependency being ready, or survives `TIMEOUT_LENGTH`. Where: S1. Why: A4. (assumed)
- W4 A release or canary image built from a commit that is not on `main`, or an attestation bound to the wrong digest or name. Where: S3. Why: A1 and A3. (assumed)
- W5 The image runs as root by default or ships extra tooling beyond `bash` and `curl`. Where: S2. Why: the image runs inside operators' stacks. (assumed)

## Not wanted

## Validation
- V1 A finding against S1 names the exact target string and environment values, and the line in `entrypoint.sh` it reaches.
- V2 A finding against S3 names the trigger event, the principal who can cause it, and the job and step that reach the credential or push.
- V3 Check S1 findings with `npm run test-unit` (BATS, `tests/unit.bats`) and S2 findings with `npm run test-functional` (Docker Compose, `tests/functional.bats`).
- V4 Command execution by P3 through a non-`host:port` target is the documented contract (`README.md` "Security") and is not a finding on its own.

## Surfaces
### S1 Entrypoint target parsing and probing
- paths: `entrypoint.sh`
- reached by: P3, P2
- input: the container command arguments, the `SLEEP_LENGTH`, `TIMEOUT_LENGTH`, `SUMMARY_ENABLED` and `DEBUG` environment variables, and the responses of probed services.
- invariants:
  - I1 A target is `host:port` only when it has no `://`, space or `/`, exactly 1 colon, a host matching `^[A-Za-z0-9._-]+$` and a base-10 port from 1 to 65535. Enforced: `entrypoint.sh` `is_host_port`.
  - I2 A `host:port` target runs `nc -z --` with host and port as separate operands after the option separator, and never through a shell. Enforced: `entrypoint.sh` `wait_tcp`.
  - I3 Each probe attempt runs in its own process group and receives `SIGKILL` when its time is up, so a probe that traps `SIGTERM` cannot report ready. Enforced: `entrypoint.sh` `run_probe`, `stop_probe_after`.
  - I4 A target that times out exits the container with status 1 and skips later targets. Enforced: `entrypoint.sh` `main`, `wait_probe`.
- sinks: `bash -c` in `wait_cmd`, `nc -z` in `wait_tcp`, `kill -KILL` on process groups in `run_probe`.

### S2 Container image build
- paths: `Dockerfile`, `.dockerignore`
- reached by: P1, P4
- input: the base image reference and the files copied into the image.
- invariants:
  - I5 The base image is pinned by digest. Enforced: `Dockerfile` `FROM`.
  - I6 The image runs as the numeric unprivileged user `10001:10001`. Enforced: `Dockerfile` `USER`.
- sinks: `apk add`, `COPY entrypoint.sh`.

### S3 CI and release pipelines
- paths: `.github/workflows/*.yml`, `.github/release-drafter.yml`, `.github/CODEOWNERS`, `renovate.json`, `.npmrc`, `package.json`, `package-lock.json`
- reached by: P1 (pull request workflows), P4 (pushes to `main`, tags, variables), P5 (automerged dependency updates)
- controls: `.github/CODEOWNERS` requests the owner's review for every change under `.github/`; it blocks a merge only if the `main` ruleset requires code owner review (needs validation). Renovate's `docker run` regex manager tracks the images in workflows and in the `package.json` `lint` script.
- input: pull request code and workflow files, tag names, repository variables, dependency versions, the kcov source that the `test` job builds with `sudo`.
- invariants:
  - I7 Every workflow starts from `permissions: {}` and each job grants only what it uses. Enforced: `.github/workflows/*.yml` top-level and job `permissions`.
  - I8 `packages: write`, the Docker Hub login and the GHCR login exist only in `push-canary-to-registry` (push to `main`, after `test`) and `push-release-to-registry` (version tags); never in a job that runs on `pull_request`. Enforced: `.github/workflows/test.yml` `push-canary-to-registry` `if`, `.github/workflows/release-docker.yml` `on.push.tags`, `environment: canary` on `push-canary-to-registry` and `environment: release` on `push-release-to-registry`. The deployment rules of `canary` (a branch rule for `main`) and `release` (a tag rule for `*.*.*` and a required reviewer) and the absence of repository-level `DOCKER_USER` and `DOCKER_PASS` secrets are GitHub settings outside the repository (needs validation).
  - I14 The `test` job builds kcov only from the commit SHA in `KCOV_COMMIT`, never from a tag name. Enforced: `.github/workflows/test.yml` step `Install Kcov`; Renovate updates `KCOV_VERSION` and `KCOV_COMMIT` together through a `customManagers` regex in `renovate.json`.
  - I9 A release runs only for a tag matching `^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$` whose commit is an ancestor of the default branch. Enforced: `.github/workflows/release-docker.yml` step `Check release tag`.
  - I10 The GHCR image name comes only from `GITHUB_REPOSITORY`, lowercased; the Docker Hub name comes from the `DOCKER_IMAGE` variable or the default. Enforced: `.github/workflows/release-docker.yml` step `Set image names`, `.github/workflows/test.yml` step `Set GHCR image name`.
  - I11 Every action is pinned to a commit SHA, and every `actions/checkout` sets `persist-credentials: false`. Enforced: `.github/workflows/*.yml` `uses:` lines.
  - I12 npm installs never run lifecycle scripts. Enforced: `.npmrc` `ignore-scripts=true`, `.github/workflows/test.yml` `npm ci --ignore-scripts`.
  - I13 Both release attestations use the digest output of the single build step, bound to `index.docker.io/<image>` and the GHCR name. Enforced: `.github/workflows/release-docker.yml` steps `Attest Docker Hub image`, `Attest GHCR image`.
- sinks: `docker/build-push-action` push, `docker/login-action`, `actions/attest-build-provenance`, `release-drafter`, writes to `GITHUB_ENV`.

## Global invariants
- G1 No secret or write-scoped token is available to code from a fork pull request. Enforced: `.github/workflows/test.yml` `push-canary-to-registry` `if`, `.github/workflows/assign-author.yml` `if`.
