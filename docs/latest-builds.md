# The latest builds

After each merge to `main`, CI publishes the programs as the release `latest`.
The links do not change:

`https://github.com/SolidVNC/REPOSITORY/releases/download/latest/FILE`

The action `publish-latest` of this repository does the work. It does these
steps:

1. Get all artifacts of the run with the name `package-*`.
2. Remove the version from the file names.
3. Write `SHA256SUMS`, and the attestation that GitHub made the files.
4. Upload the files to a draft.
5. Replace the release and the tag `latest`.

If an upload fails, the old build stays. An old run cannot replace a newer
build. The release is a prerelease, thus GitHub does not show it as a finished
version.

## Use the action

Add this job to the CI workflow. Put the name of the last test job in `needs`:

```yaml
  latest:
    if: ${{ !cancelled() && needs.result.result == 'success' && github.ref == 'refs/heads/main' }}
    needs: result
    runs-on: ubuntu-24.04
    permissions:
      contents: write
      id-token: write
      attestations: write
    steps:
      - uses: SolidVNC/.github/publish-latest@main
        with:
          version: 0.1.0
```

Write `version` only if the file names contain it.

The workflow must not do two runs of `main` at the same time. Use a
`concurrency` group for that.

## Test the action

```sh
tests/publish-latest.sh
```

The test uses a small copy of `gh`, and needs no network.
