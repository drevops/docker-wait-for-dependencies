# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Docker wait for dependencies is a containerized tool that waits for services to be ready before proceeding. It supports:
- **TCP connectivity checks**: Wait for services via `host:port` format
- **Shell command health checks**: Execute arbitrary commands and wait for success
- **Configurable timeouts and intervals**: Environment variable control

The project creates a minimal Alpine Linux Docker image (`drevops/docker-wait-for-dependencies`) used in Docker Compose workflows to ensure service dependencies are ready before starting dependent services.

## Architecture

### Core Components
- **`entrypoint.sh`**: Main shell script containing all logic
  - `is_host_port()` function: Validates host:port format with strict regex validation
  - `stop_probe_after()` function: Watchdog that sends `SIGKILL` to a probe's process group once its time is up, so a probe that traps `SIGTERM` can't exit 0 and pass as ready
  - `run_probe()` function: Runs 1 attempt in its own process group (`set -m`) with a `stop_probe_after()` watchdog, returns the probe's exit status, and kills whatever the attempt left running; every attempt gets at least 1s
  - `wait_probe()` function: Shared poll loop that retries a probe through `run_probe()`, capping each attempt at the time left, until it succeeds or `TIMEOUT_LENGTH` passes, with a "still waiting" notice at most once every 10s
  - `wait_tcp()` function: Checks TCP connectivity with `nc -z` through `wait_probe()`
  - `wait_cmd()` function: Runs a shell command health check with `bash -c` through `wait_probe()`
- **`Dockerfile`**: Minimal Alpine base with bash and curl, running as the unprivileged `wait` user (UID and GID `10001`) in `/home/wait`
- **Test fixtures**: Docker Compose files for TCP (`docker-compose.tcp.yml`) and command-based (`docker-compose.cmd.yml`) testing

### Environment Variables
- `SLEEP_LENGTH` (default: 2): Seconds between check attempts
- `TIMEOUT_LENGTH` (default: 300): Wait time for each target; an attempt still running when it passes is stopped, and the attempt after the last sleep always gets at least 1s, so a target can overrun by up to `SLEEP_LENGTH` + 1s
- `SUMMARY_ENABLED` (default: true): Show completion summary
- `DEBUG` (default: unset): Set to `1` to trace every command with `set -x`

## Development Commands

### Linting and Formatting
```bash
npm run lint      # Run shellcheck, shfmt, and hadolint on all files
npm run lint-fix  # Auto-fix shell script formatting with shfmt
```

### Testing
```bash
npm run test-unit       # Run unit tests with BATS (tests/unit.bats)
npm run test-coverage   # Run unit tests under kcov, writing .coverage-html (what CI runs)
npm run test-functional # Run functional tests with Docker Compose (tests/functional.bats)
```

Unit tests cover `is_host_port()` validation, `run_probe()` exit statuses, probes stopped at the timeout along with their child processes, `wait_tcp()` and `wait_cmd()` with mocked `nc` and `date`, and the entrypoint's exit codes and summary, using data providers where cases repeat. A generated-input test checks `is_host_port()` against 500 random targets and prints its seed on failure. Set `TEST_HOST_PORT_SEED` to that seed to rerun the same targets on the same Bash version. Leak checks run the call inside `$(...)` with FD 4 duplicated onto the capture, so the substitution only returns once every probe process has exited. Functional tests use Docker Compose to verify real TCP and command-based waiting scenarios, including a command still running at the timeout, a command that checks it runs as a non-root user and a port written with a leading zero.

### Test Framework
- **BATS** (Bash Automated Testing System) with `@drevops/bats-helpers` library
- **Test structure**: `tests/_loader.bash` provides `setup()`, the `container_cleanup()` helper and utilities; `tests/functional.bats` runs the cleanup before the suite and after each test
- **Docker integration**: Tests build and run the container with test services
- **Fixtures**: Separate compose files for TCP vs command testing scenarios

