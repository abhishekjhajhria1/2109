// When "tonight", "tomorrow" and "the weekend" actually are.
//
// A reminder is set for a wall-clock instant, and the core holds no clock and
// knows nobody's timezone (I-4). So the surface answers this, and it answers it
// with real instants rather than offsets, because the control that offers them
// has to say exactly what it sets (ADR-0044).
//
// Pure, and `now` is a parameter, so the awkward cases - late at night, on a
// Saturday, across a month or a year boundary - are testable rather than
// hopeful. See `test/when.cjs`.

/**
 * When "tonight" and the rest actually are, for this reader, right now.
 *
 * Computed here rather than in the core, which holds no clock and does not know
 * anybody's timezone (I-4). Each one returns a real instant so the control can
 * say the time it is about to set - ADR-0044: every control says what it sets.
 *
 * Anything already past rolls to the next day. Offering somebody "tonight, 8pm"
 * at nine in the evening is offering them a reminder that fires immediately.
 */
export function whenChoices(now = new Date()) {
  const at = (days, hour) => {
    const when = new Date(now);
    when.setDate(when.getDate() + days);
    when.setHours(hour, 0, 0, 0);
    return when;
  };

  const tonight = now.getHours() < 20 ? at(0, 20) : at(1, 20);
  const tomorrow = at(1, 9);

  // The coming Saturday. Today, if today is Saturday and the hour has not gone.
  const toSaturday = (6 - now.getDay() + 7) % 7;
  const weekend = at(toSaturday === 0 && now.getHours() >= 10 ? 7 : toSaturday, 10);

  const clock = (date) =>
    date.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
  const day = (date) => date.toLocaleDateString([], { weekday: "long" });

  return [
    { label: "Tonight", when: tonight, says: `${day(tonight)} at ${clock(tonight)}` },
    { label: "Tomorrow", when: tomorrow, says: `${day(tomorrow)} at ${clock(tomorrow)}` },
    { label: "Weekend", when: weekend, says: `${day(weekend)} at ${clock(weekend)}` },
  ];
}
