# 2048: Gem Merge → TestFlight helpers

Used by `.github/workflows/merge2048-testflight.yml`.

Shares the same five repository secrets as Sudoku, Minefield and Block Drop
(same Apple team and distribution `.p12`). The App Store provisioning
profile is named `GemMergeAppStore`. The bundle id
`com.cngproductions.merge2048` is created by the signing helpers if missing;
create the App Store Connect *app record* yourself before (or right after)
the first upload.

## Secrets

| Secret | What |
| --- | --- |
| `ASC_KEY_ID` | App Store Connect API key id (Admin) |
| `ASC_ISSUER_ID` | Issuer id for that key |
| `ASC_KEY_P8` | Full text of the `.p8` file |
| `IOS_DIST_P12_BASE64` | Base64 of the Apple Distribution `.p12` (already used by the other games) |
| `IOS_DIST_P12_PASSWORD` | Password of that `.p12` |

Do **not** mint a second distribution certificate for Gem Merge; reuse the
existing `.p12` secrets. See `apps/sudoku/tool/testflight/README.md` if you
ever need to recreate that cert.
