# Claude Duet, and what Saekhi takes from it (11 Dec 2026)

The owner asked: *"Ok website is done for now let's work on app and tell me
what features inspired from claude duet we can add in our app"*. Four were
chosen, to be built after the phone test (dec-duet-four).

## What Claude Duet is (from Anthropic's own pages, read 11 Dec 2026)

Anthropic's proactive agent app for work. Announced as a research preview on
21 Oct 2026; out of preview on 10 Dec 2026, in more than 150 countries
(not the EEA, UK or Switzerland), included in Claude's Pro, Max, Ultra and
Team plans, on iOS, Android, Mac and the web.

- **When it speaks:** a short brief each morning on the most important items
  across connected apps (priorities, quick decisions, meeting prep); through
  the day it checks connected apps *"every few hours, because checking
  nonstop would use up your plan's limits much faster"* and messages only
  when something needs attention. *"You can also tell it what you want to
  hear about and how often."* No quiet hours are described.
- **What it does alone, and what it asks:** reading, searching and drafting
  happen without a prompt. Before a sensitive message, a payment or a delete
  it shows the action, the destination and the content, with every
  recipient, and waits. The reader can tell it once what it may do without
  asking; some steps (paying, creating an account) can never be waved
  through. Never, even with approval: trading securities, moving money
  between accounts, using someone else's account.
- **Memory:** carries the Claude account's memory; *"Give feedback like you
  would to a colleague"*; memory can be reset from settings; it cannot save
  passwords, cookies or sign-in tokens.
- **One thread:** typing or voice in one ongoing thread; a notification when
  a task is done or needs review.
- **Background work:** its own virtual machine and browser in the cloud,
  which the reader can watch and take over; it can follow up on a promise
  (*"If you said you would send an update and did not, it reminds you and
  drafts it"*).
- **Limits Anthropic states:** it *"might misread a thread or miscalibrate
  what's urgent"*; personal errands *"aren't quite as strong"*; background
  checks count against the plan's limits.

Sources: https://claude.com/resources/articles/claude-duet (with its 10 Dec
update), https://claude.com/product/claude-duet,
https://claude.com/resources/articles/claude-duet-safety-privacy-and-security.
Coverage: CNBC (21 Oct 2026), TechCrunch (22 Oct 2026). Reviews found by
search (not opened) most often name the morning brief as its most useful
part and complain of too many reminders.

## Duet against what Saekhi has

| Duet | Saekhi on 11 Dec 2026 |
|---|---|
| Morning brief | Built (ADR-0138, feat-ward); never run on a phone |
| Messages only when needed | Nudges whose limit learns (dec-nudge-learns), built |
| Asks before acting | *Needs you* (ADR-0184), built; busy replies only to picked people under `ActingAllowed` (ADR-0182) |
| Follows up a promise | What you said you would do becomes a task (ADR-0116), built; no drafting |
| Give it a goal, told when ready | Horizon's road from any goal, Building now |
| One thread | + Ask as a chat, drawn 8 Dec, waiting on q-ask-chat-look |

## The four chosen (dec-duet-four), after the phone test

1. **A line before each class:** about ten minutes before a class on the
   timetable, where the reader stands - attendance (`ClassMarked`), what is
   due for that course, its exam revision (ADR-0201). All in the core today;
   no AI, no new consent. Notes by subject come later, since notes do not
   yet know their course.
2. **Saekhi's own messages in the Ask chat:** the brief, nudges and *Needs
   you* items arrive in the chat and the reader answers by typing. A change
   to the Ask chat drawing (q-ask-chat-look), not a new screen.
3. **What Saekhi knows, and what it may do:** one page of what the core
   holds about the reader (sleep and work hours, rules, what fills their
   days, who gets busy replies, each signal allowed), each line changeable
   or forgettable as a new op; then what Saekhi does on its own, asks first,
   and never does. A projection of ops that exist (rule 2).
4. **Say what to hear about, in words:** *"sound only for exams and money,
   nothing after 11"* becomes a rule the core runs (ADR-0183's rules,
   extended to notifications).

## Not taken, and why

- A cloud computer that browses and buys: it costs money (dec-ai-cost-first),
  and Saekhi says plainly what it cannot do (dec-out-of-reach).
- Reading every chat for what matters *"even when you weren't tagged"*:
  ADR-0182 promises a message's words never drive an action and never reach
  a model; it would need a new ADR and spend that promise.
- Drafting the promised update: needs a model, so it waits for the AI phase
  (dec-make-real-first).
