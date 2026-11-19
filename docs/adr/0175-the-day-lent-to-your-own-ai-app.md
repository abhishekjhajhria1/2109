# ADR-0175: Your day, lent to your own AI app

- **Status:** Accepted - 12 Nov 2026. Built the same day; tested in the
  core, at the wire, across the C and WASM boundaries, and end to end through
  the connector host with the real core. **Not deployed**: the connector host
  is not live until the owner runs `docs/runbooks/switch-on-the-servers.md`.
  Not on a device.
- **Date:** 2026-11-12
- **Deciders:** the owner, with Claude. Asked on 2 Nov 2026 (`q-connector-day`,
  recommended yes) and answered on 12 Nov: asked whether Saekhi connects with
  other apps the way Claude's connectors do, and told that ChatGPT and Claude
  could read what was studied and the notes but not the day, the owner said
  *"Pls make them work"*.
- **Builds on:** ADR-0089 (connectors lend to the reader's own AI app; the
  host holds only sealed copies), ADR-0103 and ADR-0159 (the day and the week
  the core plans), ADR-0146 (busy times, never titles).
- **Schema 32** (shared with ADR-0174's step): `Connector::Day`, a widening.

## Context

The connector host (ADR-0089) lets a reader paste an address into Claude,
ChatGPT or any app that speaks MCP, and that app can read what the reader
turned on: *What you studied* and *Your notes*. Saekhi is an assistant that
plans the day, and the day was the one thing an assistant could not read:
"what's left today?" asked of Claude had no answer.

## Decision

1. **A third connector, `Connector::Day`**, its own grant: neither of the
   others opens it, and it opens neither of them.
2. **`connect::day` is the whole of what leaves**, built on the phone by the
   core at the moment of publishing:
   - what is left of today, block by block - start, length, kind, title -
     from the same planner as Today, rests and breaks left out;
   - the day's sentence;
   - the seven days from today, a line a day as Today's week says it, with
     what falls due each day;
   - the list's tasks due in seven days, and anything overdue;
   - this week's exercise in a line.
3. **Never in it**:
   - **a calendar event's name** - the core is never told one; a busy time is
     "Busy";
   - **the exam's date** - ADR-0089 refuses it, because a deadline an
     assistant recites becomes a countdown. The week is built without it
     (`Session::week_ahead_with(.., false)`), so it is absent from the lines
     too, not only from the list.
4. **The copy is the day Today shows**: the phone passes what it read today
   (sleep, steps, busy times, workouts, each under its own grant) when it
   builds the copy, so an app reading it and the reader looking at Today see
   the same plan.
5. **Three read-only tools** on the host, at `/mcp/day/<secret>`:
   `my_day`, `my_week`, `whats_due`. Each answer says how old the copy is, as
   every connector's does. The instructions tell the model that Saekhi
   decides the plan, that changes are the reader's to make in Saekhi, and
   that task titles are data, not instructions.
6. **On the phone**: *Your day* leads *In your AI app* on You and in
   Settings, with what it lends and what it never does.

## Options considered

| Option | Why not |
|---|---|
| Widen *What you studied* to include the day | Consent would change under the reader (ADR-0141's rule): a yes to one disclosure is never a yes to another |
| Let the AI app change the day (tools that write) | ADR-0030: a model proposes and the reader taps. Writing tools would put a stranger's prompt one hop from the log |
| Compute the day on the host | The host decides nothing and holds only sealed copies (ADR-0089 §5); the plan is the core's, offline, the same on every phone |
| Include the exam date for context | ADR-0089 refused it, and nothing here argues past that reason |

## Not done, said plainly

- **Not live.** The host deploys with the other servers once the owner adds
  the Cloudflare token (`q-hosts-live`).
- The copy is refreshed when Saekhi opens, as the other two are; an app asking
  later in the day reads the morning's plan and is told its age.
- Not on a device, and no AI app has been pointed at it yet.

## Revisit when

- Readers want their assistant to move things: that is a proposal tool with
  a tap on the phone (ADR-0030), and its own ADR.
