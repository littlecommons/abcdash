# abcdash

An iPhone game about how fast you can type the alphabet. Two modes: without spaces (`abc…`) and with
a space between letters (`a b c …`). It works fully offline and ranks times on Game Center.

The name is written in lowercase: **abcdash** (owner, 2026-12-27). See "Changing the name" below.

- Rules and design: [notes/design-spec.md](notes/design-spec.md)
- Decisions, checks and known limits: [notes/review.md](notes/review.md)
- App Store Connect steps: [AppStore/setup.md](AppStore/setup.md)

## Run it on your iPhone
1. Open `Abcdash.xcodeproj` in Xcode.
2. Connect the iPhone, choose it as the run destination and press Run.

## Layout
| Path | Purpose |
| --- | --- |
| `Core/` | The rules, timing, personal bests, run history, stats and send queue, with tests. No interface or network code. |
| `App/` | The screens, the keyboard input and Game Center (`GameCenter.swift` only). |
| `docs/` | The website: home, privacy policy and support. Plain HTML that works from any folder or host. |
| `notes/` | Design rules, decisions and known limits. |
| `App/Snapshots.swift` | Debug builds only. Saves pictures of each state. |
| `generate_project.py` | Rebuilds the Xcode project. Run it after adding a file or changing a build setting. |
| `tools/make_icon.swift` | Draws the app icon and the leaderboard images. |

## Checks
```sh
swift test --package-path Core
```
```sh
xcodebuild -project Abcdash.xcodeproj -scheme Abcdash -destination 'generic/platform=iOS' -derivedDataPath "$TMPDIR/abcdash" CODE_SIGNING_ALLOWED=NO build
```

## Changing the name
- The name under the icon: `INFOPLIST_KEY_CFBundleDisplayName` in `generate_project.py`, then run it.
- The bundle ID (`com.matiasmoran.abcdash`) can change until the app is registered in App Store Connect.
- The leaderboard IDs don't contain the name, so they can stay as they are.

There are no third-party dependencies, accounts, ads or analytics.

## License
The code is under the [MIT license](LICENSE). You can use, change and share it, including in paid apps.

The name "abcdash", the app icons, the other apps' logos, the little commons bird and the leaderboard
images are not included, and neither are the icon designs drawn by `tools/make_icon.swift`. If you
publish your own version, give it another name and icon.
