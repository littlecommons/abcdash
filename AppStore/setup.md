# App Store Connect setup

Only the account owner can do these steps. The game works without them, but the leaderboard stays
empty until step 3 is done.

## 1. Create the app
App Store Connect → Apps → + → New App.

| Field | Value |
| --- | --- |
| Platform | iOS |
| Name | abcdash |
| Bundle ID | `com.matiasmoran.abcdash` |
| SKU | `abcdash` |

If the bundle ID isn't in the list, open the project in Xcode once with your account signed in and
run it on your iPhone. Xcode registers it, with Game Center turned on.

## 2. Turn off Mac and Vision Pro
In Pricing and Availability, turn off the Mac (Apple silicon) and Apple Vision Pro versions. The game
doesn't count external keyboards, so on a Mac no run would ever count.

## 3. Create the two leaderboards
Open the app → Game Center → Add Leaderboard → Classic Leaderboard. Do this twice. Copy the IDs
exactly, because they can't be edited later.

| Field | Leaderboard 1 | Leaderboard 2 |
| --- | --- | --- |
| Reference name | No spaces | Spaces |
| Leaderboard ID | `alphabet.best.nospaces` | `alphabet.best.spaces` |
| Score format | Elapsed Time, to the hundredth of a second | the same |
| Score submission type | Best Score | Best Score |
| Sort order | Low to High | Low to High |
| Score range | `150` to `60000` | `250` to `60000` |
| English display name | No spaces | Spaces |
| Image (optional) | `leaderboard-no-spaces.png` | `leaderboard-spaces.png` |

The score range is in hundredths of a second (1.50 s and 2.50 s up to 10 minutes). Check the preview
under the fields: it should read as those times. Apple deletes scores outside the range.

## 4. Add the leaderboards to the version
On the version page, turn on Game Center and add both leaderboards, so they are reviewed together
with the app. Players only see them once Apple approves them. Before that, test builds show a
prerelease leaderboard.

## 5. Still missing for a release
Screenshots, description, keywords, privacy answers and age rating.

The support and privacy pages are written (`docs/support.html` and `docs/privacy.html`) but not online yet.
Once the website is published, use their addresses for the support URL and the privacy policy URL.
