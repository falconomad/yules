# 9. Technical feasibility, from the code

An engineering review read the newest code (commit `a681777`) for each opportunity. Days are for one developer and include tests on both platforms. They are estimates.

**How each is delivered:** **A** reuse as is · **B** small change · **C** new screen part · **D** new native capability on iPhone or Android · **E** database or server work · **F** a new building block.

## At a glance

| # | Opportunity | How | Server | iPhone | Android | Watch | Tests it touches | Days |
|---|---|---|---|---|---|---|---|---|
| 1 | A better quiet day | A, E | Rows in `lines` | — | — | — | `ideas_she_likes`, `quiet_days_look_the_same`, `nothing_comes_back_too_soon` | 1 |
| 2 | Bo's welcome and warmer words | C | — | shared screens | shared screens | — | `tests/screens`, random taps | 2 |
| 3 | Likes asked while she waits | B | — | shared | shared | — | `sharing.test.mjs`, screens | 1 to 1.5 |
| 4 | Pip speaks in the app | B | — | shared | shared | — | screens (text cut off at double size) | 1.5 to 2 |
| 5 | An invite that explains itself | B, E | Interval in `create_invite`; two counters | shared | shared | — | `joining_and_leaving` | 1 to 2 |
| 6 | His screen right now | E, C | One function for her login | shared | shared | — | `nothing_before_she_agrees` | 3 to 4 |
| 7 | What would help today | E, B | Large | pass the field through `Outbox.swift` | pass through `Outbox.kt` | — | three waiting lists, `changes_arrive_once`, `quiet_days…`, `nothing_before_she_agrees`, `instant_news` | 6 to 9 |
| 8 | Not for me | E, C | A column and a filter | shared | shared | — | `ideas_she_likes`, `quiet_days…` | 3 to 4 |
| 9 | Bo at the right time | B, D, E | Category in the iPhone push | category, intent, widget button | action, receiver, widget button | none needed | `tests/ios`, Android unit tests, `notifications.test.mjs`, `push.test.mjs` | 4 to 6 |
| 10 | Her year in colours | C | — | shared | shared | — | `core.test.mjs`, contrast checks | 3 to 5 |
| 11 | An invite that survives the install | F, D, E | Pending state in `redeem_invite` | paste button | install referrer, link filter | — | `joining_and_leaving`, `who_may_read_what` | 5 to 7 |
| 12 | Any couple | B, E | About 245 lines templated | strings | strings | strings | `legal.js` version, screens | 4 to 6 |
| 13 | In her words | E, C | Table, rules, merge into ideas | length limits | length limits | length limits | `quiet_days…`, `nothing_before_she_agrees`, `deleting_the_account`, export | 7 to 10 |
| 14 | A sign between Pip and Bo | E, F | New field, delayed a day | optional widget | optional widget | — | `he_sees_what_she_says` (fixed key list), `quiet_days…` | 8 to 12 |
| 15 | Supporters and a keepsake | D, E, F | Purchase check, couple entitlement | StoreKit | Play Billing | — | `he_sees_what_she_says` | 15 to 25 for a full plan |

**Cheapest first, in true order:** 1, 3, 4, 2, then the three-day code and share text from 5.

## Notes that change how to build

### 1. A better quiet day
- Confirmed in `his_daily_experience.sql`: quiet has 9 openings and 8 closings (72 pairs, enough for the 60-day rule) and no situation ideas. Of 66 ideas, 50 belong to likes (5 each) and 16 to situations (2 for each of 8).
- `his_day` already picks ideas where `situation = wanted`, so new quiet rows need no code.
- A quiet idea would take the first of the three places every day. With two rows it would repeat every other day. Add at least eight.
- Rows without a like make the check in `ideas_she_likes.test.sql` fail as written; adjust the test on purpose.
- Today's choice is already stored in `told`, so new lines begin tomorrow.

### 4. Pip speaks
- Reuse `S.week[].text` from `my_week`, `MOODS.q` in `web/engine.js`, and the existing line under the big word in `her()`.
- The line changes with her mood, so it redraws after the ten-second undo.

### 5 and 11. The invitation
- There is no web address, no page and no link handling. `Bridge.swift` cancels every navigation that is not the internal scheme; `MainActivity` blocks outside hosts; the Android manifest has no link filter. #11 is a new thing to deploy.
- `redeem_invite` accepts any name and resets every partner field, including `joined_at`.
- Put the code after the `#` in the link so that messengers' preview fetchers and server logs never receive it.
- Split #5 off: three days and a better text are half a day.

