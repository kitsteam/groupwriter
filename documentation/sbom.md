# Image SBOM

Every release attaches a CycloneDX SBOM per image and platform, such as
`groupwriter-frontend-linux-amd64.cdx.json` and
`groupwriter-backend-linux-amd64.cdx.json`, and signs each as an attestation
on that image's digest. `.github/workflows/sbom.yml` generates and signs the
SBOMs. `.github/sbom.json` sets the supplier, the license and the packages each
SBOM must list. The release run fails when one of them is missing.

The frontend runs as a bundle, so the image build writes the frontend and each
of its runtime dependencies to the CycloneDX file
`/usr/share/groupwriter/groupwriter-frontend.cdx.json` with `pnpm sbom`. The
SBOM lists those packages from there. pnpm 12 copies each package author, email
included, into the file. `.github/scripts/sbom/strip-emails.jq` removes the
addresses, and the image build fails if one remains. The build reads the filter
through the named build context `sbom-scripts` (`.github/scripts/sbom`), because
the frontend build context is `frontend/`. A local build of the `production`
target needs `--build-context sbom-scripts=.github/scripts/sbom`.

The release workflow applies the filters in `.github/scripts/sbom/`
(`set-root-component.jq` and `strip-emails.jq`) to the SBOM that Syft writes.
They are identical in every repository. A package without a version keeps the
version `UNKNOWN`. Syft reports one for an import path that holds its own
`package.json` inside an npm package, such as `rxjs/operators`, next to the
package itself.

A release on a fork publishes both images without an SBOM and shows a warning
per image, because the fork's `.github/sbom.json` still names the images and
supplier of this repository. To turn the SBOM on, set each `images[].image` to
the fork's image and `supplier` to the fork's supplier. In any other
repository, the release run fails when `.github/sbom.json` does not list a
built image.

List the platform digests of a release, then verify one. Replace `<image>` with
`frontend` or `backend`:

```bash
docker buildx imagetools inspect ghcr.io/b310-digital/groupwriter/groupwriter-<image>:<tag>
gh attestation verify oci://ghcr.io/b310-digital/groupwriter/groupwriter-<image>@sha256:<platform digest> \
  --repo b310-digital/groupwriter \
  --predicate-type https://cyclonedx.org/bom \
  --signer-workflow b310-digital/groupwriter/.github/workflows/sbom.yml \
  --source-ref refs/tags/<tag>
```

Scan an SBOM with Grype:

```bash
gh release download <tag> --repo b310-digital/groupwriter --pattern '*.cdx.json'
grype sbom:groupwriter-backend-linux-amd64.cdx.json
```
