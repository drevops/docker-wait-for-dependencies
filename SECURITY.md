# Security policy

Follow this page to report a security issue in this project or to check that an image came from it.

## Supported versions

Security fixes go into the latest release only. Before you report an issue, confirm that it affects the latest release or `main`.

## Report a vulnerability

Report a vulnerability privately, so it stays hidden until a fix is out. Use either channel:

- Open a [private security advisory](https://github.com/drevops/docker-wait-for-dependencies/security/advisories/new). The same form opens from **Report a vulnerability** on the repository's **Security** tab.
- Email security@drevops.com.

Keep the details out of public issues, pull requests and discussions.

Include the following in your report:

- The affected version, or the commit on `main`
- What an attacker can do with the issue
- The steps to reproduce it, with a proof of concept when you have one
- Any fix or workaround you know of

## What happens after you report

We reply to every report within 14 days. When we confirm the issue, we agree on a disclosure date with you and prepare the fix in a private fork.

We disclose the issue in a GitHub security advisory, published with the release that fixes it. The advisory credits you unless you ask to stay anonymous. It carries a CVE identifier when the issue needs one.

## Verify a Docker image

Each release image carries a build provenance attestation, an SBOM and provenance metadata. Check the attestation of the Docker Hub image with [GitHub CLI](https://cli.github.com/):

```bash
gh attestation verify oci://index.docker.io/drevops/docker-wait-for-dependencies:TAG \
  --repo drevops/docker-wait-for-dependencies \
  --signer-workflow drevops/docker-wait-for-dependencies/.github/workflows/release-docker.yml \
  --source-ref refs/tags/TAG
```

To check the image on GitHub Container Registry, run:

```bash
gh attestation verify oci://ghcr.io/drevops/docker-wait-for-dependencies:TAG \
  --repo drevops/docker-wait-for-dependencies \
  --signer-workflow drevops/docker-wait-for-dependencies/.github/workflows/release-docker.yml \
  --source-ref refs/tags/TAG
```

The `--signer-workflow` and `--source-ref` options accept only an attestation that the `Release Docker` workflow signed for that tag. Replace both `TAG`s in a command with a release tag. Docker Hub carries every release, such as `26.10.0`. GitHub Container Registry carries releases after `26.12.1` only. When the maintainers publish to Docker Hub under another name through the `DOCKER_IMAGE` variable, use that name in the Docker Hub command in place of `drevops/docker-wait-for-dependencies`, without a `docker.io/` or `index.docker.io/` prefix. The `canary` image has no attestation.
