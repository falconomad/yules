# 4. The small-feature catalogue and how it was scored

Well over a hundred ideas were considered. This file keeps the ones worth remembering, by area, and says what happened to each: **Top 15** (with its number), **Later**, **Free fix** (do it alongside other work), or **Rejected** (reasons in [11-red-team-and-rejected.md](11-red-team-and-rejected.md)).

## A. Micro-interactions

| Idea | Outcome |
|---|---|
| One more optional tap after her mood: what would help today | **Top 15, #7** |
| A "something good happened" tap on good days; Bo tells him to ask about her day and be curious | **Top 15, part of #7** |
| Pip answers a check-in with one line in the app | **Top 15, #4** |
| "Not for me" on an idea, for him: swaps it on his phone only | **Later** (cheap; pair with #8) |
| A hint that the characters do tricks when tapped | **Free fix** |
| A receipt line after each save saying what he now sees | **Free fix** (the line `heSees` exists in the diary; reuse it) |

## B. Partner engagement

| Idea | Outcome |
|---|---|
| A richer day when she says nothing | **Top 15, #1** |
| Her quiet veto: she strikes ideas she would hate, he is never told | **Top 15, #8** |
| Her own lines, written ahead, delivered by Bo | **Top 15, #13** |
| "The right thing": her exact products, open in the shop | **Top 15, part of #13** |
| "Tonight" and "Done" on his notification | **Top 15, #9** |
| A sign from Pip to Bo, once a day, wordless | **Top 15, #14** (as an experiment) |
| "Bo left this" with a thanks button | **Rejected as drafted** |
| A weekly count of what he did | **Rejected** |
| He nudges her to check in | **Rejected** |
| On a "some quiet" day, Bo gives him one thing for himself | **Top 15, part of #7** |

## C. Pip and Bo

| Idea | Outcome |
|---|---|
| Pip's unused quips and daily line, shown | **Top 15, #4** |
| Pip waves when he joins | **Top 15, part of #2** |
| Pip and Bo seen together once, at the joining moment | **Later** (drawing work in the shader) |
| Seasonal looks | **Later**; every look must be redrawn for widgets, notifications and the Watch |
| Tricks that unlock with check-ins | **Rejected for now**: locking what exists takes joy away; new tricks are drawing work |
| A creature that grows or needs feeding | **Rejected** |
| Bo has moods of his own | **Later**; unclear value, and it must never read as a comment on her |

## D. Widgets and Watch

| Idea | Outcome |
|---|---|
| The widget and Watch show the same idea as the app | **Free fix** |
| A tick on his widget; "Done" reachable by double tap on the Watch | **Top 15, part of #9** |
| A large widget; her Lock Screen question state | **Later** (buttons do nothing on a locked iPhone) |
| A "today's idea" complication on his watch face | **Rejected**: the face deliberately shows no state |
| A Live Activity as all-day status | **Rejected** (eight-hour limit, alert on start) |
| Wear OS app | **Later**; see [07-watch-and-widgets.md](07-watch-and-widgets.md) |
| Widget updates by push on iPhone | **Later**; helps freshness, guarantees nothing |

## E. Personalisation

| Idea | Outcome |
|---|---|
| Likes asked at the right moment | **Top 15, #3** |
| A nudge when she marked only one like | **Free fix** (with #3) |
| His evening time for the idea | **Top 15, part of #9** |
| Pair each like with "not on rough days" | **Later**; #8 covers most of it |
| A pronoun and wording choice | **Top 15, #12** |

## F. Daily and weekly return

| Idea | Outcome |
|---|---|
| Her year in colours | **Top 15, #10** |
| An honest entries count on the "not enough yet" card | **Free fix** |
| Her private monthly look-back | **Later**; feeds the year book in #15 |
| Day counters, "100 days" | **Rejected** (kept only as one line at one year, later) |
| A Sunday recap for him | **Rejected** |

## G. Onboarding and activation

| Idea | Outcome |
|---|---|
| A welcome sheet for him | **Top 15, #2** |
| A share text that explains itself; three days; waiting state; reminder | **Top 15, #5** |
| A link that carries the code through the install | **Top 15, #11** |
| After she sends the invite, Pip asks for today's check-in so his first morning isn't quiet | **Free fix** (with #5) |
| Try Yules before making an account | **Later**; a real change to how entries are stored |
| An App Clip for joining | **Rejected** (iPhone only, a second app to maintain) |

## H. Trust and privacy

| Idea | Outcome |
|---|---|
| His screen right now | **Top 15, #6** |
| She confirms the name of whoever joined before anything is shown | **Top 15, part of #11** |
| A sharing check-up every two to three months | **Later, soon**: small, and it is the safeguard the promise implies |
| A "leaving safely" page: pause is invisible, removing him is not | **Later, soon** |
| A public page linking each promise to the test that guards it | **Later, soon**; see growth |
| "Free forever" list in Settings and the store text | **Free fix** |

## Outside the current product

| Idea | Outcome |
|---|---|
| **No-calendar mode**: she keeps her usual tracker and uses Yules only for mood, needs and likes | **Later, strategic**. It would make Yules the partner layer for any cycle app. It needs a pilot first: without a period date, her own side loses most of its content. |
| Both partners track | **Later**, after #12 |
| German language | **Later, strategic**; the largest reach lever for a developer in Germany, and a full sweep of every text |
| A doctor-visit summary | **Later**; a possible paid keepsake, raw export stays free |
| Chores, shared lists, date planning, questions | **Rejected**: other apps do this, and it blurs what Yules is |

## How the fifteen were scored

Each shortlisted idea got a score from 1 to 10 on nine dimensions. For cost, maintenance and privacy risk, a low number is good.

**Priority = ( 3 × user value + 3 × retention + 3 × differentiation + 1.5 × acquisition + 1 × monetisation + 1.5 × feasibility + 1.5 × (11 − cost) + 1 × (11 − maintenance) + 2 × (11 − privacy risk) ) ÷ 17.5**

- User value, retention and differentiation carry the most weight, as asked.
- An idea with user value under 6 cannot enter the top ten whatever else it scores. This keeps "viral but useless" out.
- The scores are judgments by the research team after the red team review. They are not measurements. Change a score and the order changes; the script is short enough to redo by hand.
- **The score ranks value, not order of work.** The invitation (#5, #11) scores low on differentiation, yet every other feature depends on him joining. Dependencies decide the roadmap.

| Rank | # | Opportunity | Tier | User value | Retention | Acquisition | Differentiation | Monetisation | Cost | Maintenance | Privacy risk | Feasibility | **Score** |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | A better quiet day | 1 | 8 | 8 | 2 | 7 | 2 | 1 | 2 | 2 | 10 | **7.5** |
| 2 | 6 | His screen right now | 2 | 8 | 5 | 7 | 9 | 2 | 4 | 3 | 2 | 8 | **7.3** |
| 3 | 7 | What would help today | 2 | 9 | 8 | 5 | 10 | 3 | 7 | 5 | 5 | 7 | **7.2** |
| 4 | 2 | Bo's welcome and warmer words | 1 | 7 | 6 | 4 | 7 | 1 | 2 | 1 | 1 | 10 | **7.2** |
| 5 | 8 | Not for me (her quiet veto) | 2 | 8 | 7 | 2 | 8 | 2 | 4 | 3 | 2 | 8 | **7.0** |
| 6 | 13 | In her words | 3 | 9 | 8 | 6 | 9 | 3 | 8 | 5 | 6 | 6 | **6.8** |
| 7 | 3 | Likes asked while she waits | 1 | 7 | 6 | 2 | 5 | 2 | 1 | 1 | 2 | 10 | **6.7** |
| 8 | 4 | Pip speaks in the app | 1 | 6 | 6 | 2 | 5 | 3 | 2 | 3 | 1 | 9 | **6.4** |
| 9 | 10 | Her year in colours | 2 | 7 | 7 | 3 | 3 | 5 | 4 | 2 | 2 | 9 | **6.4** |
| 10 | 9 | Bo at the right time | 2 | 7 | 7 | 2 | 6 | 1 | 5 | 4 | 2 | 7 | **6.2** |
| 11 | 12 | Any couple | 2 | 7 | 3 | 6 | 6 | 2 | 5 | 3 | 3 | 8 | **5.9** |
| 12 | 5 | An invite that explains itself | 1 | 6 | 4 | 8 | 2 | 1 | 2 | 1 | 3 | 9 | **5.8** |
| 13 | 14 | A sign between Pip and Bo | 3 | 7 | 7 | 4 | 8 | 2 | 9 | 5 | 6 | 5 | **5.7** |
| 14 | 11 | An invite that survives the install | 2 | 7 | 4 | 9 | 3 | 1 | 6 | 5 | 4 | 7 | **5.4** |
| 15 | 15 | Supporters and a keepsake | 3 | 4 | 2 | 1 | 3 | 8 | 9 | 7 | 3 | 6 | **3.9** |

## Value against effort

```mermaid
quadrantChart
    title Value against effort (after the red team review)
    x-axis Little effort --> Much effort
    y-axis Lower value --> Higher value
    quadrant-1 Bets worth piloting
    quadrant-2 Do first
    quadrant-3 Do alongside
    quadrant-4 Wait for evidence
    "1 Quiet day": [0.08, 0.86]
    "2 Welcome": [0.15, 0.74]
    "3 Likes": [0.07, 0.66]
    "4 Pip speaks": [0.14, 0.58]
    "5 Invite text": [0.12, 0.55]
    "6 His screen": [0.33, 0.83]
    "7 Help today": [0.62, 0.95]
    "8 Not for me": [0.36, 0.78]
    "9 Right time": [0.47, 0.62]
    "10 Year": [0.40, 0.60]
    "11 Invite link": [0.56, 0.52]
    "12 Any couple": [0.50, 0.50]
    "13 Her words": [0.74, 0.90]
    "14 A sign": [0.88, 0.56]
    "15 Supporters": [0.92, 0.22]
```
