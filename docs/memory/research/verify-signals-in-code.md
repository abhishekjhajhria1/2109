# Adversarial check of the "signals-in-code" report

I checked it against `/home/user/2109` at HEAD `0a46707`, with `SCHEMA_VERSION = 17` at `crates/core/src/lib.rs:149`. I viewed both screenshots. Nothing in the repo was edited.

Most citations hold. `ScreenTime.kt`, `Rest.kt`, `view.dart` `sense()`, `session.rs:1786`, the `day.rs` constants, the `rest.rs` gates, the `op.rs` variants, the 11 `NoticeKind`s, `PLAN_LIMIT` 4, `Nudges.kt` `MOST = 8`, the manifest lines, and the ADR-0015/0035/0073/0099/0103/0107/0108 quotes are all real and say what the report claims. Below are the problems.

## A. Claims that are wrong or unsupported

1. **The ADR-0057 quote is misattributed.** The report quotes ADR-0057 as saying *"a grant must never widen under somebody who is not looking."* ADR-0057 does not contain that sentence.
   - The exact words are in ADR-0080:103-104 and `op.rs:584`.
   - ADR-0099:11-12 only paraphrases ADR-0057 ("a grant never widens under somebody who is not looking").

2. **Discrepancy 2 (`WatchingAllowed` means two things) leaves out the repo's own counter-statements.** The report treats the phone's screen-time reuse as a widening that ADR-0099 forbids. Three sources say the opposite:
   - **ADR-0057 §1** (11 Sep, before ADR-0099) defines `WatchingAllowed` as covering *"signals from outside the app (screen time, other apps)"*.
   - **ADR-0103 §4** calls it *"the grant that has always meant 'signals from outside the app, screen time, other apps'"*.
   - The `ObservingAllowed` doc comment says the same (`op.rs:466-468`).

   On the other side, ADR-0015 §6 and the popup (`popup.js:1312`) describe it as `chrome.idle` only, and ADR-0099 Context says reuse would be the widening ADR-0057 forbids. **The repo contradicts itself.** That is the real discrepancy, and the owner needs both sides, not just one.

3. **"Order: owed tasks, review, chosen-time tasks, next concept, tomorrow's tasks" is ADR-0103 §3's wording, not what the code does.** In `day.rs:238-266`, tasks the reader put at a time are placed **first**, kept exactly where they are, and everything else flows around them. After that come the rest block (`:333`), owed tasks (`:358`), review (`:377`), learn (`:393`) and tomorrow's tasks (`:414`).

4. **"Capacity: routine minutes, or 30" is incomplete.** A reader with a routine that does not include today gets capacity **0**, a day off (`day.rs:225-229`).

5. **"`setWindow` ±10 min" is wrong.** The window is `[at, at + 10 min]`, so a nudge can only arrive late, never early (`Nudges.kt:68-69`, *"How late a nudge may arrive"*; `:167`).

6. **G5 option 3 and the §5 "Topics from tracking" row are wrong.** The report says reading other apps' content to pick topics "would need a superseding ADR". **ADR-0109 (Accepted, 5 Oct) already accepts it:**
   - `ScreenAllowed`, an accessibility service, exists to *"Notice what the reader is reading in other apps, so the second brain can say 'you've been reading about Bayes' theorem - open it?'"*.
   - It also accepts `NotificationsAllowed`, to *"Count interruptions as a focus signal for `suggest`"*.
   - It states *"The sideloaded build carries every power."*
   - ADR-0114 replaced the accessibility reader **for Play only**.
   - The plan refuses it only *"in any Play build"* (`plan.md:1815`), and `plan.md:1821-1822` refuses remote flags for these powers in a reviewed binary.

   The owner is running a sideloaded release APK, so this route matters directly. The real conflict is that ADR-0107 §5 and ADR-0108 say "never from another app's content", while ADR-0109 accepts exactly that. No ADR has resolved it.

7. **G1 says ADR-0015's rejection of "ambient app/usage monitoring" would have to be superseded. That overstates it.**
   - Its revisit condition, *"a decision to ship a native agent"*, was met by the Android app.
   - ADR-0103 (usage stats) and ADR-0109 (an accessibility reader, notification reading) already went past that rejection, although neither formally superseded it.
   - Similarly, ADR-0099 does not *decide* a browser-only scope. *"The phone has no equivalent"* is a Consequence (`:80`), not a decision.

8. **G1 option 1 says `KindsAllowed` "supersedes nothing in ADR-0103 beyond adding the grant". That is not quite true.**
   - ADR-0108's `KindsAllowed` puts app names, by category, into Kotlin.
   - ADR-0103 §4 says *"which apps were used is never read into the app"*.
   - I-79's proof is *"it reads two event types and skips the rest unread"*.

   So I-79 and ADR-0103 §4 both need rewording. Also, ADR-0108's own schema plan (*"one widening step (14 → 15)"*) is stale: steps 15-17 were used by ADR-0110, ADR-0111 and ADR-0115 (`migrate.rs:264-285`).