### 6. His screen right now
- Move the part of `partner_view` that builds the answer into an internal function, and call it from a new function for her login. Skip `his_owner`, which is the only writer of `last_seen`.
- `his_day` writes today's choice into `told` if he has not asked yet. That is harmless and makes both see the same day.
- Do **not** render by setting `S.him`: `plan()` would hand the phone a plan with his role and her widget would turn into Bo. Give `him()` a parameter.
- The receipt after saving already exists as `heSees()` in the diary; reuse it in the mood sheet.

### 7. What would help today
- `log_fields` cannot be changed in place and is used by both `touch_log` and `apply_changes`.
- The sign that `news_for` compares must include the need, or changing it never tells him.
- `wanted` is one key and the key of `told` is (user, day, situation). If a need's pool of text is too small for the 60-day rule, `his_day` returns no opening and `message_for_him` falls back, silently, to an old quiet message. Write enough lines first.
- **Cheapest safe shape:** the need changes only which message and ideas he gets. No new key in the answer to his phone, so his app and the fixed key list in `he_sees_what_she_says.test.sql` stay as they are.

### 8. Not for me
- Store struck line numbers on her profile and filter them in `his_day`. Warn her when fewer than five ideas remain for a like.

### 9. Bo at the right time
- His morning notifications are planned on the phone (`Courier.schedule`, `News.add`). Only today carries the idea; days one to six carry "Bo has a small idea for today. Open Yules to see it." The buttons must be absent there and whenever text is hidden.
- News on the iPhone is an alert sent by the server (`toApple` in `push.ts`), so it needs `aps.category`.
- "Done" is stored on the phone as the day and the text of the idea, on both platforms. It never reaches the server, and must not.
- **Fix first:** the plan for widget and Watch uses the first server idea (`S.him.ideas[0]`), while the page shows a tip for a shared body sign first. "Done" from the widget would tick a different idea from the one on screen.

### 10. Her year in colours
- `Core.moods` already returns whether estimates are worth showing and the number of entries. Twenty entries are necessary and not sufficient (two cycles, the back-test, five winning days), so a countdown would promise something the code is built to withhold. Show the count; do not promise.

### 12. Any couple
- Changing the meaning of a consent text changes its version in `legal.js`, and everyone is asked again. Plan for it.
- Do the sweep with keys for every string. A German version can then reuse it.

### 13. In her words
- `told.ideas` is a list of line numbers, so her own text needs a parallel path.
- `his_day` uses her likes without passing through `shown_to_him`: likes shape his ideas even while she has paused. Her free text must not do that. It has to be gated, and to keep a paused day identical to a quiet day, her lines must never appear on quiet days.
- The first idea goes onto his widget and Watch whatever "Hide text in notifications" says. Limit to 60 to 80 characters, include it in the export, remove it with the account and when he is removed.

### 14. A sign between Pip and Bo
- Her phone has no push address and her widget has no login, so anything coming *to* her appears only after she opens the app. This is one reason the direction was reversed: a wave from her to him travels the way everything already travels.
- Any new key in the answer to his phone changes a fixed list in a test. Do it on purpose.
- Anything that arrives on his side because of her action makes a quiet day differ from another quiet day. Delay it to the next morning and switch it off while she has paused.

### 15. Supporters and a keepsake
- Nothing exists: no StoreKit, no Play Billing, no purchase check. New looks for the characters would mean redrawing every widget, notification and Watch picture, which is why they are not proposed.

## Nearly free, found while reading

1. Make `plan().idea` the page's first idea (one line).
2. Partner tab: "one idea that fits it" becomes "a few small ideas"; "is watching over you" becomes "is with you".
3. His empty bubble "All quiet. Stay charming." names the day as silent; replace it.
4. Show the number of entries in the "Not enough to go on yet" card (`lessons().entries` exists).
5. The code screen shows no expiry time and no "waiting" or "joined" state.

## What would need new architecture, and is therefore not proposed now

- Trying Yules before making an account (entries would need a home before a login exists).
- A login on the Watch or in her widget.
- A push address for her phone. The README promises she never gets one.
