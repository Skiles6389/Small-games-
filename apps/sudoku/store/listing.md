# Sudoku: App Store listing (draft)

Everything App Store Connect asks for when the app is created and sent for
review, ready to paste. Nothing here is built into the app: it can all be
changed in App Store Connect without a new build.

The step-by-step list of what to do, and in what order, is in the main
README under "Sudoku: getting it into the App Store".

## Identity

| Field | Value |
| --- | --- |
| Platform | iOS |
| Bundle ID | `com.cngproductions.sudoku` |
| SKU (any private label) | `cng-sudoku-ios` |
| Primary language | English (U.S.) |
| Version | 1.0.0 |
| Seller (set by the Apple Developer account) | Chris Skiles |
| Copyright | `2026 Chris Skiles` |
| Privacy Policy URL | https://skiles6389.github.io/Small-games-/sudoku/privacy/ |
| Support URL | https://skiles6389.github.io/Small-games-/sudoku/support/ |
| Marketing URL (optional) | https://skiles6389.github.io/Small-games-/sudoku/ |
| Name under the icon on the phone | Sudoku |

The seller and the copyright are Chris's own name while the Apple Developer
account is an individual one. If the account becomes a company's, Apple
changes the seller; change the copyright here and `sellerName` in
`lib/store_config.dart` to match.

## Name

The name on the App Store (30 letters at most). The game's own look is a
rainy day, so the name says so. These three were free when checked:

1. `Rainy Day Sudoku: Calm Daily`
2. `Rainfall Sudoku: Calm Daily`
3. `Raindrop Sudoku: Calm Daily`

The first is the recommendation: it is the plainest, it is what people
would type, and the game's own line under its name is "Numbers for a rainy
day". The third matches the raindrop on the icon.

How they were checked: Apple's public search (the iTunes Search API) on
December 8, 2026, in the US, UK, German, Japanese and Australian stores,
looking for any app whose name has "Sudoku" in it together with "Rainy",
"Rain", "Rainfall" or "Raindrop". There is none. ("Cozy Sudoku" is taken
several times over, which is why none of the three leans on "cozy".) That
is not a guarantee: a name can be reserved by someone who has not released
an app yet. App Store Connect says so at once when the app is created
("The app name you entered is already being used"); if it does, take the
next one.

If a name without rain is ever wanted, the three from before the rainy
look were free on the same day: `Midnight Sudoku: Calm Daily`, `Nightfall
Sudoku: Calm Daily` and `CnG Sudoku: Calm Daily Puzzle`.

**The name under the icon** stays "Sudoku". The one rainy name short enough
to try there is "Rainy Sudoku": twelve letters, which is about where an
iPhone starts cutting names off ("Rainy Sudo…"). It has not been tried on a
phone. To try it, change `displayName` in `lib/store_config.dart`, run the
tool named there, and look at the icon in a TestFlight build.

Once a name is chosen, put it in `lib/store_config.dart` as `publicName`
(the privacy and support pages use it) and run the tool named there.

## Text

**Subtitle** (30 letters at most; shown under the name)

```
Soft rain, notes, daily streak
```

**Promotional text** (170 letters at most; can be changed at any time
without review)

```
Sudoku for a rainy day: rain on the window, soft rain to listen to, four levels, smart notes, a hint when you're stuck and a daily streak to keep going. Works offline.
```

**Description** (4000 letters at most)

```
A calm Sudoku for a rainy day. Rain runs down the window behind the puzzle, soft rain plays while you think, and the numbers stay clear and easy on the eyes.

Every puzzle has exactly one solution and can be solved by reasoning. Pick a level, or take the daily puzzle and keep a streak going.

PLAY
• Four levels: Easy, Medium, Hard and Expert
• Notes for pencilling in maybe-numbers, and Auto notes to fill them in for you
• Smart notes: placing a number tidies the notes around it
• Undo and erase
• Matching numbers, and the row, column and box you are in, light up
• Repeated numbers are marked, so slips are easy to spot
• A hint when you are stuck
• An optional three-mistake challenge, with one extra life per puzzle

EVERY DAY
• One daily puzzle, the same for everyone
• A streak that grows with every day you solve it
• Streak rewards: free hints, streak freezes that cover a missed day, new color themes and badges
• A calendar of the days you solved

MADE TO BE CALM
• A rainy-day look in soft blue-grey: drops on the glass and fine rain behind the board, never over the numbers
• Soft rain to listen to, quiet by design, with its own switch. It plays under your own music and stays silent when your iPhone is on silent
• Four more gentle color themes: Midnight, Forest, Dusk and Ember
• Reduce Motion stops the rain, in the game or in your iPhone's settings
• Soft sound effects and light vibration, each with its own switch
• Larger text for numbers and notes
• Your puzzle is saved as you play, so you can stop at any time
• Statistics for every level: games played and won, best and average times

GOOD TO KNOW
• Works offline. Every puzzle is made on your phone.
• No account and no sign-in.
• Free with ads: a small banner, an occasional full-screen ad between games, and short videos you can choose to watch for a hint or an extra life.
• Remove Ads is a one-time purchase, not a subscription. It removes every ad and makes hints and the extra life free.
```

**Keywords** (100 letters at most, commas and no spaces; words already in
the name or subtitle are left out, because Apple searches those anyway)

```
puzzle,number,logic,brain,classic,relaxing,offline,easy,medium,hard,expert,hints,zen,cozy,sleep,9x9
```

**What's New in This Version** (for 1.0.0)

```
The first version.
```

## Category

