# 8. Testing the ideas before and after building them

## The situation

- Yules is not in the stores. There are no users beyond the people testing it.
- The app counts nothing. There is no analytics kit, by design.
- So there are **no baselines, and none are invented here**. Every target below is a comparison ("more than before", "more than the other group") or a threshold to be fixed before looking.

At this size, split tests are out of reach. To tell a join rate of 30% from one of 40% with the usual confidence takes about 350 invitations in each group. Until Yules sees roughly a hundred invitations a week, the honest tools are a pilot with a handful of couples, before-and-after comparisons over four to six weeks, and conversations.

## Step 1: counting without tracking

The measures this report needs can come from tables the server already keeps, as totals, with no kit in the app and no record of what a single person did.

| Question | Where the answer already is | What is missing |
|---|---|---|
| How many accounts make a first entry? | `profiles`, `day_logs` (existence of a row, never its content) | Nothing |
| How many invitations are used? | `invites`, `partners.joined_at` | A code replaces the previous one and leaves no trace: add a plain counter of codes created, and one of attempts with an expired code |
| How long from code to join? | `invites`, `partners.joined_at` | The same counter with a week number |
| How many couples are active in a week? | `day_logs` (she made an entry) and `partners.last_seen` (his phone asked) | `last_seen` is inflated by widget refreshes: count foreground openings separately |
| How many women share a mood, pause, or remove a partner? | `profiles.shares`, `profiles.paused`, `consents` | Nothing |
| How many have three or more likes? | `profiles.likes` | Nothing |
| Installs and store-page views | App Store Connect and Play Console | Nothing; both are free and need no kit |

Rules for this counting:

1. Totals per week only, by platform and app version. No list of people, no per-person history.
2. Queries may ask whether a row exists. They never read a mood, a body sign, a date or a note.
3. Any group smaller than ten is not shown.
4. His "Done" is never counted. It stays on his phone.
5. It is described in the privacy text before it starts.

**This needs a lawyer's yes before the first query.** Counting rows in tables of health data is still processing of personal data until the result is truly a total. There are two readings. Under the first, "this account has an entry" is usage information and a legitimate interest is enough. Under the second, it is derived from health data and needs her explicit consent. The privacy review for this report leans to the first reading when the queries never touch a health value, and would not ship on that lean. The lawyer should also confirm: whether early totals of three couples count as anonymous to the developer; that the consent text does not promise that her data is used "only to show it to you"; what he must be told, since he gives no consent; and whether a data protection impact assessment is due. The store privacy labels will probably need "Analytics" as a purpose.

If the answer is no, everything below still works with the pilot alone.

## Step 2: a pilot with five to fifteen couples

The plan in `STORES.md` already asks for two weeks on real phones with every pairing. Use the same couples.

- **Who:** couples who do not know the developer well enough to be polite. At least one pair on each mix of phones. If possible, one couple who are not "she and he", and one where she has hard cycles.
- **How long:** four weeks. The second fortnight is where his quiet days show.
- **What is recorded:** a short separate conversation with each partner at the end of weeks one, two and four. Ten minutes. No recording of health details; ask about the app.
- **Consent:** written, plain, and separate for each partner.

Questions that matter most:

- To him: "Tell me about the last idea you actually did." "What did you see on a day she wrote nothing?" "Was there a day you didn't know what to make of the screen?"
- To her: "Did anything he did this week come from Yules? How could you tell?" "Was there an idea you'd rather he never got?" "Did you ever want to tell him something through Yules and couldn't?"
- To both, apart: "Has Yules ever made a day worse?"

## Step 3: experiments for the strongest ideas

| # | Hypothesis | Cheapest test | It holds if | It fails if |
|---|---|---|---|---|
| 1 Quiet day | He notices and values ideas on days she says nothing | Add the lines for half the pilot couples in week three | He can recall a quiet-day idea; his active days in weeks three and four do not drop below weeks one and two | He calls them filler, or reads them as a comment on her silence |
| 2 Welcome | He understands why he sees so little | Show the sheet to five men who have never seen Yules; ask them to say back what they will and won't see | Four of five say it correctly, and none finds it distrustful | They feel accused, or skip it |
| 3 Likes | Asking at the code screen gets answers | Before-and-after | Clearly more women have three or more likes at his joining | It delays or reduces sending the code |
| 5, 11 Invite | The text and the link raise the share of codes used | Before-and-after on codes used over codes created, four to six weeks each | A large, lasting rise; small differences mean nothing at this size | No change: the leak is willingness, not mechanics |
| 6 His screen | Seeing it makes her more willing to share | In the pilot, show a paper or clickable mock-up first, then ask what she would switch on | She opens it, and says it changed what she shares | She finds it obvious or does not care |
| 7 What would help today | She uses it on the days that matter, and he acts on it | **Before building:** for two weeks, pilot couples do it by hand: she sends one of four fixed emoji by text; they note what happened. Then a clickable mock-up for wording | She used it on some hard days without being reminded; he did something different; neither felt ordered about | He felt rejected by "quiet"; she felt watched for not sending one; it turned into commands |
| 8 Not for me | She will read ideas and strike some | Show her the real list of ideas on paper | She strikes at least one and says it felt good to | She finds reading them a chore |
| 9 Right time | Ideas get done later in the day | Ask pilot men at what hour they act, before building | Most say afternoon or evening | They act in the morning or not at all |
| 10 Her year | A picture makes her log more | Before-and-after on entries per active week | A visible rise over six weeks | No change |
| 13 In her words | She will write lines, and one will land | **Before building:** she writes three lines on paper; the researcher texts him one on a fitting day | A story comes back from at least a third of couples | She has nothing to write; he feels scripted |
| 14 A sign | A wave is welcome and not owed | Only as a build for pilot couples, four weeks | Still used in week four; no one reports waiting for it | Either partner feels pressure. **Then do not ship.** |
| 15 Money | Some couples would support Yules | One in-app question, then a real supporter purchase at three prices | The thresholds in file 06 | Below them: keep the supporter purchase only |

### Testing willingness to pay with few people

- **In conversation:** the four price questions (too cheap, a bargain, getting expensive, too expensive) give a range to talk about. They do not predict sales with fifteen couples.
- **A door that is honest:** show the plan and the price, and when someone taps, say plainly that it does not exist yet. Never ask for payment details. Counting the taps follows the same rules as all counting above. Check Apple's rules on features that do nothing before shipping one.
- **Real money early:** a supporter purchase is real behaviour and needs no content. It is the best signal available.
- Show different prices to groups in sequence, not at random, and never raise the price for someone who already paid.

## What to instrument, in order

1. The weekly totals above, after legal clearance.
2. The two counters (codes created, attempts with an expired code).
3. Foreground openings of his app, as a weekly total.
4. Nothing else. If a question cannot be answered from these, ask five couples.
