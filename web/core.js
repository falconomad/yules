'use strict';
// The rules: cycle lengths, what a day is, and how she may feel. Nothing here knows about a screen, a phone or the server.
// A day is a whole number (days since 1970), a period is {s, e}: its first day and its last day, or null if that isn't known.
// Everything stays on her phone. None of it may ever reach his.
const Core = (() => {
  const mean = list => list.reduce((a, b) => a + b, 0) / list.length;
  /** Shorter or longer than this, and a start was probably forgotten or entered twice. */
  const isCycle = days => days >= 20 && days <= 90;

  /** Her finished cycles, oldest first. */
  const cycles = periods => periods.slice(1).map((p, i) => ({ from: periods[i].s, days: p.s - periods[i].s })).filter(c => isCycle(c.days));
  /** Her usual lengths. The same rule as `learn` in the database. */
  function lengths(periods, L, P) {
    const gaps = cycles(periods).slice(-6).map(c => c.days), flows = periods.filter(p => p.e != null).map(p => p.e - p.s + 1).slice(-6);
    return { L: gaps.length ? Math.round(mean(gaps)) : L, P: flows.length ? Math.round(mean(flows)) : P };
  }
  /** How many days early or late the next period may well be. Starts at 3, gets smaller with regular cycles and larger with irregular ones. */
  function leeway(periods) {
    const gaps = cycles(periods).slice(-6).map(c => c.days);
    if (gaps.length < 2) return 3;
    const m = mean(gaps), sd = Math.sqrt((2 * 2.5 ** 2 + gaps.reduce((a, g) => a + (g - m) ** 2, 0)) / (gaps.length + 1));
    return Math.max(2, Math.min(10, Math.round(1.28 * sd)));
  }

  /** What a day is: period, soon (a period is expected), ovulation, fertile, pms or plain. All but the first are estimates. */
  function kind(day, { periods, L, P, now, expecting }) {
    const i = periods.map(p => p.s <= day).lastIndexOf(true);
    if (i < 0) return { kind: 'plain' };
    const p = periods[i], next = periods[i + 1], length = next ? next.s - p.s : L;
    let n = day - p.s + 1;
    if (n <= (p.e != null ? p.e - p.s + 1 : P)) return { kind: p.e != null || day <= now ? 'period' : 'soon', n };
    if (expecting || (next && length > 90)) return { kind: 'plain' };
    if (!next && n > L) {
      // Beyond this cycle. If the period is late, everything ahead waits for it.
      const m = day - Math.max(p.s + L, now);
      if (m < 0) return { kind: 'plain', late: true };
      n = m % L + 1;
      if (n <= P) return { kind: 'soon', n };
    }
    const egg = length - 14;
    if (n === egg) return { kind: 'ovulation', n };
    if (n >= egg - 5 && n < egg) return { kind: 'fertile', n };
    if (n > length - 7) return { kind: 'pms', n };
    return { kind: 'plain', n };
  }

  /* ---- How she may feel. Weighted counts of her own entries, and no assumption about any phase. ----
     A day is compared with days at a similar point of earlier cycles: in the first half counted from the period before, later from the one after.
     An estimate only counts if such estimates would have been right more often in the past than always naming her usual mood. */
  const LEAST = 20, FADE = .85, SURE = 1.7;
  const apart = (at, p) => at.a * 2 < at.length ? Math.abs(at.a - p.a) : Math.abs(at.length - at.a - (p.length - p.a));
  const best = count => Object.entries(count).sort((x, y) => y[1] - x[1] || (x[0] < y[0] ? -1 : 1))[0]?.[0];
  /** Her entries, each with the cycle `i` it belongs to, its day in it (`a`, from 0) and how long that cycle was. `starts` also holds the open cycle. */
  function points(entries, periods) {
    const found = [];
    for (const { day, mood } of entries) {
      const i = periods.map(p => p.s <= day).lastIndexOf(true);
      if (i < 0) continue;
      const next = periods[i + 1], length = next ? next.s - periods[i].s : null;
      if (length === null || isCycle(length)) found.push({ i, a: day - periods[i].s, length, mood });
    }
    return found;
  }
  /** `past`: only entries from cycles that were over before. */
  function compare(at, past) {
    const usual = {}, here = {};
    let all = 0;
    for (const p of past) { const w = FADE ** (at.i - p.i); usual[p.mood] = (usual[p.mood] || 0) + w; all += w; }
    for (const p of past) here[p.mood] = (here[p.mood] || 0) + FADE ** (at.i - p.i) * Math.exp(-(apart(at, p) ** 2) / 4.5);
    for (const m in usual) here[m] = (here[m] || 0) + 1.5 * usual[m] / all;
    return { usual: best(usual), here: best(here) };
  }
  /** Looks back: would the estimates have been better than her usual mood? Each day is judged only by what was known then. */
  function isWorthIt(all, periods) {
    const won = {};
    for (const at of all) {
      const past = all.filter(p => p.i < at.i), known = cycles(periods.slice(0, at.i + 1)).slice(-6);
      if (known.length < 2 || past.length < LEAST / 2) continue;
      const length = Math.round(mean(known.map(c => c.days)));
      if (at.a >= length) continue;
      const { usual, here } = compare({ ...at, length }, past);
      (won[at.i] ??= []).push((here === at.mood) - (usual === at.mood));
    }
    // Moods often last for days, so a whole cycle counts as one witness, and not every day by itself.
    const sums = Object.values(won).map(list => list.reduce((a, b) => a + b, 0)), size = Math.sqrt(sums.reduce((a, s) => a + s * s, 0));
    return sums.length >= 2 && size > 0 && sums.reduce((a, b) => a + b, 0) / size >= Math.min(SURE, Math.sqrt(sums.length) * .95) && Object.values(won).flat().filter(x => x > 0).length >= 5;
  }
  /** Everything worked out once from her entries ({day, mood}). `mood(day)` then says {mood, hits, of}, or null: not enough to go on. */
  function moods(entries, { periods, L, now }) {
    const from = Math.max(0, periods.length - 13), recent = periods.slice(from), all = points(entries.filter(e => e.mood && e.day <= now), recent), past = all.filter(p => p.length !== null);
    const worth = past.length >= LEAST && new Set(past.map(p => p.i)).size >= 2 && isWorthIt(all, recent), open = recent.length - 1;
    return {
      worth, entries: past.length, least: LEAST,
      mood(day) {
        const a = day - recent[open].s;
        // Only inside the cycle that is running now. If the period is late, nothing is known about the day.
        if (!worth || a < 0 || a >= L) return null;
        const at = { i: open, a, length: L }, { here } = compare(at, past), near = past.filter(p => apart(at, p) <= 2), hits = near.filter(p => p.mood === here).length;
        return near.length >= 3 && hits / near.length >= .4 ? { mood: here, hits, of: near.length } : null;
      },
    };
  }
  return { cycles, lengths, leeway, kind, moods };
})();
if (typeof module !== 'undefined') module.exports = Core;
