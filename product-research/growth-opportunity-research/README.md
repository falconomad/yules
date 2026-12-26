# Yules: growth opportunity research

Research date: 26 December 2026. Code inspected: the newest version of Yules (the stack of pull requests 4 to 11, commit `a681777`), not `main`. No application code was changed for this research.

## Executive summary

**Yules already owns a position nobody else has.** Every partner feature we could verify in a cycle app shows the partner her calendar, her phase, or both. Flo for Partners is close to the mirror image of Yules: he sees her calendar, and Flo states that he does not see the symptoms she logged. The complaint women voice most sharply about partner tracking is that cycle knowledge gets used against them ("he'll blame it on me being hormonal"). "He never sees your calendar" answers that complaint directly, and the big apps cannot copy it without reversing their own product.

**The promise is strong, but three things around it are weak today.**

1. **His everyday experience is the weakest part of the product.** On any day she writes nothing he gets a neutral message and ideas only from her list of likes. That "quiet day" is his default, and it has the thinnest content. If she marked one like, he sees the same five ideas in rotation.
2. **Nothing she does teaches Yules what really helps her.** The research is clear that the support women want is concrete and personal ("I don't need surprise chocolate, I'm not a child"; "just leave me alone"). Yules has ten switches for this, hidden in Settings, never asked for, and no way to say "not that".
3. **The invitation is the most fragile step.** A ten-character code in plain text, valid for 24 hours, no word about what he will see, no explanation when he arrives, and no sign for her when he joins.

**The best opportunities are small, and most of them are hers to speak and his to act on.** The research kept pointing at the same thing: women already invent low-effort signals for their partners (airplane mode means "I need space", a colour for the day, a note by the bed). Yules can make those effortless without ever touching the calendar.

### The five to do first

| # | Opportunity | What it is | Effort |
|---|---|---|---|
| 1 | **A better quiet day** | Give the day she writes nothing its own ideas, including some for him or for both. Database rows only. | about 1 day |
| 2 | **Bo's welcome and warmer words** | One sheet for him when he joins: what he sees, what he never sees, and why that protects both. "Tom is in" for her. Replace "is watching over you". | about 2 days |
| 3 | **Likes asked while she waits** | Ask her ten likes as chips on the code screen, while she waits for him, instead of hiding them in Settings. | about 1 day |
| 5 | **An invite that explains itself** | A share text that says what he will and won't see and that he needs no account, a code that lasts three days, a "waiting for Tom" state, and a reminder if the code is never used. | 1 to 2 days |
| 6 | **His screen right now** | A button that shows her exactly what his phone shows today. It turns the promise into something she can see and show a friend. | 3 to 4 days |

### The two bets that could make Yules special

- **#7 What would help today.** One optional tap after her mood: *Some quiet · Be close · Take something off my plate · Go gently with me*. He reads "Ana would like some quiet today. Nothing's wrong between you." It is her own word for today, never a prediction. No competitor asks; they all predict.
- **#13 In her words.** On a good day she writes one short line per like ("the oat one, not the dark one"). Bo delivers it as "Ana's tip" on the day it fits. This is the only idea in the report that produces a story a couple would tell another couple.

### What the red team changed

Four independent reviews (eight perspectives) cut or reshaped a third of the first draft. A weekly count of his kind deeds, relationship day counters, and a shareable picture were cut. "Bo left this" (showing her that he did his idea, with a thanks button) was the draft's signature idea; three reviewers argued it turns quiet support into a scoreboard and breaks the rule that her silence looks the same every day. It survives only as a much smaller, later experiment (#14). Details are in [11-red-team-and-rejected.md](11-red-team-and-rejected.md).

### What this research could not do

- **Yules is not in the stores and has no usage data.** Every statement about how couples will behave is a hypothesis until a pilot tests it. Baselines are never invented here.
- **Reddit could not be read from this environment**, and the web research hit a page limit. User quotes come from Mumsnet, a Women's Aid forum, published studies, press interviews and App Store reviews. Each source carries a confidence mark in [12-sources.md](12-sources.md).
- **Counting anything from health data needs a lawyer's yes first.** See [08-experiments-and-measurement.md](08-experiments-and-measurement.md).

## Contents

| File | What is in it |
|---|---|
| [01-product-today.md](01-product-today.md) | What the code really does, and what is underused or unfinished |
| [02-competitive-landscape.md](02-competitive-landscape.md) | Competitors, what each shows the partner, prices, privacy record |
| [03-user-pain-points.md](03-user-pain-points.md) | Twelve unmet needs with quotes, the hacks couples already use, what feels creepy |
| [04-opportunity-catalogue.md](04-opportunity-catalogue.md) | The wider catalogue of small features by area, and the scoring method |
| [05-top-15.md](05-top-15.md) | The fifteen ranked opportunities in full, and the top five quick wins |
| [06-growth-retention-monetisation.md](06-growth-retention-monetisation.md) | Why a couple would recommend Yules, how people come back, what could earn money |
| [07-watch-and-widgets.md](07-watch-and-widgets.md) | What works outside the app, and the hard limits |
| [08-experiments-and-measurement.md](08-experiments-and-measurement.md) | How to test each idea, and how to count without tracking |
| [09-technical-feasibility.md](09-technical-feasibility.md) | For each opportunity: what to reuse, what to add, tests touched, days |
| [10-roadmap.md](10-roadmap.md) | Ninety days, in order of dependency and evidence |
| [11-red-team-and-rejected.md](11-red-team-and-rejected.md) | Eight critical perspectives, unresolved disagreements, rejected ideas |
| [12-sources.md](12-sources.md) | Sources, dates and confidence levels |

## How to read the confidence marks

- **Verified**: the page or the code was read during this research.
- **Reported**: a secondary source says so; the primary source was not read.
- **Hypothesis**: our reasoning. Not evidence.

Example names (Ana, Tom) are the ones the code's own tests use.