### Continuous Integration
- The `test` job in `test.yml` runs on a bare `ubuntu-latest` runner. It lints with `luizm/action-sh-checker` (ShellCheck and shfmt) and `hadolint/hadolint-action` instead of `npm run lint`, then runs the same `npm run test-coverage` and `npm run test-functional` scripts listed above
- The `SHFMT_OPTS` passed to `luizm/action-sh-checker` must match the `shfmt` flags in the `lint` and `lint-fix` scripts in `package.json`, so CI and `npm run lint` check formatting the same way
- It installs Node.js 24 with `actions/setup-node` and builds kcov from source outside the workspace, since no action installs kcov
- The kcov step fetches the commit in `KCOV_COMMIT`, not the tag in `KCOV_VERSION`, because a tag can be moved. A `customManagers` regex in `renovate.json` updates both values together through the `github-tags` datasource, so keep `KCOV_COMMIT` on the line right after `KCOV_VERSION`
- The `main` ruleset requires the `test` check, which is the job id; don't rename the job or give it a `name:` key without updating the ruleset in the same change
- Every workflow starts from `permissions: {}` and grants each job only what it needs; give any new job its own `permissions` block
- Every action is pinned to a commit SHA and every `actions/checkout` step sets `persist-credentials: false`
- npm installs run with `--ignore-scripts`, and `.npmrc` sets `ignore-scripts=true` for local installs
- `audit.yml` runs OpenSSF Scorecard on pushes to `main`, weekly and on branch protection changes. Its `Security` job also runs on pull requests: CodeQL on the workflows (`actions` language), then Semgrep (`r/bash` and `p/dockerfile` rules) from a digest-pinned image, which fails the job on any finding. Results appear under **Security > Code scanning**
- A `customManagers` regex in `renovate.json` updates images run with `docker run` in workflows and in `package.json` scripts, such as Semgrep and hadolint
- `.github/CODEOWNERS` requests the owner's review for every change under `.github/`
- Renovate waits 3 days before offering a new version and groups minor and patch updates into 1 automerged pull request and major updates into another

## Container Usage Patterns

The container is designed to be used as a dependency gate in Docker Compose:

```yaml
wait-for-dependencies:
  image: drevops/docker-wait-for-dependencies:latest
  depends_on: [service1, service2]
  command: service1:5432 service2:6379 "curl -f http://api:8080/health"
```

## Release Process

`RELEASING.md` describes how to release the project. When asked to release a version, follow it. Update it in the same change as any release workflow.

- `draft-release-notes.yml` drafts the next release on every push to `main`; the `RELEASE_VERSION_SCHEME` repository variable is `calver`, so drafts are named `YY.M.N`, where `N` is 1 more than the highest patch tagged this month, or `0`
- `release-docker.yml` runs on a bare version tag (`26.10.0` or `26.10.0-rc.1`) and stops unless the tagged commit is on `main`. It builds the image for `linux/amd64` and `linux/arm64` with `provenance: mode=max` and an SBOM, and pushes it to Docker Hub and GHCR under 1 digest. It then signs a build provenance attestation for that digest in each registry
- `test.yml` pushes the `canary` image to Docker Hub and GHCR after tests pass on `main`
- Both jobs sign in to GHCR with `GITHUB_TOKEN` through a job-level `packages: write` permission, so GHCR needs no secret
- `DOCKER_USER` and `DOCKER_PASS` live only in 2 environments. The release job uses `release`, which only `*.*.*` tags can deploy to and a reviewer must approve. The canary job uses `canary`, which only `main` can deploy to. Give any new job that pushes an image the matching `environment:`
- The `DOCKER_IMAGE` repository variable overrides the Docker Hub image name for both the release and the canary push; it defaults to `drevops/docker-wait-for-dependencies`
- The GHCR image name is always `ghcr.io/<owner>/<repository>` in lowercase, because `GITHUB_TOKEN` can push only to packages of the repository owner
- Versioning follows CalVer `YY.M.patch`, for example `26.10.0`
- The `tags` repository ruleset blocks creating, updating and deleting tags for everyone except the maintain and admin roles, so only they can publish a release

## Updating from the template

This project was generated from the [Scaffold](https://getscaffold.dev) template and can pull the template's latest infrastructure at any time. When asked to "update scaffold", fetch the updater skill into the git-ignored `.claude/skills/` directory, then invoke it:

1. Create the target directory:

   ```bash
   mkdir -p .claude/skills/update-consumer-scaffold
   ```

2. Find the tag of the latest template release:

   ```bash
   gh release view --repo AlexSkrypnyk/scaffold --json tagName --jq .tagName
   ```

3. Download the skill of that release, with `TAG` replaced by the tag from step 2. A published release can't change, so the skill is the one that release shipped:

   ```bash
   curl -fsSL https://raw.githubusercontent.com/AlexSkrypnyk/scaffold/refs/tags/TAG/.scaffold/skills/update-consumer-scaffold/SKILL.md -o .claude/skills/update-consumer-scaffold/SKILL.md
   ```

4. Invoke the `update-consumer-scaffold` skill and follow its steps.

This project has diverged from the Scaffold layout (1 combined `test.yml`, BATS tests under `tests/`, a root `package.json`). Generate a fresh Scaffold project in a scratch directory with matching options and port its changes by hand instead of cleaning the project root. Don't add Scaffold's `update-dependencies.yml`.

## Configure the GitHub repository

When asked to configure the project's GitHub repository (settings, labels, security settings or rulesets), run the following command in the project root:

```bash
curl -fsSL https://getscaffold.dev/install.sh | bash -s -- github
```

It needs GitHub CLI (`gh`) and a token in `SCAFFOLD_GITHUB_TOKEN`; it never uses the logged-in `gh` account. Add `--dry-run` to print the changes without making them. Keep release immutability on: the image and its attestations go to Docker Hub and GHCR, and the GitHub release carries no assets.
