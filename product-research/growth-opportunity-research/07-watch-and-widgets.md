# 7. Apple Watch, widgets and other surfaces outside the app

**Read this first.** The platform research ran out of page reads. Items marked **verified** were read on Apple's or Google's developer pages on 26 December 2026. Items marked **to re-check** come from background knowledge with the page located but not read; confirm them before a build decision depends on them. Links are in [12-sources.md](12-sources.md).

## What Yules has today

| Surface | Hers | His |
|---|---|---|
| iPhone Home Screen widget (small, medium) | Six faces when she hasn't answered, then Pip, her mood, a line, undo | Bo, her shared mood or "Good morning", the first idea |
| iPhone Lock Screen (three shapes) | A still picture and the mood name | Her name and mood, if shared |
| Apple Watch app | Six faces, undo, "Period started" with a second question | Bo, a sentence, an idea, "Done" |
| Watch face | The character only, never a mood | The character only |
| Android widget | Six faces, then Pip and her mood | Bo and the first idea |
| Notifications | Morning check-in with six mood buttons; reminders | Morning message; news when she shares. No buttons. |

The animated widget character uses a clock-font technique that Apple does not document. It works today and falls back to a still picture. Treat it as fragile.

## What the platforms allow, with limits

| Capability | Since | Hard limits | Reliability for a small team | Status |
|---|---|---|---|---|
| Buttons in iPhone widgets | iOS 17 | Only buttons and switches. **Inactive on a locked phone.** A tap always reloads the widget and does not use up the refresh budget. | High for the tap; medium if it needs the network | Verified |
| Widget refresh budget | iOS 14 | Typically 40 to 70 refreshes a day, entries at least about 5 minutes apart | High for planned content, low for "now" | Verified |
| Widget refresh by push | iOS 26 | "Delivered opportunistically"; no published budget; reloads all push-enabled widgets | Medium | Verified |
| Notification buttons | long-standing | — | **High. The most reliable way to act without opening the app.** | To re-check |
| iPhone notifications on the Watch, with their buttons | long-standing | Handled by the iPhone app; no Watch code needed | High | To re-check |
| Double tap on the Watch | watchOS 11, Series 9 and Ultra 2 or later | In a notification it triggers "the first nondestructive action" | High on that hardware | Verified |
| Watch face complications | watchOS 9 | A tap opens the app; no buttons on the face; 50 updates a day from the iPhone | Medium | Verified for the limit |
| Smart Stack relevance | watchOS 26 | Hints only; nothing guarantees a widget is shown | Low to medium | Verified |
| Watch haptics | — | A fixed set; only while the app runs. A partner's tap can only arrive as a notification's own haptic. | — | To re-check |
| Live Activities | iOS 16; started by push since 17.2 | Up to 8 hours, plus 4 on the Lock Screen; a start needs an alert | High technically, wrong for all-day status | Verified |
| Controls in Control Center and on the Action button | iOS 18 | The person must add them by hand | High, low discovery | To re-check |
| Health: cycle records, wrist temperature, State of Mind | — | Permission per type; reading cannot tell "denied" from "empty" | Medium | Partly verified |
| Android widget buttons | — | Updates at most every 30 minutes by timer; push is the real-time path; some makers' battery savers interfere | High to medium | Verified |
| Android lock screen widgets | Android 16 update 1 | Depends on the maker; opening the app needs an unlock | Low to medium | Verified |
| Android "Live Updates" | Android 16 | Google's guidance: no ambient information, nothing triggered by another person | **Not suitable** | Verified |
| Wear OS | Wear OS 7 adds widgets | A new module plus syncing; phone notifications with buttons already reach the watch | Medium, moderate effort | Verified |
| Play Instant | — | **Gone since December 2025** | — | Verified |
| App Clips | — | iPhone only; a second target to maintain | Medium | Verified for size and review rules |
| Carrying a code through the install | — | Android: install referrer. iPhone: no native way; use a page, a paste button or typing | High on Android | To re-check |
| Apple Family Sharing for a purchase | — | Only members of the buyer's Apple family group; never an Android partner | **Low as the couple mechanism** | To re-check |
| One purchase for two accounts on two platforms | — | Allowed if the purchase is also sold inside the app (guideline 3.1.3(b)) | High, the usual pattern | Verified |

## Opportunities on the Watch and in widgets

### Do now (part of the top fifteen)

1. **"Done" and "Tonight" on his notification (#9).** One change reaches the iPhone, the Watch and, with a double tap, his hand, without any Watch code.
2. **A tick on his widget (#9).** The plumbing for widget buttons exists.
3. **The same idea everywhere (free fix).** Today the widget and Watch can show a different idea from the app.

### Worth doing later

4. **Her question on the Lock Screen.** The round and rectangular shapes could show "How are you?" Buttons do nothing while the phone is locked, so a tap would open the app; modest value.
5. **A large widget for him** with all three ideas. Small effort, small value.
6. **Widget refresh by push on iPhone** so his widget catches up sooner after she shares. It helps and guarantees nothing.
7. **"What would help today" on her Watch (#7), only after the phone version is proven.** A second screen after the faces, never a seventh face.
8. **A Wear OS companion.** The README says every pairing of phones must work, and Android owners have no watch app. Notifications with buttons already reach a Wear OS watch, which covers his "Done" for free once #9 exists. A full app is a new module; decide after the pilot shows how many pilot partners wear one.

### Do not build

- **Mood or idea on the watch face.** The face is glanceable by anyone. The code deliberately shows only the character; keep it.
- **A Live Activity as her status on his Lock Screen.** Eight hours, an alert at the start, and on Android the equivalent is explicitly not meant for this.
- **"Tap and the other's wrist buzzes at once."** A haptic needs a running app; only a notification can deliver it, and then it is just a notification.
- **Writing her mood into Apple Health.** It adds a permission question and a second place where her mood lives, for no clear gain. Reading her cycle from Health to skip the one date at setup saves almost nothing.

## Rules of thumb

- If it must happen now, use a notification. If it may be late, use a widget.
- Nothing about health in a push text or on a lock screen unless the person switched hidden text off. Apple's guideline 4.5.4 says push must not carry sensitive personal information.
- Anything on the Watch works without a login and waits for the iPhone. Keep it that way.
