# abcdash: design spec

Status: built from the owner's request plus the defaults below. The owner has not
reviewed the defaults yet. They are listed in section 9 and are easy to change.

## 1. What was asked
"Build an app where it's about how fast you can type the alphabet. Two modes, space
after every letter and without spaces. Make sure it works offline but also make a
global leaderboard."

## 2. Intent
The main menu shows both modes with their best times (owner's request, 2026-12-28; before that the
app opened straight into the game). Tap one and the keyboard is up. Type A and the clock starts,
type Z and it stops. A back arrow returns to the menu. There is no swipe back, because a thumb typing
near the edge could trigger it.

A cold launch opens with the little commons intro, about two seconds, the same in all little commons apps
(owner's request, 2026-12-28). A tap skips it, and it doesn't play when coming back to the app. Game Center
and the keyboard wait until it has gone. `App/LittleCommonsIntro.swift` is a shared file, so don't change it
only here.

## 3. Rules of a run
| Question | Rule |
| --- | --- |
| Clock starts | On the first correct A. Anything typed before it is ignored. |
| Clock stops | On Z, in both modes. |
| Spaced mode | One space between letters (a b c … z). No space is needed after Z. |
| Wrong key | It doesn't count as progress. The clock keeps running until the right key. Mistakes are shown but add no extra penalty. |
| Delete key | Does nothing. There is nothing to delete, because wrong keys are never entered. |
| Capitals | A and a are the same. |
| Paste, dictation, swipe typing, autocorrect | One key press may enter one character only. Longer text is treated as a wrong key. The game has no text field to paste into. |
| Other keyboards | Third-party keyboard apps are turned off inside the game. Runs with an external keyboard are timed but not saved or ranked. |
| Leaving the app mid-run | The run is cancelled. |
| Starting over mid-run | A "start over" button just above the keyboard, where "go again" appears later. A tap within 0.25 s of a key press is ignored, because it is a thumb that missed its key. |
| Clock | Monotonic (`ContinuousClock`). Changing the phone's time has no effect. |
| Precision | Hundredths of a second, rounded down. The app and the leaderboard show the same number. |
| Impossible times | Under 1.50 s (no spaces) or 2.50 s (spaces) is rejected. So is anything over 10 minutes, and fast typing that is as even as a machine. |

## 4. Offline and leaderboard
- The game, timing and personal bests never touch the network.
- Leaderboards use Game Center, one per mode, lowest time first.
- Every counted run goes into a small queue on the phone that keeps one time per mode: the best one the
  leaderboard doesn't show yet. An entry leaves the queue only when the leaderboard shows the player that
  time or a faster one. Until then it is sent again whenever the queue is tried, which is harmless.
- Being accepted isn't enough, because Game Center can accept a time to deliver later. A VPN can block it
  while the phone counts as online. The app says "sent" once a time is accepted (owner's request, 2026-12-29).
- The queue is tried after a run, on sign-in, when the connection returns, and when the
  app comes back to the foreground.
- Apple says Game Center handles offline submission itself and asks games not to submit
  at startup. Our queue exists for what the docs don't cover: a player who hasn't signed
  in yet, a submission that returns an error, or one that was accepted but never arrived.
  With nothing in the queue, nothing is submitted at startup.
  ([Apple's guidance](https://developer.apple.com/documentation/gamekit/creating-engaging-challenges-from-leaderboards))
- The Game Center sign-in screen never appears by itself. It opens from the leaderboard.

### Stats (owner's request, 2026-12-28)
- Every counted run is added to a file on the phone (`runs.jsonl`): date, time, wait and wrong keys per
  letter. It is never sent anywhere. Runs from before this feature aren't in it.
- A letter's time is the wait since the letter before it, so A has none. In spaces mode it includes the space.
- Letters use the middle value of the last 20 runs, so one pause doesn't make a letter look slow. They
  appear after 5 runs.
- Shading compares each letter with the player's own usual letter: from 1.2, 1.5 and 2 times as slow. The
  time is always written under the letter, so shading is never the only sign.
- The trend shows the last 50 runs. A run over 1.5 times the usual time goes off the top of the chart.

## 5. Where each fact lives
| Question | Place |
| --- | --- |
| What do I type next? | The highlighted key in the letter grid |
| How long has it been? | The big timer |
| What is my best? | The line under the timer |
| Was that a record? Where was I slow? | The same line, plus the marked letters, after a run |
| Did my score go up? | One quiet line after a run |
| How do I compare? | The leaderboard sheet |
| Am I getting faster? Which letters slow me down? | The stats sheet, from the menu |
| Which mode? | The main menu |
| Which look, which app icon? | Settings, under the leaderboard in the menu |

## 6. Patterns taken from Mobbin
| App | What we take |
| --- | --- |
| [Open](https://mobbin.com/screens/601c3d9a-fd19-4024-a4c0-cfd776045d00) | One large timer with nothing competing with it |
| [DoorDash trivia](https://mobbin.com/screens/37a2ab09-6fb8-4c42-b692-4a4917888b4e) | Progress shown as a row of steps that fill in |
| [BitePal](https://mobbin.com/screens/b72074d3-9a06-4b05-91ed-0c8d5b354b46) | The result is the time itself, large, with small facts under it |

## 7. Look
- The alphabet is the picture: 26 letters in a 7-column grid. Untyped letters are faint,
  typed ones turn solid, and the next one sits on an orange key.
- After a run, the three slowest letters are marked, so the grid shows where time went.
- Rounded system font, fixed-width digits, one accent colour. Light mode is a pastel beige with warm brown
  text (owner's request); dark mode is near-black. The accent is the icon's chili red, darker in light
  mode so small text stays readable on beige.
- Auto, light or dark, chosen in settings. Auto follows the iPhone. Text follows the phone's text size (capped at the first accessibility size on the game screen, so the letters stay above the keyboard). Marks never rely on colour alone.
- All of the app's own visible text is lowercase, including sentences and single letters (owner's request,
  2026-12-28). Write the strings that way, not with a modifier, because players' names must keep their own
  capitals. Other companies' names keep theirs too (Game Center, iPhone, the Settings app, GitHub), and so does text only
  VoiceOver reads.
- Motion: a small shake on a wrong key (off with Reduce Motion). Light haptics on a
  mistake and at the finish.

### App icon
The owner chose the retro letters with a typing cursor, in light. Five more can be picked in the app:
cursor dark, retro dark, retro light, sliced dark and sliced light. None changes with light or dark mode
(owner's request, 2026-12-28). All are drawn by `tools/make_icon.swift`, so change them there.

### Screen sizes
Only the free space decides the layout, never the kind of iPhone.
| Layout | Used when |
| --- | --- |
| Regular | Everything fits above the keyboard |
| Compact: the best time beside a smaller timer, shorter letter rows | It doesn't, such as on the smallest iPhones or a closed iPhone Duo |
| Wide: timer and buttons left, letters right, the gap over the fold | At least 700 points wide, such as an open iPhone Duo |

## 8. States
| State | What shows |
| --- | --- |
| Menu | Both modes with their best times, then leaderboard, stats and settings as a row of icons, and the little commons bird with "by little commons" at the bottom (owner's requests, 2026-12-28) |
| Stats | Best, average of the last 10, number of runs, letters, trend |
| Stats with no runs / under 5 runs / 1 run | What is missing and how many runs it takes |
| Settings | auto/light/dark, the six app icons on their own screen, "also by little commons" (the other apps with their logos, built into the app and linked to their web pages, never to the App Store) with a link to the website below it, and contact (hello@littlecommons.org, with the subject "abcdash"), source code and privacy policy as a row of icons at the bottom (owner's requests, 2026-12-28) |
| Ready | "type a to start" and the best time, if there is one |
| Running | Timer, start over, and mistakes once there are any |
| Finished | Final time, new best or the gap to it, slowest letters, sending status, go again |
| Leaderboard loading / empty / offline / signed out / failed | One plain sentence and one action where an action helps |

## 9. Defaults chosen for the owner
| # | Decision | Why |
| --- | --- | --- |
| D1 | iPhone app, iOS 18 or later | The other projects are iPhone apps |
| D2 | Game Center | No server, no accounts, no cost |
| D3 | Name "abcdash", lowercase (owner's choice; was "Abecedash") | No app with this name in US, UK, Spain or Mexico App Store search on 2026-12-27. "Alphadash" is taken |
| D4 | No time penalty for mistakes | The lost time is already the penalty, and it is one less rule to explain |
| D5 | External keyboards don't count | They are much faster than thumbs, so rankings would be unfair |
| D6 | Third-party keyboards off | They can add keys that type a whole alphabet |
| D7 | All-time leaderboards | Simple. A weekly one can be added later |
| D8 | Stats per mode, no all-time average | The modes aren't comparable, and an all-time average barely moves after many runs |

## 10. Out of scope
Sounds, sharing, streaks, daily and weekly stats, achievements, iPad layout, other alphabets and translations.
