# Sudoku → TestFlight helpers

Used by `.github/workflows/sudoku-testflight.yml`.

## Secrets

| Secret | What |
| --- | --- |
| `ASC_KEY_ID` | App Store Connect API key id (Admin) |
| `ASC_ISSUER_ID` | Issuer id for that key |
| `ASC_KEY_P8` | Full text of the `.p8` file |
| `IOS_DIST_P12_BASE64` | Base64 of the Apple Distribution `.p12` (one-time) |
| `IOS_DIST_P12_PASSWORD` | Password of that `.p12` |

Automatic signing at archive time wants an **iOS Development** profile, which
needs a registered device. This team has none, so the workflow uses
**manual App Store signing** instead: the distribution certificate from the
`.p12`, plus an App Store provisioning profile created over the API (no
devices required).

## One-time: make the distribution `.p12`

Apple will not give you the private key of an existing certificate. Create
one once on any Linux or Mac box that has `python3` and `openssl`:

```bash
cd apps/sudoku/tool/testflight
export ASC_KEY_ID=...
export ASC_ISSUER_ID=...
export ASC_KEY_PATH=/path/to/AuthKey_XXXXXX.p8
export IOS_DIST_P12_PASSWORD='choose-a-password'
python3 create_distribution_cert.py
```

Then set the two secrets it prints (`IOS_DIST_P12_BASE64`,
`IOS_DIST_P12_PASSWORD`). Keep `AppleDistribution.p12` in a password
manager as well.

If the account already has distribution certificates and you still have
their `.p12`, encode that file instead of creating another:

```bash
base64 -w0 AppleDistribution.p12   # Linux
base64 -i AppleDistribution.p12 | tr -d '\n'   # macOS
```
