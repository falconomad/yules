# Yules

A cycle app for couples. She enters one date and Pip acts out the mood of every day. He joins with her secret code and gets a few small ideas a day from Bo. He can only look, and he only learns what she says herself.

| Folder | What it is |
|---|---|
| `web/` | The screens and the characters. Both apps use this same folder. |
| `ios/` | iPhone app and widget. Open `ios/Yules.xcodeproj` in Xcode. |
| `app/` | Android app and widget. Open this whole folder in Android Studio. |
| `supabase/migrations/` | The database, step by step. Everything up to `reliable_syncing` is live. The rest waits: see below. |
| `supabase/functions/tell-partner/` | Tells his phone at once when she says how she feels. An older version is live. |
| `supabase/functions/good-morning/` | Wakes his phone before his morning message, without a word. Not live yet. |
| `design/` | The approved prototype. |
| `tests/` | Checks for the database, the page and the syncing of both apps. GitHub runs them for every pull request. |

## Run it on an iPhone
1. Open `ios/Yules.xcodeproj`.
2. Choose your iPhone at the top and press Run (Cmd R).
3. If Xcode complains about signing: click the blue Yules icon, then for both targets (Yules and YulesWidgets) open Signing & Capabilities and choose your team.

## Run it on Android
1. In Android Studio choose Open and pick this folder.
2. Wait until it has finished syncing, choose the phone and press Run.

## Looks
- Both apps follow the phone: light or dark, letters up to twice the usual size, reduced motion, and two fingers to zoom. Every mood has an evening version of its colours, worked out in `web/engine.js`.
- After a minute without a touch nothing is drawn any more, and at once when the app is covered.
- Android needs a recent Android Studio, because the app is now built for Android 16.

## Run the checks
- `tests/db/run.sh` builds the database from the migrations in a throwaway Postgres (15 or newer) and tests it, also with 1,000 rounds of bad connection on two phones. It needs Node, and never touches the live project.
- `node --test tests/web/*.test.mjs` tests the page.
- `tests/ios/run.sh` tests the waiting list and the privacy lock of the iPhone app. It needs Swift, but no iPhone.
- `gradle :app:testDebugUnitTest :app:assembleDebug` with Gradle 8.13 tests the waiting list, the notification and the widget of the Android app, and builds it. The project has no `gradlew`.
- `cd tests/screens && npm ci && npm test` opens every page in Chrome, by day and in the evening, with normal, large and twice as large letters. It fails on weak contrast, anything cut off or too small to tap, and mistakes for screen readers. With `YULES_PICTURES=folder` it saves a picture of each.
- `npm run life` in the same folder tests quick taps, midnight and being left alone.
- `npm run taps` in the same folder taps around at random, for her and for him, over a bad connection. It fails on any error, odd words, a page without a way out, and lost entries. `node monkey.mjs 60 400` is a long round.
- `tests/phones` does the same with the real apps on simulated phones at GitHub, with an invented server. It can't run on your own machine, because it takes the live address out of the code first.
- GitHub also builds the iPhone app, but only when a pull request changes something that app uses, because Macs there are slow to get.

## How it fits together
- `web/engine.js`: characters, outfits, movements, tricks. The drawing itself is the shader in `web/index.html`.
- `web/core.js`: the rules. Cycle lengths, what a day is, and estimated moods. It knows no screen and no server, and nothing from it may reach him.
- `web/tracker.js`: calendar, diary, insights, pregnancy, reminders, settings.
- `web/screens.js`: what is on screen and what every button does.
- `web/api.js`: the only file that talks to the phone (`native`) and to Supabase (`api`).
- `ios/Yules/Bridge.swift` and `MainActivity.kt` answer `native`. `Courier` plans the notifications on both platforms.
- What she writes goes on a waiting list on her phone first, and from there to the server: `Outbox.swift` on the iPhone, `Outbox.kt` on Android, `web/outbox.js` in a browser. They do the same thing, so change all three together. Only they may renew her login.
- Every change has an ID and only holds the fields she changed. `apply_changes` in the database applies each ID once, and for each field the newest change wins. A change leaves the list only when the server has confirmed it. One that the server refuses stays visible under Settings, Syncing.
- Apps from before this still work: the database notes the time of their changes by itself.
- The daily messages live in the table `messages`. Change them there and no app update is needed.
- If Pip or Bo change their look, the pictures for widgets and notifications have to be made again (`ios/Link/Characters.xcassets`, `app/src/main/res/drawable-nodpi`).

