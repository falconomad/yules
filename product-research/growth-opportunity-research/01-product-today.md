# 1. The product today, from the code

Everything here was read in the code of the newest version (pull requests 4 to 11). File names point to where each fact lives. Several of these parts are written but not yet live or tested on real phones.

## Her side

| Step or screen | What happens | Where |
|---|---|---|
| First run | Welcome, then name, email and password, then two consent switches, then one date ("When did your last period start?"). Three typed fields, two switches, about four taps to reach home. A first mood needs three more taps. | `web/screens.js` (`draw`) |
| Home | Pip, the word of the day (her mood, an estimate with a question mark, or "Day N"), one line under it, days to go, a curve she can drag. | `web/screens.js` (`her`), `web/engine.js` |
| Mood | Six moods: Happy, Buzzing, Mellow, Tender, Grumpy, Tired. "Flirty" is a body sign. A live line says what he will see. She can take a mood back. | `web/screens.js` (`feel`), `web/tracker.js` (`heSees`) |
| One tap | The morning notification, the widget and the Watch take a mood with one tap and ten seconds to undo. | `CheckIn.swift`, `Quick.swift`, `CheckIn.kt` |
| Diary | 14 body signs, flow, intimacy, discharge, pill, weight, temperature, a note. | `web/tracker.js` (`diary`) |
| Insights | Cycle and period length, last 8 cycles, top 5 moods and body signs over 90 days, weight and temperature lines. No pattern by cycle day. | `web/tracker.js` (`insights`) |
| Estimated moods | Only after at least 20 entries over finished cycles and a back-test, usually half a year or more. Always a question, never sent anywhere. | `web/core.js` |
| Pregnancy | Week, size, days to go, six care tips. Sharing it is off by default. | `web/tracker.js` (`baby`) |
| Reminders | Morning check-in, period coming, "has it started?", PMS, fertile days, pill. All planned on the phone. | `web/screens.js` (`plan`) |
| Sharing | Mood is proposed, each body sign and the pregnancy is its own switch, plus "Pause sharing". | `web/tracker.js` (`choices`) |
| What I like | Ten switches (hot drinks, quiet time, walks, time for myself, food, hugs, help at home, kind words, films, surprises). They decide his ideas. He never sees the list. | `web/tracker.js` (`LIKES`), under Settings |

## His side

| Step or screen | What happens | Where |
|---|---|---|
| Joining | "I have a secret code", his name and the code, "Let me in". He lands on his home at once. No account. No explanation. | `web/screens.js` (`open`) |
| Home | Her name and mood if she shared it, Bo, one message in a bubble, a card "A small idea" with up to three ideas and "Another one". No history, no tabs. | `web/screens.js` (`him`) |
| Message | An opening and a closing from the table `lines`, chosen for the situation: flirty, her shared mood, expecting, or quiet. No pair returns within 60 days. | `his_daily_experience.sql` (`his_day`) |
| Ideas | At most one for the situation, the rest from her likes (from all likes if she marked none). | same |
| Done | Hold the button: confetti, Bo's trick, "Done. Lovely." | `web/screens.js` (`finish`, `cheer`) |
| Quiet day | If she writes nothing, has paused, or has said no, his answer is the same on every day of her cycle. | `shown_to_him`, `tests/db/quiet_days_look_the_same.test.sql` |

## Outside the app

- **iPhone widget** (one kind, small and medium, plus three Lock Screen shapes). Hers asks "How are you today?" with six faces when she hasn't answered. His shows Bo, her mood if shared, and the first idea. A tap on the character makes it move. `ios/YulesWidgets/`
- **Apple Watch.** His: Bo, one sentence, one idea, "Done". Hers: six faces, undo, "Period started". The watch face shows only the character, never a mood. No login on the Watch. `ios/YulesWatch/`, `ios/Link/`
- **Android widget** with six faces for her. No Wear OS app. `MoodWidget.kt`
- **Notifications.** Hers: morning check-in with six mood actions, reminders. His: a morning message and instant news when she shares a mood. His notifications have no buttons. Text is hidden by default on both phones.

## What does not exist

| Missing | Why it matters |
|---|---|
| **Any way from him to her.** His only writes to the server are joining, renewing his key, his push address and leaving. | She can see only "His phone last asked for news today". |
| **Any trace of "Done".** It is stored on his phone only and is gone the next day. Nothing reaches the server. | The most engaged thing he does leaves no mark anywhere. |
| **Any way for her to say "not that".** | Ideas she dislikes keep coming. |
| **Streaks, milestones, recaps, anniversaries.** | Deliberately absent; `partners.joined_at` exists but is never shown. |
| **Any counting or analytics.** | Nothing can be measured today, not even how many invitations are used. |
| **Links into the app.** No web page, no link handling, navigation to anything outside is blocked. | An invitation can only be a typed code. |
| **Subscriptions, other languages, HealthKit, Siri shortcuts, Live Activities.** | None is built. All text is English and written into the code. |

## Underused, unfinished or awkward

These are the cheapest openings. Each was checked in the code.

1. **The quiet day has no ideas of its own.** There are 9 openings and 8 closings for it, but all three ideas come from her likes. Each like has five ideas. With one like marked, he gets the same five in turn. (`lines` in `his_daily_experience.sql`: 66 ideas in total, 50 by like and 2 for each of 8 situations.)
2. **"What I like" is hidden.** It sits in Settings and only appears once a partner has joined and she has agreed to share. It is never asked for, although it decides most of what he gets.
3. **Pip's own lines are not shown in the app.** Her line of the day is fetched for 14 days but only used in the notification and widget. The quips in `MOODS[*].q` ("Main character week.") are never shown anywhere.
4. **The widget and Watch can show a different idea from the app.** The plan handed to the phone uses the first server idea, while the page shows a tip for a shared body sign first.
5. **Words that work against the promise.** Her Partner tab says "{him} is watching over you". His empty bubble says "All quiet. Stay charming.", which names the day as silent. The Partner tab says he gets "one idea that fits it"; he gets up to three.
6. **Her joining moment is silent.** Her screen redraws within 20 seconds. No sign, no welcome.
7. **Insights collect more than they show.** Flow, intimacy, discharge and pill appear in no insight. The "Mood and cycle" card is fixed text and does not say how many entries she has.
8. **Bo only mirrors her mood.** He has no state of his own, and nothing changes with time of day or season.
9. **"Cheeky messages"** has a prominent switch on the Partner tab but now changes only seven closing lines.
10. **His pause looks like a quiet day** to him. That is by design and must stay so. Any new feature has to respect it.

## The rules any new feature must keep

The database tests pin these, and each opportunity in this report was checked against them.

- He gets the same answer on every day of her cycle when she says nothing (`quiet_days_look_the_same`).
- No consent, a "no", a pause and something kept back all look like a silent day (`nothing_before_she_agrees`).
- An unshared pregnancy changes nothing for him (`a_secret_pregnancy_stays_secret`).
- The server estimates nothing (`the_server_estimates_nothing`).
- The exact list of things his phone receives is fixed (`he_sees_what_she_says`), and so is the list of functions a phone without a login may call (`who_may_read_what`).
- Her phone never gets a push address. Only his does.
