# 6. Growth, retention and money

Yules is not in the stores yet and nothing is measured. Everything about behaviour in this file is a hypothesis, marked as such. Benchmarks from other apps are cited with their source; they describe other products, not Yules.

## Growth

### Why would someone tell another couple about Yules?

**Today, honestly: they mostly would not.** The product is private by design, his help is invisible, and nothing memorable happens that can be retold. What exists is a sentence she might say to a friend: "It's the one where he can't see my calendar."

That sentence is a recommendation built on trust. Two opportunities make it stronger:

- **#6 His screen right now** gives her something to *show*: "Look, this is all he sees."
- **#13 In her words** gives the couple something to *tell*: "He came home with the right one because of something I wrote in March."

The path of a recommendation is therefore woman to woman, not couple to couple. One study found that 39% of women were "not at all likely" to install a period app suggested by a romantic partner. So acquisition starts with her, and he arrives by invitation.

### The funnel, and where it probably leaks

```mermaid
flowchart LR
    A[She installs] --> B[Account and consent]
    B --> C[First entry]
    C --> D[She sends a code]
    D --> E[He joins]
    E --> F[His second week]
    F --> G[Couple still active in week 4]
    D -. probably the largest leak .-> X1[Bare code, 24 hours, no explanation]
    F -. second leak .-> X2[Most of his days are quiet days]
    C -. third leak .-> X3[Day N and little else for months]
```

All three leaks are guesses from reading the product. The fixes are #5 and #11 for the first, #1 and #2 for the second, #4 and #10 for the third.

The invitation is activation, not virality: every woman brings at most one partner. Nothing in a couples app spreads by itself from couple to couple. That has to come from being worth mentioning.

### Mechanisms that fit

| Mechanism | Evidence | Fit for Yules |
|---|---|---|
| **A promise that can be checked** | Stardust rose to the top of the App Store on a privacy claim in June 2022 and was examined by the press within days; the claim did not hold. (Reported.) | Strong, because Yules' claim holds. Publish a page that links each promise to the test that guards it. The repository is public; closed competitors cannot match this. |
| **A maker's story** | Locket's rise in January 2022 is widely told as a gift for the founder's girlfriend that spread on TikTok. (Reported, not read.) | "I built it for us" is true and tellable. |
| **The German market** | Stiftung Warentest tested 21 cycle apps in October 2023: none was rated good, 11 failed. Weak password rules and poor answers to data requests were named. (Verified.) | A German developer with no trackers, a proper answer to data requests and German text has a real story for the German press. Needs the German version. |
| **Store search** | "Period tracker for couples" and similar phrases are served by many tiny apps. No public search-volume data was found. | Use the phrases in the store text. Apple's own search ads show popularity once an account exists. |
| **Store featuring** | Apple has a nomination form for featuring. (Reported.) | Privacy, widgets and a Watch app are what Apple's editors tend to pick. Nominate before launch. |
| **Gift moments** | No evidence found. | Valentine's Day is seven weeks after this report. A share text for it costs nothing. |
| **Widgets that friends see** | Locket and Duolingo credit their widgets. (Reported and verified.) | Pip on her Home Screen is visible to friends and says nothing private. Already built. |

### Growth theatre to avoid

- **A shareable picture of "our week".** Nobody posts about a partner's period app, and it contradicts the privacy promise.
- **Day counters as a growth lever.**
- **Rewards for inviting or for reviews.** The stores forbid rewarded reviews, and referral schemes have been rejected in review.
- **A partner-led install path.** See the 39% above.

### Small growth actions, not features

1. Say "He needs no account and pays nothing" in the store text. Clue charges for sharing; Otty charges each person.
2. Make "His screen right now" the first store picture.
3. Publish "What he sees, what he never sees", with the tests.
4. Ask for a rating with the system prompt at a good moment for her (after a month), never as a condition for anything.

## Retention

### What should bring each of them back