## Letting him in
- Her code works once, for three days, and she can cancel it. The server only knows its hash and until when it is good, so the letters are kept on the phone she made it on. That phone reminds her once, on the evening before it runs out.
- While she waits she can mark what is nice for her. When he has joined she hears it once, with his name, so she notices if somebody else used the code.
- He gets one sheet the first time: what Bo does, and what he will never see.
- **See his screen** shows her what his phone shows today. Both come from `what_he_sees` in the database, so they can't differ. It doesn't count as his visit, and it never tells her whether he has looked or what he has done.

## His messages and ideas
- Every line is in `supabase/migrations/20261226030000_his_daily_experience.sql`, and the ideas for a day without news in `20261226050000_a_warmer_start.sql`, as an opening, a closing or an idea for a situation. New lines need no app update. The rules for them: suggest, never order; never explain her by her cycle; always leave room for a no; never hint that she has said nothing.
- The page, the widget and the Watch begin with the same idea (`ideasOf` in `web/screens.js`, `firstIdea` on the phones).
- The server remembers for 60 days which lines he got, so that no message comes back earlier. It chooses only from what he may see. On a day she keeps to herself he gets the same as on a day she writes nothing.
- She can mark what she likes under Settings. It decides which ideas he gets, and he never sees the list.

## The Apple Watch apps

- They come along with the iPhone app. Xcode may ask to download watchOS once. Android phones have no Watch app yet, so a Watch only works for whoever has the iPhone.
- **His:** Bo, one sentence and one small idea with "Done". If she removes him, the card goes as soon as his iPhone knows. Without the iPhone it lasts until the end of its day.
- **Hers:** "How are you?" with six faces. One tap answers, and she can take it back for ten seconds. "Period started" asks once more. Everything else stays on the phone.
- **Offline:** what she taps stays on the Watch until the iPhone has saved it. The iPhone sends it on, and each tap counts once however often it arrives.
- **Private:** the Watch has no login. The watch face shows Bo or Pip and nothing else. Signing out on the iPhone clears the Watch when the two next meet, and with it anything that was still waiting there.
- The rules are in `ios/Link` and are tested without a Watch: `tests/ios/run.sh`.

## One-tap check-in
- Each morning Pip asks "How are you today?" in a notification and in her widget. One tap on a face is the whole answer, and Yules stays closed. On an iPhone, hold the notification to see the faces.
- The answer is written down at once and held for ten seconds with an "Undo". Then the phone sends it, and tells him if she shares her mood. Without a connection it waits like everything else.
- The rule is in the three waiting lists (`tap`, `untap`, `hold`). What each phone shows is in `CheckIn.swift`, `Quick.swift` and `CheckIn.kt`.
- With "Lock Yules" on, a locked phone doesn't take answers from the notification without her face, finger or code.

## Estimated moods
- There is no fixed rule like "tired at the start". Yules counts how she felt at a similar point of earlier cycles, and newer entries count more.
- It looks back and checks whether such estimates would have been right more often than always naming her usual mood. Only then it shows any, always as a question and with the reason. Before that: "How are you today?"
- That needs at least 20 entries and usually half a year or more. With invented people who have no pattern, it wrongly saw one in up to 7 of 100. `tests/web/core.test.mjs` watches over this.

## Widgets
- iPhone: `ios/YulesWidgets/LiveCharacter.swift` explains how they move (the method of [k]Weather: clocks with special fonts work as shutters). Android: `res/drawable/move_*.xml`.
- They hold still while the phone saves power or when animations are switched off.
- His iPhone widget asks for news about every 15 minutes, less often at night, and at once when he taps Bo. Whoever hears first, widget or app, shows the message (`ios/Shared/News.swift`).
- `Eyes.xcassets` and `*_half`, `*_shut` are made from the same shader as the characters.

## Privacy
- Her dates, moods and symptoms sit behind row level security: only her login can read them.
- He has no account. His phone holds a long random key, and the database only stores its hash. `partner_view` gives him the mood and symptoms she reported for today, one finished message, and a pregnancy only if she shares it.
- Nothing worked out from her cycle may reach him, not even as an estimate. If she says nothing, his answer is the same on every day of her cycle and during a pregnancy she hasn't shared. His message is then a neutral one (mood `quiet`), chosen by the date only.
- The symptoms she shares can still hint at her cycle, for example cramps every month.
- He sees nothing before she has agreed, and then only what she picked: her mood is proposed, everything else starts switched off. In the database everything on its way to him passes through `shown_to_him`. A pause, a "no" and something she keeps back all look like a day without an entry.
- What she agreed to is kept in the table `consents`, with date and version. The texts are in `web/legal.js`. If the meaning of a text changes, change its version there too, and Yules asks her again. The texts are drafts until a specialist has reviewed them, and the address of whoever is responsible is still missing.
- His key is replaced about every 30 days, and stops working after 90 days without use. Once he is removed or leaves, sharing needs a new yes.
- Notifications on both phones only say that there is something new, until the person switches "Hide text in notifications" off. Widgets keep their words unless the person switches it on.
- Logins are in the iPhone's keychain, and in private app storage on Android. Neither is backed up.

