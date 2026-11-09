# Raven, the agent phone (researched 9 Nov 2026)

Raven publishes no documentation. This is from its marketing site, the May
2026 hackathon page and the founder's own posts - what those pages show,
not anything tested. Read it before researching Raven again.

## The company

One founder, Isa Usmanov (YC Fall 2026). A $199 pre-order opened 4 Nov 2026,
then a planned $99-199 a month for the phone, the AI and a mobile plan
together. No ship date. The site says nothing about privacy.

## How it handles a task

1. **"Give it the job."** Typed (*"Find me a content maker and an event
   organiser"*); the hackathon build took voice (*"You talk, it answers,
   takes action"*).
2. **Steps across apps, with progress**: *Read the thread* (Gmail) ->
   *Update the draft* (Drive) -> *Prepare the handoff* (Slack), "1 of 3
   steps complete". Named agents do the work (Liam prepares, Kai writes),
   beside outside ones (Codex, Claude).
3. **It asks first, mostly**: emails as drafts with *Send / Dismiss*; action
   items with *Go ahead* under **"Ready for your go-ahead"**; replies as
   choices, then *Undo* while one goes. Scheduling and a reminder after a
   call are shown happening with no approval. No rule for what needs
   approval is stated.
4. **One daily schedule with sources**: "Plans, promises and commitments in
   one daily schedule" - *12 pm Send event outline, Promised in Slack*;
   *4 pm Reply to the proposal, Follow-up from Gmail*.
5. **Conversations remembered**: notes in calls and meetings, then action
   items, each with *Go ahead*.
6. **Stops the scroll**: "That's 20 minutes on social media. Let's take a
   break."
7. **Build your own apps** on the phone; "intelligence on top" of apps
   already used.

## What Saekhi took (ADR-0157) and left

Took the shape, on the phone and free: the go-ahead list, a schedule whose
blocks say where they came from, jobs done as far as the phone can (draft,
event, plan) with the steps listed, replies to a message shared in, notes
and recordings to action items, stop the scroll, helpers by role (Planner,
Keeper, Coach, Writer - no names; the owner ruled names out). Left: building
apps (the owner), and agents acting inside Gmail, Slack and Drive (waits on
`q-gmail-route` and a model; breaks "private, on your phone" today).

## Sources

- https://ravenphone.com/
- RuntimeWire, 4 Nov 2026: https://runtimewire.com/article/raven-opens-preorders-agent-phone-isa-usmanov
- Hackathon project "Agentic OS for a Phone": https://cerebralvalley.ai/e/openai-voice-hack-night/hackathon/gallery/49
- YC founder page: https://www.ycombinator.com/founders/isa-usmanov
- The founder's post: https://x.com/isausmanov/status/2076719167810703840