| Who | Daily | Weekly or monthly | Long term |
|---|---|---|---|
| **Her** | One tap on a face; Pip answers (#4); what would help today (#7) | Her year grows (#10); her veto and her lines pay off (#8, #13) | Estimates from her own entries; her year as a keepsake |
| **Him** | One idea that is new, also on quiet days (#1); at the right hour (#9) | Ideas fit better as she marks likes and vetoes (#3, #8) | "Ana's tip" lines that only this couple has (#13) |
| **Both** | Her word for today reaches him (#7) | A wave now and then (#14, if the pilot supports it) | Nothing to lose, so nothing to resent |

### Principles from the evidence

1. **Nothing that can break.** A broken streak lowers later use, more so when people blame themselves (Silverman and Barasch, 2023). In one survey of young Snapchat users, 42% would remove streaks if they could.
2. **Finite, not a feed.** One message and a few ideas, then nothing more. Paired and SumOne show the upside and the downside: reviews report question fatigue within months, so the text pool has to keep growing.
3. **The notification carries the moment, the widget catches up.** Platform limits make widgets late by seconds to many minutes.
4. **No notification that exists to bring someone back.** Every one must carry something of its own.
5. **His silence problem first.** If the quoted (unverified) remark from Flo's founder is right that partners retain better than the women, then his thin quiet day is the most expensive weakness.

### What to watch, once counting exists

- Couples still active in week four and week twelve. "Active" means she made an entry and his phone asked for news in that week.
- Entries per active week for her.
- Share of weeks in which he has four or more active days.
- Guardrails: sharing switched off again, notifications switched off, partners removed.

Notification opens are deliberately not on this list.

## Monetisation

### Verified prices in the market

Germany, App Store, late 2026, unless noted. Full table and sources in [12-sources.md](12-sources.md).

| App | Monthly | Yearly | One-time | Covers the partner |
|---|---|---|---|---|
| Clue Plus | €9.99 | €39.99 | — | Sharing itself needs Plus |
| Stardust | €7.99 | €29.99 to €44.99 seen | — | Not stated |
| Natural Cycles | €16.99 | €119.99 | — | Not stated |
| Paired | €14.99 | €29.99 to €74.99 seen | — | **Yes** |
| Lovewick | €9.99 | €29.99 | — | Not stated |
| Flamme | €12.99 | €44.99 | — | Not stated |
| Between (US) | $2.99 | $24.99 | **$26.99** | **Yes** |
| Daylio | — | — | **€59.99 / €69.99** seen | — |
| Otty (US) | $1.99 seen | $15.49 seen | — | **No, each person pays** |
| Finch Plus (US, reported) | $9.99 | $69.99 | — | No family plan |

### Benchmarks from other apps

RevenueCat's 2026 report (more than 115,000 apps; verified):

| Measure | Figure |
|---|---|
| Installs that pay within 35 days, all apps, middle value | 2.0% |
| The same, Health and Fitness | 2.9% |
| The same, hard paywall against free-with-upgrade | 10.7% against 2.1% |
| Yearly subscribers still there after a year | 28% (free-with-upgrade), 27% (hard paywall) |
| Trials that convert, by length | up to 4 days 25.5%; 5 to 9 days 37.4% |
| Three-day trials | 55.4% of cancellations happen on day 0 |
| Middle prices | $8 a month, $34.80 a year |

Two things follow. A hard paywall earns five times more at the start and keeps no more people after a year; it would also break "tracking stays free". And at 2 to 3 percent, a thousand active women are twenty to thirty buyers. **For the next ninety days money is something to learn about, not income.**

Apple's fee in the EU for members of its small-business programme is 15% for purchases inside the app (verified on Apple's page, terms from 1 October 2026). Google's 2026 fee changes were not verified; check the Play Console.

### What people pay for and what they resent

- **Resented (verified in reviews):** constant prompts to subscribe (Flo, Clue); a paywall with no way out (Flo); yearly-only prices and trials that roll into a charge (Paired); "The problems start with the paywall" (Agapé); adverts and paid pet food (Widgetable).
- **Accepted (verified):** paying when it is clearly optional (Finch: "ein absolutes Kann und kein Muss"); upgrading "just to thank the developers" (Daylio); one-time prices (Between, Daylio).
- **Not found:** direct evidence on a paywall that first appears after the partner joined. Treat it as an obvious risk.

### Recommendation

**The boundary.** Everything that protects her or helps him help is free, for good: tracking, sharing choices, pause and removal, his message and ideas, her needs and her words, widgets, the Watch, export. Paid things are for *keeping* and *supporting*: a designed year book, a formatted summary for a doctor, and plain patronage. Her own past entries are never locked.

**The order.**

1. **Days 0 to 30: no money.** Counting, the quick wins, and a "free forever" list in Settings and the store text.
2. **Days 30 to 60: one honest question and a supporter purchase.** Ask once in the app: "I'm thinking about a plan for couples that keeps Yules independent. Would you want it?" Count yes and no. Offer a one-time supporter purchase at three prices to choose from, for example €4.99, €14.99 and €29.99, with nothing locked.
3. **Days 60 to 90: only if the signals hold**, build the couple entitlement on the server and sell one-time access at two prices to different groups, for example €29.99 and €39.99. A yearly price around €17.99 to €19.99 can follow.

**Do not launch a plan if** (these thresholds are judgments, to be fixed before looking at numbers): fewer than about 300 couples are active each week; fewer than one couple in five is still active in week four; supporter purchases come from under 2% of women active in week four; "yes" answers are under 10%; or the paid content would need drawing or writing every month that one person cannot sustain.

**Disagreement worth knowing.** The first draft proposed €2.99 a month, outfits and idea packs. The commercial review rejected all three: €2.99 leaves about €2.10 after tax and fees and attracts people who cancel; outfits mean redrawing every widget, notification and Watch picture; idea packs look like selling kindness. One reviewer also argued that either partner should be able to buy, so that she is not made to pay for his help; the privacy reviewer wanted her alone to hold it, so that a purchase never becomes a lever. The recommendation here is: either may buy, it counts for the couple, and removing a partner never takes anything from her.

### Models that would damage trust

A hard paywall on tracking. Adverts. Charging him. Moving a free feature behind payment later. Weekly plans and three-day trials that convert by themselves. Any analytics kit that sends health data elsewhere. Selling anything that repairs or restores.
