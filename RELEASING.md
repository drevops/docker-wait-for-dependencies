# Releasing

Follow this guide to release a new version of this project. It's for maintainers with the maintain or admin role on the repository, because a tag ruleset lets only those roles create tags. It covers what a release publishes, the secrets the release workflow needs and the steps to publish a version. To change the code, follow [`CONTRIBUTING.md`](CONTRIBUTING.md).

## What a release publishes

Versions follow [CalVer](https://calver.org/) `YY.M.patch`, such as `26.10.0`, with no `v`. The [README](README.md#installation) explains each part.

The `Draft release notes` workflow runs on every push to `main`. It keeps a draft release with notes for every merged pull request. Its name is the next version for the current month: `.0` for the first release of the month, then the next patch number.

Publishing a release creates its tag, and the tag starts `Release Docker`. Before it builds anything, `Release Docker` checks the tag. It stops when the tag isn't 3 numbers with an optional suffix, such as `26.10.0` or `26.10.0-rc.1`, or when the tagged commit isn't on `main`.

`Release Docker` builds the image for `linux/amd64` and `linux/arm64`. It pushes that 1 build to 2 registries, tagged with the version and `latest`:

- `drevops/docker-wait-for-dependencies` on Docker Hub
- `ghcr.io/drevops/docker-wait-for-dependencies` on GitHub Container Registry (GHCR)

Both copies share 1 digest. Each image carries provenance metadata, an SBOM and a signed build provenance attestation, stored in its registry. [`SECURITY.md`](SECURITY.md#verify-a-docker-image) shows how to verify it.

Separately, every push to `main` that passes the `Test` workflow pushes the `canary` image to both registries.

`Release Docker` and the canary push run in the `publish` environment and sign in to Docker Hub with its secrets. The environment's deployment rules keep those secrets from workflows on other branches. To set up the `publish` environment:

1. In the repository, open **Settings > Environments** and click **New environment**. Name it `publish` and click **Configure environment**.
2. Under **Deployment branches and tags**, select **Selected branches and tags**. Add a branch rule for `main` and a tag rule for `*.*.*`.
3. Under **Environment secrets**, add a `DOCKER_USER` secret with your Docker Hub username.
4. Add a `DOCKER_PASS` secret with a Docker Hub access token. Use an access token, not the account password.
5. Open **Settings > Secrets and variables > Actions**. On the **Secrets** tab, delete any repository secrets named `DOCKER_USER` or `DOCKER_PASS`, because every branch can read a repository secret.

To publish to another Docker Hub image name, set the `DOCKER_IMAGE` repository variable on the **Variables** tab of **Settings > Secrets and variables > Actions**. Use that name, without a `docker.io/` or `index.docker.io/` prefix, in place of `drevops/docker-wait-for-dependencies` in the Docker Hub checks in [Release a version](#release-a-version).

`Release Docker` and the canary push sign in to GHCR with the workflow's `GITHUB_TOKEN`, so GHCR needs no secret. `GITHUB_TOKEN` can push only to packages of the repository owner, so the GHCR image name is always `ghcr.io/<owner>/<repository>` in lowercase. A new organization package can start out private, and anonymous pulls of a private package fail. After the first push to GHCR, make the package public:

1. Open the `docker-wait-for-dependencies` package on the organization's [**Packages**](https://github.com/orgs/drevops/packages) page.
2. Click **Package settings**.
3. Under **Danger Zone**, click **Change visibility**, select **Public** and confirm.
4. Confirm that the package page lists `drevops/docker-wait-for-dependencies` as its repository.

## Release a version

Release at least monthly. A release starts on the repository's **Releases** page.

To release a version:

1. On the **Releases** page, click **Edit** on the draft release.
2. Confirm that the tag matches the draft's name, such as `26.10.0`. Confirm that the target is `main`.
3. Optional: Edit the release notes.
4. Click **Publish release**. GitHub creates the tag.
5. On the **Actions** tab, open the `Release Docker` run for the tag. Confirm that it passes and that [Docker Hub](https://hub.docker.com/r/drevops/docker-wait-for-dependencies/tags) and [GHCR](https://github.com/drevops/docker-wait-for-dependencies/pkgs/container/docker-wait-for-dependencies) list the new tag.
6. Verify the image attestation in each registry:

   ```bash
   gh attestation verify oci://index.docker.io/drevops/docker-wait-for-dependencies:TAG \
     --repo drevops/docker-wait-for-dependencies \
     --signer-workflow drevops/docker-wait-for-dependencies/.github/workflows/release-docker.yml \
     --source-ref refs/tags/TAG
   gh attestation verify oci://ghcr.io/drevops/docker-wait-for-dependencies:TAG \
     --repo drevops/docker-wait-for-dependencies \
     --signer-workflow drevops/docker-wait-for-dependencies/.github/workflows/release-docker.yml \
     --source-ref refs/tags/TAG
   ```

   Replace `TAG` with the new version, here and in the next step.
7. Confirm that the GHCR image pulls on both architectures without signing in:

   ```bash
   docker logout ghcr.io
   docker pull --platform linux/amd64 ghcr.io/drevops/docker-wait-for-dependencies:TAG
   docker pull --platform linux/arm64 ghcr.io/drevops/docker-wait-for-dependencies:TAG
   ```

## Change the release process

To change where a release starts or what it publishes, change the release workflows in `.github/workflows`. Update this guide in the same pull request as the workflow change. Keep these parts of the guide current:

- Where a release starts, and the buttons that start it
- What each workflow publishes, and where
- The secrets and settings each workflow needs
- The checks that confirm a release worked

The [Scaffold release documentation](https://getscaffold.dev/ci/release) explains each release workflow in depth.