| Field | Value |
| --- | --- |
| Primary category | Games |
| Games sub-categories | Puzzle, then Board |
| Secondary category (optional) | none |

## Price

Free. Available in all countries and regions.

## In-app purchase

Create this under the app's *Monetization → In-App Purchases* before
sending the app for review, and send it for review together with version
1.0.0 (a first in-app purchase has to go with a new app version).

| Field | Value |
| --- | --- |
| Type | Non-Consumable |
| Reference name | Remove Ads |
| Product ID | `com.cngproductions.sudoku.removeads` |
| Price | $2.99 (USD), or whatever Chris prefers |
| Display name (30 letters at most) | Remove Ads |
| Description (45 letters at most) | No ads, and free hints and extra lives. |
| Family Sharing | on (optional; it cannot be switched off again later) |
| Review screenshot | a screenshot of the game's Settings screen, taken on the phone from the TestFlight build, showing "Remove ads" with its price |
| Review notes | Settings → Ads → Remove ads. "Restore purchases" is directly under it. |

Until this product exists and Apple has approved it, the button in the game
says "This purchase isn't available right now" and nothing else happens.

## Age rating

Answers to Apple's questionnaire. Apple works out the rating from them
(expected: 4+).

| Question | Answer |
| --- | --- |
| Parental controls | No |
| Age assurance | No |
| Unrestricted web access | No (the privacy and support links open in Safari, outside the app) |
| User-generated content | No |
| Messaging and chat | No |
| Advertising | Yes |
| Profanity or crude humor | None |
| Horror or fear themes | None |
| Alcohol, tobacco or drug use or references | None |
| Medical or treatment information | None |
| Health or wellness topics | None |
| Mature or suggestive themes | None |
| Sexual content or nudity | None |
| Graphic sexual content and nudity | None |
| Cartoon or fantasy violence | None |
| Realistic violence | None |
| Prolonged graphic or sadistic realistic violence | None |
| Guns or other weapons | None |
| Simulated gambling | None |
| Contests | None |
| Gambling | No |
| Loot boxes | No |
| Made for Kids | No (do not tick it: apps in the Kids category may not show these ads) |

In AdMob, leave the app's *maximum ad content rating* at G (or set it there),
so the ads suit the rating.

## App Privacy ("nutrition label")

The game itself collects nothing. Everything below is collected by Google's
ad software (AdMob), and follows Google's own list for it:
<https://developers.google.com/admob/ios/privacy/data-disclosure>. Check
that page while filling the form in, in case Google has changed it.

**Do you or your third-party partners collect data from this app?** Yes.

| Data type | Collected | Used for | Linked to the user's identity | Used for tracking |
| --- | --- | --- | --- | --- |
| Location → Coarse Location (worked out from the IP address) | Yes | Third-Party Advertising, Analytics | Yes | Yes |
| Identifiers → Device ID (advertising identifier and similar) | Yes | Third-Party Advertising, Analytics | Yes | Yes |
| Usage Data → Product Interaction (app opened, taps, videos watched) | Yes | Third-Party Advertising, Analytics | Yes | Yes |
| Usage Data → Advertising Data (which ads were seen) | Yes | Third-Party Advertising, Analytics | Yes | Yes |
| Diagnostics → Crash Data (of the ad software, not tied to a person) | Yes | Third-Party Advertising, Analytics | No | No |
| Diagnostics → Performance Data (launch time, hangs, energy use) | Yes | Third-Party Advertising, Analytics | Yes | Yes |

Where Apple's form offers "Developer's Advertising or Marketing", "Product
Personalization", "App Functionality" or "Other Purposes" for these, leave
them unticked: the game itself uses none of this data.

Everything else: **not collected**. In particular Contact Info, Health and
Fitness, Financial Info, Precise Location, Sensitive Info, Contacts, User
Content, Browsing History, Search History and Purchases. (Apple handles the
"Remove Ads" payment; the game keeps no record of purchases beyond a note
on the phone that ads are removed.)

"Used for tracking: Yes" is why the game shows Apple's "Allow tracking?"
question. Players who say no get ads that are not personalized.

## App Review information

| Field | Value |
| --- | --- |
| Sign-in required | No |
| Contact | Chris Skiles, with a phone number and email address Apple can reach |

Notes for the reviewer:

```
Sudoku needs no account and works offline.

Ads (Google AdMob): a banner on the game screen, a full-screen ad after every third finished game, and optional rewarded videos for a hint or an extra life. In the EEA/UK the Google consent form comes first; Apple's tracking prompt follows it. The game works the same whatever is answered.

In-app purchase: Settings > Ads > Remove ads (non-consumable). "Restore purchases" is directly below it.

Sound: the game plays a quiet rain sound in the background from the start. Settings > Feedback > Rain sound switches it off. It mixes with other audio (it never stops the player's music) and follows the silent switch.

The privacy policy is linked in Settings > About.
```

## Screenshots

Twelve ready-made pictures, six for each size Apple asks for:

| Display | Size | Files |
| --- | --- | --- |
| 6.9" (iPhone 16 Pro Max and later) | 1320 × 2868 | `sudoku-store-6.9-1.png` … `-6.png` |
| 6.5" (iPhone 11 Pro Max to 14 Plus) | 1284 × 2778 | `sudoku-store-6.5-1.png` … `-6.png` |

In order: the game in its rainy look, the daily puzzle and streak, hints,
streak rewards, another color theme (Dusk), and a solved puzzle. They are
made by
`tool/store_screenshots/` from the web build of the game, with ads removed,
so no advertising appears in them.

The app is for iPhone only, so no iPad screenshots are needed.
