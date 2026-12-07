# Release Instructions

Follow these instructions to publish a new release.

## Release Preparation

### On GitHub

- Draft the release notes

### In the repository

- Open `azure-pipelines.yml`
    - Set `lvssh2.version` to the release version
- Open `lvssh2.vipb`
    - Update release notes
    - (Optional) Bump copyright year
- (Optional) Bump copyright year in `LICENSE.txt`
- Commit the changes to a dedicated release branch
- Open a release PR
- Merge the PR

The pipeline sets the package version and the lvssh2 version in the published SBOM. The versions in `lvssh2.vipb` and `lvssh2.cdx.json` are placeholders (`0.0.0`) and must not be changed, so that a build outside the pipeline cannot be mistaken for a release.

## Release

### On Azure Pipelines

- Wait for the pipeline run of the merged release PR on `main` to succeed
- Download the `lvssh2-vi-package` artifact of that run

### On GitHub

- Add `pnr_lib_lvssh2-<version>.<build>.vip` from the artifact to the release
- Add `pnr_lib_lvssh2-<version>.<build>.vip.cdx.json` from the artifact to the release

The pipeline assigns `<build>`. It increments with every package build of a version.