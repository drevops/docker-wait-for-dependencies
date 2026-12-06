# Contributing

Thank you for considering a contribution to this project. This guide covers setting up a local environment, running the linting and tests, submitting a change and how dependency updates work. To release a version, follow [`RELEASING.md`](RELEASING.md).

## Local setup

You'll need Node.js, Docker, [ShellCheck](https://www.shellcheck.net/) and [shfmt](https://github.com/mvdan/sh) to lint and test, plus [kcov](https://github.com/SimonKagstrom/kcov) for code coverage. Install the test dependencies, including [Bats](https://github.com/bats-core/bats-core):

```bash
npm ci --ignore-scripts
```

## Linting and testing

```bash
npm run lint            # Lint shell scripts and Dockerfile
npm run lint-fix        # Auto-fix formatting issues
npm run test-unit       # Run unit tests
npm run test-coverage   # Run unit tests with code coverage
npm run test-functional # Run end-to-end tests with Docker
```

`npm run lint` runs hadolint in a container, and `npm run test-functional` builds the image and starts test stacks with Docker Compose, so both need Docker running. kcov doesn't report bash coverage reliably on macOS, so treat the coverage report from CI as the reference.

## Submit a change

Follow these rules for every pull request:

- Open the pull request against `main`.
- Add tests with every feature and every bug fix. A test for a bug fix fails without the fix.
- Follow the coding standard that `npm run lint` checks: ShellCheck and shfmt with 2-space indents for shell scripts, and hadolint for the `Dockerfile`.
- Make every required check on the pull request pass. The `main` branch ruleset blocks the merge until they do.

The `main` branch ruleset requires these checks:

| Check | Workflow | What it does |
|---|---|---|
| `test` | `Test` | Runs the checks from [Linting and testing](#linting-and-testing) and builds the image |
| `push-canary-to-registry` | `Test` | Pushes the `canary` image; skipped on pull requests |
| `Audit` | `Audit` | Scores the repository with OpenSSF Scorecard; skipped on pull requests |
| `Security` | `Audit` | Scans the workflows with CodeQL, and `entrypoint.sh`, the `Dockerfile` and the YAML files with Semgrep |
| `CodeQL` | None | Reports the CodeQL code scanning results |
| `codecov/patch`, `codecov/project` | None | Reports the code coverage from Codecov |

On a pull request from a fork, the Codecov checks don't report, so a repository admin merges it.

To report a security issue, follow [`SECURITY.md`](SECURITY.md) instead of opening a pull request.

## Dependency updates

Renovate offers a dependency version only after it has been published for 7 days. It groups minor and patch updates into 1 pull request and major updates into another, then merges each automatically after CI passes. The change then ships in the `canary` image.

## Maintain the project

Only the project's maintainers need the steps in this section.

### Update from the template

To pull the latest infrastructure from the [Scaffold](https://getscaffold.dev/) template into this project, ask Claude Code to "update scaffold". Claude Code follows the instructions in [`CLAUDE.md`](CLAUDE.md).

### Configure the GitHub repository

To apply the Scaffold repository settings, labels, security settings and rulesets to this project's GitHub repository, run the following command in the project's root directory:

```bash
curl -fsSL https://getscaffold.dev/install.sh | bash -s -- github
```

Add `--dry-run` to print the changes without making them. The command needs [GitHub CLI](https://cli.github.com) and a GitHub token in `SCAFFOLD_GITHUB_TOKEN`. The [GitHub repository setup](https://getscaffold.dev/github) page lists the permissions the token needs.

After the repository is configured, follow [Harden your project](https://getscaffold.dev/harden) for the security steps that only the project's owner can take, such as earning the OpenSSF Best Practices badge.