## Turn on the morning push
His phone shows his morning message by itself. The push only makes sure that it is today's, even if he hasn't opened Yules for days. It carries no text, and everybody gets it, whatever she wrote. Do this after `his_daily_experience` is live and the keys for instant messages are in place.

1. Deploy `tell-partner` and `good-morning` with the folder `_shared`, `good-morning` without the login check: `supabase functions deploy good-morning --no-verify-jwt`.
2. Make a random secret of at least 32 letters. Add it as `MORNING_KEY` under Edge Functions, Secrets, and as `morning_key` under Database, Vault.
3. Run this in the SQL editor:

```sql
create extension if not exists pg_cron;
create extension if not exists pg_net;
select cron.schedule('good-morning', '*/15 * * * *', $$
  select net.http_post(url := 'https://zxsysxgihnlxcgnanhbu.supabase.co/functions/v1/good-morning',
    headers := jsonb_build_object('x-morning-key', (select decrypted_secret from vault.decrypted_secrets where name = 'morning_key'))) $$);
```

## Put `consent_and_sharing`, `no_estimates_on_the_server`, `his_daily_experience`, `same_moment` and `a_warmer_start` live
Do this, in this order, right before the new app is installed on her phone, not earlier. From then on he gets only neutral ideas until she has agreed in the new app, and the old app can't ask her. The new app doesn't work without the first three and `a_warmer_start`. `same_moment` fixes a rare mistake and may also go live earlier, on its own.

## Turn on the forgotten password
Yules asks for a code, but Supabase only sends a link by default.
1. Supabase, project yules, Authentication, Emails, **Reset password**. Put `Your code for Yules: {{ .Token }}` into the text and save.
2. Supabase's own email service is only for trying things out: it sends a few emails an hour, and possibly only to members of your Supabase team. Before other people use Yules, add your own email service under Authentication, SMTP settings.

## Turn on instant messages to his iPhone
Until this is done, his iPhone only looks for news when iOS allows it, which can take hours. It needs a paid Apple Developer account.
1. Xcode: blue Yules icon, target **Yules** (not the widgets), Signing & Capabilities, **+ Capability**, **Push Notifications**. Run the app on his iPhone and open it once.
2. developer.apple.com, Certificates, Identifiers & Profiles, Keys, **+**. Tick Apple Push Notifications service, for Sandbox & Production. Download the `.p8` file and note the Key ID. Apple lets you download it only once.
3. Supabase, project yules, Edge Functions, Secrets. Add `APNS_KEY` (everything in the `.p8` file), `APNS_KEY_ID`, and `APNS_TEAM_ID` (`DA53C65A3V`).

Never put the `.p8` file in this folder or in Git.

## Turn on instant messages to his Android phone
Until this is done, his Android phone looks for news about every 5 to 15 minutes, less often while it sleeps. It needs a free Firebase project.
1. console.firebase.google.com: **Create a project**, name it Yules. Google Analytics isn't needed, switch it off.
2. On the project's front page choose the Android symbol. Package name `com.yules.app`, then **Register app**. Download `google-services.json` and put it in the folder `app/`. Skip the remaining steps, they are already in the code.
3. In Firebase: the gear, **Project settings**, **Service accounts**, **Generate new private key**. A second JSON file is downloaded.
4. Supabase, project yules, Edge Functions, Secrets. Add `FCM_SERVICE_ACCOUNT` with everything in that second file. Then delete the file from your computer.
5. Build the app again, install it on his phone and open it once.

Git ignores both files. The second one is a real key: never put it in this folder or in a chat. His phone gets its Firebase address only after he has joined, and gives it up when he leaves. Her phone never gets one. What travels through Google is the same as through Apple: only that there is something new, or the message itself once he has switched "Hide text in notifications" off.

## Not built yet
- Other languages, and pill packs with a pause week.
- Subscriptions. First find out what couples would pay: see `STORES.md`.
