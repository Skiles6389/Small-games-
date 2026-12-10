# Block Drop → TestFlight helpers

Used by `.github/workflows/blocks-testflight.yml`.

Shares the same five repository secrets as Sudoku and Minefield (same Apple
team and distribution `.p12`). The App Store provisioning profile is named
`BlockDropAppStore`. The bundle id `com.cngproductions.blocks` is already
registered in App Store Connect.

## Secrets

| Secret | What |
| --- | --- |
| `ASC_KEY_ID` | App Store Connect API key id (Admin) |
| `ASC_ISSUER_ID` | Issuer id for that key |
| `ASC_KEY_P8` | Full text of the `.p8` file |
| `IOS_DIST_P12_BASE64` | Base64 of the Apple Distribution `.p12` (already used by Sudoku / Minefield) |
| `IOS_DIST_P12_PASSWORD` | Password of that `.p12` |

Do **not** mint a second distribution certificate for Block Drop; reuse the
existing `.p12` secrets. See `apps/sudoku/tool/testflight/README.md` if you
ever need to recreate that cert.