9. **G8 says new grants take "step 23 or later". That is wrong.** `plan.md:745` also conditionally reserves **23** (a capture as a source, M33) and **24** (a kept model suggestion, M34). A new grant takes 25 or later, unless something is renumbered.

10. **Minor citation drift**:
    - `usage.rs:141` is `may_observe`; the fold is `apply` at `usage.rs:87`.
    - `wire/src/lib.rs:3497` is `may_observe`, not a refusal site; the refusals are `:3092`, `:3469` and `:3483`.
    - The "Magic Cue" refusal is at `plan.md:1843`, not 1815. The app-categories deferral is at `:1832-1833`, not 1834. Week-over-week comparisons are at `:1841`, not 1842.
    - *"the most sensitive thing in the product and the least necessary"* is in ADR-0073's Context, not §1.

## B. Right, but needs a caveat

- **The restricted-settings diagnosis.** The screenshot does show Android's "restricted permission" dialog for *App usage data* on Nogging 0.2.0, which matches `pubspec.yaml` `0.2.0+2`. I could not verify offline:
  - which Android versions apply it to usage access (originally it covered accessibility and notification listeners);
  - that the menu item appears only after one blocked attempt;
  - that a Play install is exempt.
  
  Mark these as device-dependent.
- **"The cheap fix needs no ADR" (subtracting Nogging's own minutes).** That holds only if it is done with `UsageStatsManager.queryEventsForSelf` (API 28+; `minSdk` is 33). Matching package names in the existing `queryEvents` loop would break the I-79 code-review proof.
- **`ScreenTime.kt:113` "Every other event names an app. Not read."** `getNextEvent` still fills each event object, including the package name. It is just never inspected, so "not read" means not looked at. Also, `!seen -> now - start` counts the whole day since midnight when there are no events, which is an edge case.
- **"Clipboard: nothing written until Keep."** True. But the clipboard text is *read* on every resume once `CatchingAllowed` is granted (`main.dart:548-560`). AGENTS.md says the "nothing read before a tap" paragraph *"still governs the clipboard"*. The grant is the explicit action, but this should be said plainly.
- **Sleep row consent.** `settings.dart:1516` is right, but:
  - The whole `_Sleep` row is hidden until the log has 40 ops (`settings.dart:1456`, `:1496`), and on a phone without Health Connect.
  - Its copy (*"What your nights cost you"*) describes only the finding. It never says sleep also cuts the day to 60% and moves quiet hours to 22:30.
  - There is no in-app off switch; it can only be revoked in Health Connect.
- **Discrepancy 5 (stale manifest comment).** Accurate: `AndroidManifest.xml:60-61` still says *"there are no reminders"*. The plan's M01 does list it (plan M01 `:766`), yet the manifest still says it. The orchestrator's task list marks M01 done, so M01 may be incomplete.

## C. Important things the report missed

1. **`sense()` defeats ADR-0074's Health Connect floor.**
   - ADR-0074 Consequences: *"A new reader's phone never opens Health Connect."* The 40-op floor in `rest.dart:112` exists for exactly this.
   - But `view.dart:1215` calls `Rest.read()` on **every** launch and resume for every reader, with no op-count floor and no consent op. That reaches `Rest.kt` `nights()` → `granted()` → `getSdkStatus` and `getGrantedPermissions`.
   - That is the cost the `rest.dart` comment says it avoids. This is a separate discrepancy from the missing consent op (discrepancy 1, which is confirmed: no sleep op in `op.rs`, and `session.rs:1785` uses nights unfiltered).

2. **ADR-0117 (Accepted 20 Oct 2026, today) is the decision the owner is now reversing.** On 19 Oct the owner chose the gear to open *"'Settings', full sheet"* (ADR-0117 deciders, §3 `:102`). "Make it a different screen" needs a new ADR superseding ADR-0117 §3, and `mobile-ux` reserves the top corner (ADR-0117 Options `:70`). The report never cites ADR-0117.

3. **ADR-0108's Status line.** Its Refused rows are superseded by ADR-0109. The Exercise row is "Not now", not "Refused", so it stands. The report should say that, and that ADR-0109's `NotificationsAllowed` (interruption counts) and `PlacesAllowed` are accepted, unbuilt habit signals.

4. **Nothing on the phone uses `NoticeShown` or check-in proactively.** Accurate as far as I checked. The only notification posters are `Nudges.kt`, `Listening.kt` and `ScreenKeeper.kt`, so "the companion never speaks first on the phone" holds.