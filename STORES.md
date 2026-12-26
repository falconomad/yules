# Publishing Yules

Draft answers for both stores, from what the code does. Rules checked on 26 December 2026. Check them again on the day you fill in the forms.

## What is still missing
1. A name, a postal address and an email address in the privacy policy (`web/legal.js`), and a specialist's review of the texts.
2. The privacy policy and the terms on a public web page. Both stores ask for a link.
3. A web page where somebody can ask to have their account deleted, without the app. [Google requires it](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en) on top of the button in the app.
4. An Apple Developer account and a Google Play account. For a personal Google account made after 13 November 2023, [12 testers have to use the app for 14 days](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en) first. Google asks for an organization's account for ["health apps, such as medical apps"](https://support.google.com/googleplay/android-developer/answer/10788890). It doesn't say whether that includes period trackers, so ask Google before you pay for an account.
5. Two weeks on real phones and real Watches, with every pair: iPhone and iPhone, Android and Android, and both mixed pairs.

## What the app collects
The same facts for "App Privacy" (Apple) and "Data safety" (Google). The iPhone app also carries them in `ios/Link/PrivacyInfo.xcprivacy`.

| Data | Examples | Linked to the person | Why |
|---|---|---|---|
| Name, email address, user ID | Her account; only a name for him | Yes | Runs the app |
| Health | Period, moods, symptoms, pill, weight, temperature | Yes | Runs the app |
| Sensitive | Intimacy, pregnancy | Yes | Runs the app |
| Other content | Notes | Yes | Runs the app |
| Device ID | His address for instant messages | Yes | Runs the app |

- Tracking, advertising, analytics: **no**. Sold: **no**.
- Shared: only what she chooses, with the partner she invites. Supabase, Apple and Google work on our behalf.
- Encrypted on the way: **yes**. Not encrypted against the people who run the server, so don't claim that.
- Can be deleted: **yes**, in the app under Settings, "Delete my account".

## Other questions
- **Health apps declaration (Google):** [every app has to fill it in](https://support.google.com/googleplay/android-developer/answer/14738291?hl=en). Choose "Period Tracking". Don't choose "Medical Device Apps".
- **Regulated medical device (Apple):** [needed for new apps in "Health & Fitness"](https://developer.apple.com/news/?id=nyqbfz1y). Answer "No". Yules must then never be advertised for contraception or diagnosis. Let the specialist confirm this answer.
- **Age:** 16 or older. She confirms it before the first entry.
- **Android version:** [Google asks for Android 16](https://developer.android.com/google/play/requirements/target-sdk) since 31 August 2026. Done.
- **For the reviewers:** they need an account for her with a few entries, and a fresh secret code for him. The code lasts three days, so say how to make a new one.

## Crashes
There is no crash service in the app. Apple and Google collect crashes themselves from people who allow it: Xcode, Window, Organizer, and Play Console, Android vitals. An error's own words could contain an entry, so Android removes them first (`Yules.kt`).

## Finding a price
Don't build a subscription before couples have said what it is worth. Tracking and privacy stay free. Her account holds the plan and it covers him.
1. Ask 10 to 15 couples who have used Yules for two weeks what they would miss most.
2. Show each couple one price for the extras, for example €2.99 a month, €4.99 a month or €29.99 a year, and ask for a yes or no. Different couples see different prices.
3. Build it only if at least a quarter say yes at the same price. That number is a suggestion: decide it before you ask.

## In stages
1. TestFlight and Google's internal test with people you know.
2. Google Play to 10, then 50, then 100 percent. Apple's phased release over seven days.
3. Stop if crashes rise or anyone sees something that wasn't shared with them.
