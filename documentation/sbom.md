# Image SBOM

Every release attaches a CycloneDX SBOM per image and platform, such as
`groupwriter-frontend-linux-amd64.cdx.json` and
`groupwriter-backend-linux-amd64.cdx.json`, and signs each as an attestation
on that image's digest. `.github/workflows/sbom.yml` generates and signs the
SBOMs. `.github/sbom.json` sets the supplier, the license and the packages each
SBOM must list. The release run fails when one of them is missing.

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
