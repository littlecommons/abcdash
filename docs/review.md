# Version 1.0: review

## Start here
- **State:** built and committed locally on `main`. Nothing is pushed, uploaded or registered with Apple.
- **Checks:** 37 logic tests pass. The iPhone Release build succeeds without signing.
- **Run it:** open `Abecedash.xcodeproj`, choose your iPhone, press Run.
- **What to try, in order:**
  1. Type the alphabet in both modes. Check that the clock feels right and the keyboard is up from the start.
  2. Open and close the leaderboard, leave the app and come back. The keyboard should return each time.
  3. Turn on Airplane Mode, set a new best, close the app, open it again. The best should still be there.
  4. After the leaderboards exist (`AppStore/setup.md`), turn Airplane Mode off and check that the time shows up.
  5. Set the text size to a large setting and check that all letters stay above the keyboard.
- **Decisions most worth your eye:** the name, no time penalty for mistakes, external keyboards don't
  count, third-party keyboards are off, and the minimum times (1.50 s and 2.50 s).

## Not verified
No iPhone Simulator is installed and the iPhone wasn't connected, so none of this has been tried on a phone:
- Typing on the real on-screen keyboard, haptics and VoiceOver.
- Game Center sign-in, sending a score, and the live leaderboard list.
- Signing. The first signed build registers the app with your Apple developer account.
- Whether typing through iPhone Mirroring is recognised as an external keyboard.

## How it was checked instead
- The same code was built as a Mac app in a temporary folder. The invisible key view had keyboard focus,
  offered no paste, ignored 26 letters sent at once, and finished a run typed one letter at a time.
- Pictures of every main state at three iPhone sizes, light and dark. Large text was imitated with fixed
  font sizes, because Mac builds ignore the iPhone's text size setting. Some are in `docs/images/`.

## Known limits
- Very large text stops growing at the first accessibility size on the game screen.
- The app is in English only.
- Times belong to the phone, not to a Game Center account. If two people share a phone, an unsent time
  goes to whoever signs in next.
- A determined cheater can still send a fake time from a modified phone. Game Center has no full defence.

## Review fixes (2026-12-27)
A reviewer that didn't write the code found these.

| Bug | Fix | Test |
| --- | --- | --- |
| If something else took the keyboard away, it never came back | The game asks for it again on a tap, on return to the app, after the leaderboard closes and when its window becomes active. Scrolling no longer hides it | Window case checked in the Mac build. The rest needs a phone |
| Try again could show one mode's times under the other | A retry is cancelled when the mode changes | Read only |
| A connection that dropped and returned during a failed send wasn't retried | The queue remembers it and tries once more | `connectionDroppingAndReturningDuringAFailedSendIsNotMissed` |
| Offline runs could say "Sending" | Offline is checked first | The same test |
| A slower run could say "Saved" when only the best is kept | Neutral wording | Pictures |
| No scene manifest in the app's settings, which newer iOS versions may need | Added, as in Xcode's own template | Seen in the built app |
| "No mistakes" showed during a run | Mistakes show only once there are any | Pictures |
| Your own leaderboard row could be missed or doubled | Matched by player, then by rank and time | Needs live Game Center |
