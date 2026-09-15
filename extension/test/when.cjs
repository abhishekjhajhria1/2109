// When "tonight", "tomorrow" and "the weekend" actually are.
//
//   node extension/test/when.cjs
//
// These three instants are what a reminder gets set to, and the control shows
// each one before it sets it (ADR-0044). So they are a promise to the reader,
// and the awkward cases are the ones that break a promise quietly: offering
// "tonight, 8pm" at nine in the evening sets a reminder that fires immediately,
// and offering "the weekend" on a Saturday afternoon sets one for a Saturday
// that has already gone.
//
// `whenChoices` takes `now`, so every one of those is a plain assertion rather
// than something that can only be found by using the extension at the wrong
// hour on the wrong day.

"use strict";

const path = require("path");
const { pathToFileURL } = require("url");

let failures = 0;
let checks = 0;
function check(label, condition, detail = "") {
  checks++;
  if (condition) console.log(`  ok    ${label}`);
  else {
    console.log(`  FAIL  ${label} ${detail}`);
    failures++;
  }
}

/** A local date, written the way a person would say it. */
const on = (y, m, d, hh, mm = 0) => new Date(y, m - 1, d, hh, mm, 0, 0);

const byLabel = (choices, label) => choices.find((c) => c.label === label).when;

(async () => {
  const src = path.join(__dirname, "..", "src", "lib", "when.js");
  const { whenChoices } = await import(pathToFileURL(src).href);

  console.log("when tonight actually is\n");

  // Wednesday 16 September 2026, 2pm.
  {
    const now = on(2026, 9, 16, 14);
    const choices = whenChoices(now);

    check("three choices, and no more to scan", choices.length === 3);
    check(
      "each one says what it sets",
      choices.every((c) => typeof c.says === "string" && c.says.length > 0),
      JSON.stringify(choices.map((c) => c.says)),
    );
    check(
      "every one of them is in the future",
      choices.every((c) => c.when.getTime() > now.getTime()),
      JSON.stringify(choices.map((c) => c.when.toString())),
    );

    const tonight = byLabel(choices, "Tonight");
    check(
      "tonight is 8pm today",
      tonight.getDate() === 16 && tonight.getHours() === 20,
      tonight.toString(),
    );

    const tomorrow = byLabel(choices, "Tomorrow");
    check(
      "tomorrow is 9am the next day",
      tomorrow.getDate() === 17 && tomorrow.getHours() === 9,
      tomorrow.toString(),
    );

    const weekend = byLabel(choices, "Weekend");
    check(
      "the weekend is the coming Saturday at 10am",
      weekend.getDay() === 6 && weekend.getDate() === 19 && weekend.getHours() === 10,
      weekend.toString(),
    );
  }

  // The hour that breaks it: 9pm, when "tonight" has gone.
  {
    const now = on(2026, 9, 16, 21);
    const tonight = byLabel(whenChoices(now), "Tonight");
    check(
      "at 9pm, tonight has gone and rolls to the next evening",
      tonight.getDate() === 17 && tonight.getHours() === 20,
      tonight.toString(),
    );
    check("and is still in the future", tonight.getTime() > now.getTime());
  }

  // Exactly 8pm. The boundary itself: setting a reminder for right now is not a
  // reminder, so it has to roll rather than land on the instant.
  {
    const now = on(2026, 9, 16, 20);
    const tonight = byLabel(whenChoices(now), "Tonight");
    check(
      "at exactly 8pm it rolls rather than firing on the spot",
      tonight.getDate() === 17,
      tonight.toString(),
    );
  }

  // Saturday morning: the weekend is today.
  {
    const now = on(2026, 9, 19, 8);
    const weekend = byLabel(whenChoices(now), "Weekend");
    check(
      "on a Saturday morning, the weekend is today at 10",
      weekend.getDate() === 19 && weekend.getHours() === 10,
      weekend.toString(),
    );
    check("and has not already happened", weekend.getTime() > now.getTime());
  }

  // Saturday afternoon: it has gone, so it is the next one.
  {
    const now = on(2026, 9, 19, 15);
    const weekend = byLabel(whenChoices(now), "Weekend");
    check(
      "on a Saturday afternoon it is the next Saturday, not this morning",
      weekend.getDay() === 6 && weekend.getDate() === 26,
      weekend.toString(),
    );
    check("which is still in the future", weekend.getTime() > now.getTime());
  }

  // Sunday: the coming Saturday is six days away, not yesterday.
  {
    const now = on(2026, 9, 20, 11);
    const weekend = byLabel(whenChoices(now), "Weekend");
    check(
      "on a Sunday the weekend is the Saturday ahead",
      weekend.getDay() === 6 && weekend.getDate() === 26,
      weekend.toString(),
    );
  }

  // Month and year boundaries, where adding days naively goes wrong.
  {
    const choices = whenChoices(on(2026, 9, 30, 22));
    const tonight = byLabel(choices, "Tonight");
    check(
      "the last evening of a month rolls into the next month",
      tonight.getMonth() === 9 && tonight.getDate() === 1,
      tonight.toString(),
    );
  }
  {
    const choices = whenChoices(on(2026, 12, 31, 22));
    const tomorrow = byLabel(choices, "Tomorrow");
    check(
      "and new year's eve rolls into the next year",
      tomorrow.getFullYear() === 2027 && tomorrow.getMonth() === 0 && tomorrow.getDate() === 1,
      tomorrow.toString(),
    );
  }

  // Every hour of a whole week. The property that has to hold no matter what:
  // a choice offered is a choice that has not already happened.
  {
    let offences = 0;
    for (let day = 14; day <= 20; day++) {
      for (let hour = 0; hour < 24; hour++) {
        const now = on(2026, 9, day, hour, 30);
        for (const choice of whenChoices(now)) {
          if (choice.when.getTime() <= now.getTime()) offences++;
        }
      }
    }
    check("across every hour of a week, nothing offered is already past", offences === 0,
      `${offences} offence(s)`);
  }

  console.log(failures ? `\n${failures} of ${checks} FAILED` : `\n${checks} checks\n\nALL PASS`);
  process.exit(failures ? 1 : 0);
})();
