# Releasing

Every push and pull request runs the [build workflow](.github/workflows/build.yml) on an Apple Silicon
runner (`macos-26`). The workflow:

1. builds with `build.sh` and checks that both binaries are arm64,
2. installs from the source tree with `install.sh --ci`, runs `selftest.sh` (a real print job through cupsd to a local port), then uninstalls,
3. packages `epson-et-2860-macos-<version>-arm64.tar.gz` and installs and tests *that* archive as well,
4. *(only if signing secrets are set)* signs the binaries, builds a `.pkg`, and signs, notarizes,
   staples, installs and tests it,
5. uploads everything, plus `SHA256SUMS.txt`, as a workflow artifact.

## Cutting a release

```sh
git tag v1.8.10-1        # <upstream escpr version>-<release number of this repo>
git push origin v1.8.10-1
```

When a `v*` tag is pushed, the `release` job creates a GitHub release with generated notes and
attaches the artifacts.

## Optional: signing and notarization

Without these secrets the release still works: it contains only the `.tar.gz`, and `install.sh`
removes the quarantine flag on install. With them, you also get a signed, notarized `.pkg` that installs
with a double-click and no Gatekeeper warning.

This requires an [Apple Developer Program](https://developer.apple.com/programs/) membership.

| Repository secret | Value |
|---|---|
| `DEVELOPER_ID_APP_P12` | base64 of your *Developer ID Application* certificate + key, exported as `.p12` |
| `DEVELOPER_ID_INSTALLER_P12` | base64 of your *Developer ID Installer* certificate + key, exported as `.p12` |
| `P12_PASSWORD` | the export password used for both `.p12` files |
| `NOTARY_APPLE_ID` | the Apple ID email used for notarization |
| `NOTARY_TEAM_ID` | your 10-character Team ID |
| `NOTARY_APP_PASSWORD` | an [app-specific password](https://support.apple.com/en-us/102654) for that Apple ID |

To export and encode a certificate: open Keychain Access, right-click the certificate and choose
Export → `.p12`. Then run:

```sh
base64 -i DeveloperIDApplication.p12 | pbcopy   # paste into the secret
```

Add the secrets under Settings → Secrets and variables → Actions. The next tag will also produce the `.pkg`.
