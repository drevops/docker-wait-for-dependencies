# Releasing

Follow this guide to release a new version of this project. It's for maintainers with the maintain or admin role on the repository, because a tag ruleset lets only those roles create tags. It covers what a release publishes, the secrets the release workflow needs and the steps to publish a version. To change the code, follow [`CONTRIBUTING.md`](CONTRIBUTING.md).

## What a release publishes

Versions follow [CalVer](https://calver.org/) `YY.M.patch`, such as `26.10.0`, with no `v`. The [README](README.md#installation) explains each part.

The `Draft release notes` workflow runs on every push to `main`. It keeps a draft release with notes for every merged pull request. Its name is the next version for the current month: `.0` for the first release of the month, then the next patch number.

Publishing a release creates its tag, and the tag starts `Release Docker`. Before it builds anything, `Release Docker` checks the tag. It stops when the tag isn't 3 numbers with an optional suffix, such as `26.10.0` or `26.10.0-rc.1`, or when the tagged commit isn't on `main`.

`Release Docker` builds the image for `linux/amd64` and `linux/arm64`. It pushes the image to Docker Hub as `drevops/docker-wait-for-dependencies`, tagged with the version and `latest`. Each image carries provenance metadata, an SBOM and a signed build provenance attestation. [`SECURITY.md`](SECURITY.md#verify-a-docker-image) shows how to verify it.

Separately, every push to `main` that passes the `Test` workflow pushes the `canary` image.

To add the Docker Hub secrets that `Release Docker` and the canary push sign in with:

1. In the repository, open **Settings > Secrets and variables > Actions**.
2. On the **Secrets** tab, add a `DOCKER_USER` secret with your Docker Hub username.
3. Add a `DOCKER_PASS` secret with a Docker Hub access token. Use an access token, not the account password.

To publish to another image name, set the `DOCKER_IMAGE` repository variable on the **Variables** tab of the same page. Use that name, without a `docker.io/` or `index.docker.io/` prefix, in place of `drevops/docker-wait-for-dependencies` in the checks in [Release a version](#release-a-version).

## Release a version

Release at least monthly. A release starts on the repository's **Releases** page.

To release a version:

1. On the **Releases** page, click **Edit** on the draft release.
2. Confirm that the tag matches the draft's name, such as `26.10.0`. Confirm that the target is `main`.
3. Optional: Edit the release notes.
4. Click **Publish release**. GitHub creates the tag.
5. On the **Actions** tab, open the `Release Docker` run for the tag. Confirm that it passes and that [Docker Hub](https://hub.docker.com/r/drevops/docker-wait-for-dependencies/tags) lists the new tag.
6. Verify the image attestation:

   ```bash
   gh attestation verify oci://index.docker.io/drevops/docker-wait-for-dependencies:TAG --repo drevops/docker-wait-for-dependencies
   ```

   Replace `TAG` with the new version.

## Change the release process

To change where a release starts or what it publishes, change the release workflows in `.github/workflows`. Update this guide in the same pull request as the workflow change. Keep these parts of the guide current:

- Where a release starts, and the buttons that start it
- What each workflow publishes, and where
- The secrets and settings each workflow needs
- The checks that confirm a release worked

The [Scaffold release documentation](https://getscaffold.dev/ci/release) explains each release workflow in depth.
