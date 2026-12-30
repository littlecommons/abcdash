# Version 1.0: review

## Start here
- **State:** built and committed locally on `main`. Nothing is pushed, uploaded or registered with Apple.
- **Checks:** 60 logic tests pass. The iPhone Release build succeeds without signing.
- **Run it:** open `Abcdash.xcodeproj`, choose your iPhone, press Run.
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
  font sizes, because Mac builds ignore the iPhone's text size setting. Some are in `notes/images/`.

## Known limits
- Very large text stops growing at the first accessibility size on the game screen.
- The app is in English only.
- Times belong to the phone, not to a Game Center account. If two people share a phone, a time the
  leaderboard doesn't show yet goes to whoever signs in next.
- Cheating is hard for a normal player, not impossible. See "Cheating" below.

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

## Cheating (updated 2026-12-28)
**Blocked:** paste, dictation, swipe and autocomplete, third-party keyboards, changing the phone's clock,
skipping letters, times under the minimum. External keyboards are timed but not ranked.

**Closed on the owner's request**
| Gap | What was done | Limit |
| --- | --- | --- |
| Editing the waiting time in an iPhone backup | It is signed with a Keychain key that never leaves the phone. Unsigned, edited, copied or moved times are never sent | An unsent time doesn't move to a new iPhone. The best time still shows |
| A script or tapping machine | Runs faster than 0.2 s a key are rejected when every key stays within 20 ms of a steady beat, or under 0.12 s a key when 80% of the waits match | A machine that imitates uneven human typing still passes. The limits come from simulations, not recorded players, and lean towards letting runs count |
| A keyboard the app doesn't notice | Physical key presses are now detected as well as connected keyboards | iPhone Mirroring and a real keyboard still need a try on a phone |

**Still possible:** a modified app or jailbroken phone can send any time to Game Center. Only a server of
our own would help, and even that isn't complete. App Store Connect can remove scores and block players
in the top 100 ([Apple](https://developer.apple.com/help/app-store-connect/configure-game-center/manage-scores-and-players)).

**Review fixes:** a waiting time could be overwritten while the Keychain was unreadable; the first rhythm
limits could reject steady honest players and miss machines rounded to the screen refresh; the key
lookup accepted a key planted through a backup. All fixed; the first two have tests.

## Menu, icons and iPhone Duo (2026-12-28)
| Decision | Why |
| --- | --- |
| The mode is chosen in the menu only | Owner's request. The leaderboard keeps its own switch |
| Going back to the menu cancels a run | The clock can't pause, and a run left open isn't a fair time |
| "Retro light" uses the dark icon's layer colours | The owner disliked green, orange and yellow together |
| Light and dark apply to the whole window | So the keyboard and sheets match |

**Review fixes:** two windows on an open iPhone Duo would have shared one run, so the app allows one
window; the menu jumped as the keyboard left, which could make a quick tap open the wrong mode; the play
symbol outgrew its circle at the largest text size.

**Tried on an iPhone Duo simulator (iOS 27.2):** closed and open both fit above the real keyboard.
Opening the phone in the middle of a run kept the letters, the clock and the keyboard. A run typed on the
screen keyboard counted, and the menu showed the new best.

**Not proven:** a real Duo, Split View, VoiceOver, live Game Center and typing speed on a real phone.
