# Releasing Quilt

[CI](../.github/workflows/ci.yml) checks pull requests and pushes to main.
[Release](../.github/workflows/release.yml) runs those same checks, assembles
the two SDKs and verifies their checksums. Only a pushed version tag can
create a GitHub release draft. Publication is always manual.

## Prepare the release

1. Set `project(Quilt VERSION 1.0.0 LANGUAGES CXX)` in the root CMake file.
   Update the versions in the installation examples. Write the version's
   [changelog](changelog/), named like `v1.0.0.md`, and give it the release
   date. It becomes the release notes. Prereleases use the same file:
   `v1.1.0-rc.1` takes `v1.1.0.md`.
2. Commit the framework, packaging, workflows and documentation together.
   Push to `main` or merge a reviewed pull request. Check that GitHub Actions is
   enabled and the repository allows the draft job to request `contents: write`.
   The workflow uses GitHub's built-in token and needs no personal token.
3. Wait for [CI](https://github.com/KromaKobra/quilt/actions/workflows/ci.yml)
   to pass. Linux checks the Qt 6.8.3 source consumer and C++ example.
   Qt 6.12.1 runs the Linux QML suite and tests extracted Windows and Linux
   SDKs. Windows also checks debug linking.
4. Open [Actions → Release](https://github.com/KromaKobra/quilt/actions/workflows/release.yml),
   choose **Run workflow**, select **main** and start the run. Check the commit
   SHA and download **release-preview** from the run summary. Extract it and
   review `RELEASE.md`, both zips and `SHA256SUMS`. The draft job is skipped.
   Follow the [SDK guide](prebuilt.md) to try an example with a matching kit.

## Tag the tested commit

From an up-to-date, clean main checkout, confirm both SHAs below equal the
commit tested in the rehearsal. If main changed, repeat the rehearsal.

```sh
git fetch origin --tags
git status --short
git rev-parse HEAD origin/main
git tag -a v1.0.0 -m "Quilt 1.0.0"
git push origin refs/tags/v1.0.0
```

The tag is public as soon as you push it. A suffix such as `v1.1.0-rc.1`
marks a prerelease and requires project version 1.1.0. A tag push rebuilds
the SDKs, so verify the draft's own checksums. Rebuilds can differ in bytes.

## Publish

Wait for the tag's Release run to pass. Open [Releases](https://github.com/KromaKobra/quilt/releases),
edit the draft, verify its tag, notes, links and three attached files, and
select **Publish release**. GitHub provides source archives separately.
For a stable version leave the prerelease box clear.

For a transient failure, rerun failed jobs on the same commit. Check for an
incomplete draft before retrying creation. Remove only an incomplete,
unpublished draft, retaining the tag. If a code change is needed after tagging,
prepare a new patch version. Keep published tags, checksums and assets fixed.

## Compatibility

Patch releases fix defects. Minor releases add compatible features. Reserve
breaking changes to documented QML imports, types, properties, signals, methods,
CMake targets, theme APIs or persisted data formats for major releases.
Check existing saved layouts and parameter data when changing persistence.
Private implementation types are outside this policy. Binary compatibility
is limited to the [documented kit](prebuilt.md).

When changing the Qt matrix, update the expected filenames in Release
and the SDK guide together. The [installer](../.github/install-qt.cmake)
reads Qt's kit-specific archive layout, including the separate Windows
compiler repository. Rehearse every matrix change before tagging.
