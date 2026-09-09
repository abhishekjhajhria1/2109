# ADR-0036: The Atlas is a map, drawn as terrain — not a scatter of stars

- **Status:** Accepted
- **Date:** 2026-09-05
- **Deciders:** the user, asking for the Atlas to feel like exploring a local
  map, in 2D and 3D, "like in a sci-fi movie where people explore DNA
  structures"
- **Supersedes, in the Atlas only:** the hashed sky as the Map destination. The
  sky itself is kept and is still what Today draws.
- **Builds on:** ADR-0003 (one graph, several exams' opinions of it),
  ADR-0026 (names live in the core)

## Context

The Map destination drew **the sky**: every concept the reader had touched, its
position `FNV-1a(concept_id, salt)` folded to a unit square, with a thread drawn
between any two stars that happened to land near each other.

The sky is honest about what it is and it is the right drawing on Today, where
it is a band eighty-four points tall and the job is mood, not navigation. As the
*map*, it had two faults that no amount of drawing fixes:

1. **It showed only where the reader had already been.** `brain_map_nodes`
   answers touched concepts only. A picture of what you already know is a
   scrapbook; a map's whole value is the ground you have not crossed yet.
2. **Position meant nothing.** Two concepts that stand on one another could land
   at opposite corners, and the threads joined whatever was *near*, which is a
   fact about a hash rather than about knowledge. So the picture could not be
   read, only admired — and after four openings, not really admired either.

The sky bought one genuinely important property with those faults: **stability**.
A hash never moves, so the map is in the same shape every morning and can be
remembered. Anything replacing it has to keep that.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Force-directed layout of the real graph | Standard, and edges finally mean something | A simulation settles differently depending on where it started and how long it ran. The map moves between launches, and every other knowledge tool's useless hairball looks exactly like this |
| Keep the hash, draw the real edges over it | One line of change | Edges become long random chords across the picture. Worse than threads, not better |
| Hierarchical tree of the prerequisite DAG | Reads instantly; the "learning order" is the y axis | It is the Path screen, which already exists, drawn twice |
| **A constructed layout: sunflower inside a district, spiral packing between them — plus contour lines through a density field** | Deterministic *and* derived from the graph. Position carries depth; the shape of the land carries where content is dense | More code, and the layout has to be built once and cached |

## Decision

**The Atlas is a world, drawn twice.**

### One layout, constructed rather than simulated

`Cartography.chart` places every concept the content knows — not only the lit
ones — by three nested constructions, each a pure function of the syllabus:

- **Inside a district** (concepts sharing the first two id segments) places sit
  on a **sunflower**, `r ∝ √k` at the golden angle, ordered by prerequisite
  depth. So **distance from the middle of a district is depth**: foundations at
  the centre, advanced work at the rim.
- **Districts inside a region**, and **regions on the plane**, are packed by
  walking a spiral outward and taking the first spot that touches nothing
  already placed, largest first. The region spiral is squeezed horizontally so
  the world comes out roughly the shape of the window it is read in.
- Nothing anywhere holds a velocity, a temperature or a clock. Built twice from
  the same content it is identical to the last float — asserted, because the
  whole argument for a spatial view is that it can be **remembered**.

This keeps everything the hash bought and adds the thing it could not: a
position that means something.

### The land is drawn as contour lines through a density field

Every place contributes a Gaussian bump; the bumps add up; marching squares cuts
five isolines through the result. Where a lot of related work sits close
together the ground is high, a lone concept is a hillock, and the space between
domains is sea.

**This is the decision that took three attempts and it is worth writing down.**
The first two versions filled discs around each place and unioned them. That is
the same information and it looks like cotton wool — the eye reads soft
overlapping shapes as fog, not as a place. Contour lines are what makes a
topographic map legible at every scale: they stay crisp under any zoom, and
their *spacing* carries the gradient for free. A graticule underneath says the
map is drawn on a coordinate space, which is what makes a pan read as travel
rather than as content sliding on nothing.

An **unlit place is drawn hollow** — a fine ring, not a dot. Two hundred and
seventy solid dots is a rash; two hundred and seventy rings is a map with a lot
of towns on it, and the dozen places the reader has actually been are then the
only solid marks on the screen. It is also the honest drawing: unlit is an
absence, and an outline is what an absence looks like.

### The second lens is the same world as structure

**Helix** takes the same places and stands them in a row of double helices, one
per region, over a floor grid in perspective. A place's height up a strand is
its depth through the syllabus; the strand's *length* is how much is in that
domain. It is turned by a finger, with yaw and pitch both clamped — a row read
end-on collapses six domains into one column, which is a view of nothing one
flick away.

Neither lens invents a fact. Both read the same arrays, both draw the same
temperatures, and everything either of them claims is either the content graph
or a number the core answered.

### Selecting traces the chain

A tap lights everything the place stands on and everything that stands on it, in
**ink**, and dims the rest. That is this product's own sentence — *you are not
failing this, you never learned the thing under it* — drawn rather than written,
and it is the reason the map is worth touching rather than only worth looking
at. A second tap on the same place opens its sheet.

### Where the shape of the world comes from

The **surface** holds the copy, and it is the boundary's own instruction:
`wire::map_nodes` says in its doc comment that the unlit remainder is the
caller's to draw from its own copy, because shipping thousands of unchanged
nodes on every render would be waste. So `Territory` is built in Dart from the
same decoded bundle the core is handed, and it holds **only** facts about the
syllabus — ids, districts, prerequisite depth, edges. Every claim about the
*reader* still comes from the core and from nowhere else.

**One thing genuinely is missing from the boundary: edges.** `ConceptGraph`
has them and no wire function exposes them. They are parsed on the surface as a
stated debt — see Consequences.

## Consequences

- The Map is now a destination somebody would open on a day nothing is due,
  which is the test Part 1 sets for act two.
- Two of the three map lenses that Part 15 listed as unbuilt are built. The
  roadmap lens is still the Path screen's job.
- **`brain_map_edges` is owed.** Until it exists the surface parses `edges` out
  of the content bundle itself. It is derived from content rather than from the
  log, so no invariant is broken and no claim about a person is being made on
  the surface — but it is a second reader of a format the core already parses,
  and the day the core grows the query, `Territory.from` should take its links
  from there and the parsing should go.
- `Palette` grows `land` and `landRise`. Two ground tones is what "the map is
  drawn in two tones and every hue on it is a temperature" needs in order to be
  enforceable rather than aspirational — the version that used one surface at
  two opacities drew both tones as the same near-black.
- The library moved out of the Atlas body into a sheet. It is still the same
  destination for the same reason it always was; a map you can only see half of
  is not a map, and a list that scrolls over a canvas fights every pan.
- The glass budget is unchanged at two layers and both are now doing a job on
  this screen for the first time: the navbar and the Atlas toolbar float over a
  map that *moves*, which is exactly the condition under which a blur is
  information rather than texture.
