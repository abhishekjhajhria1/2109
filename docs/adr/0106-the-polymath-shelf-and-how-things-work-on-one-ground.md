# ADR-0106: The Polymath shelf, and How things work on the same ground

- **Status:** Accepted — 5 Oct 2026. The owner said *"build whatever we can
  ... before you start building the features build the roadmaps and material
  and share them on our cloudflare thing"*: the names stand, the content comes
  first and is published wave by wave, and `richer-map` reaches `master` with
  the first wave. Proposed earlier the same day. The core work it needs is
  ADR-0107; the phone work beside it is ADR-0108
- **Date:** 2026-10-05
- **Deciders:** the owner (*"update the how things work with more complex
  topics with all the prerequisites needed ... add content for a roadmap that
  helps users prepare for something like UPSC but now user is preparing and
  developing knowledge and character as wise man of world ... smart as iron
  man, with roots like batman ... these both have a common ground"*, 5 Oct
  2026), with Claude
- **Builds on:** [ADR-0003](0003-shared-concept-dag-exam-overlays.md) (one
  graph, many opinions), [ADR-0082](0082-the-syllabus-arrives-from-a-page-host.md)
  (fetched per path), [ADR-0091](0091-the-atlas-is-laid-out-by-what-stands-on-what.md)
  (the Atlas), [ADR-0097](0097-every-concept-can-teach-an-example-a-hook-a-diagram-and-a-question.md)
  (a concept that teaches)

## Context

The owner wants two things to grow together.

**How things work** is `curious.json`: 33 concepts in eight districts of four
or five (`world/light` to `world/money`), opened from the Curious screen,
weighted by no roadmap. It is the shallow end: why the sky is blue, how a
fridge works. It has no depth to fall into - a reader who wants to know *why*
GPS needs relativity finds no concept for relativity.

**A roadmap for becoming the widest-read, most capable version of
yourself** - built like UPSC's Domain Expansion, but for knowledge and
character rather than an exam. The owner described it two ways: *a wise
person of the world*, who knows the great books and writers, the sciences,
the body and the mind; and *as smart as an inventor with the discipline of
a detective* - the owner said Iron Man with Batman's roots. And for
themselves, a developer: accounting and tax to a chartered accountant's
level, blockchain engineering, system design to an expert's level, finance,
world government and world finance, world cultures and traditions, how
things evolved and what affected what, how a development relates to older
ones or to a line in a book, and **the mathematics under all of it** - the
theorems that solve large problems and could found new technology. Every
data-structures-and-algorithms problem pattern. Biology all the way down.
The research that changed each field.

What already exists, measured on 5 Oct 2026 (`node tools/links.cjs`): 16
bundles, 1,005 concepts, 72 roadmaps. Much of the ground is already there and
must be **reused, not rewritten** (`content/README.md`: a second concept
called the same thing is refused):

| Asked for | Already in `content/` |
|---|---|
| DSA | `tech/dsa` (18), `tech/info` (4) |
| System design | `tech/hld` (15), `tech/lld` (12) |
| Finance | `life/money` (7), `life/econ` (8), `upsc/money-and-banking` (14), `upsc/fiscal` (7), `upsc/external-sector` (4) |
| World history, culture, ethics | `upsc/world-history` (7), `upsc/culture` (13, India), `upsc/ethics` (17) |
| Government | `upsc/constitution`, `rights`, `parliament`, `federalism`, `ir` and the rest (86, India-first) |
| Body and biology | `mbbs-preclinical.json` (71), `world/life` (4), `life/fitness` (7) |
| Maths | `quant/*` (49), `engg/calculus` and its neighbours, `math/stats` (8) |
| Building things | `hardware.json` (92), `engineering.json` (86), `tech/ml`, `tech/llm` |

Two trademarks shape the words: **Iron Man is Marvel's and Batman is DC's.**
Neither name may appear in the product, any more than Zoro's look could be
the mark (ADR-0105). The idea is anybody's - the inventor's workshop and the
detective's discipline - and that is what the names below say.

## Options considered

| Option | Pro | Con |
|---|---|---|
| One giant roadmap of everything | One thing to follow | A Path of 1,700 concepts is a year with no shape; nobody can see where they are |
| Grow `curious.json` alone | Small | No depth behind the doors; nothing to follow |
| **A shelf of focused roadmaps, a master overlay over their spine, and How things work as the doors into them** (chosen) | Each roadmap is finishable; the master one is the owner's "Domain Expansion"; every everyday page leads somewhere deep | Thirteen bundles to write and keep true |

## Decision

### 1. A new shelf, *Polymath*, of twelve roadmaps and one over them all

| Roadmap (id) | What it is | Bundle, prefix | New concepts | Stands on (reused) |
|---|---|---|---|---|
| **The Workshop** (`workshop`) | Build like an inventor: energy, materials, motion, robots, flight, fabrication, interfaces, AI, the method | `workshop.json`, `make/` | ~130 | `hardware.json`, `engineering.json`, `tech/ml`, `tech/llm`, `world/made` |
| **The Cave** (`cave`) | The detective's discipline: training, fuel, attention, habits, emotion, clear thinking, deduction, the Stoic and the samurai, how learning works | `cave.json`, `body/`, `mind/` | ~110 | `life/fitness`, `upsc/ethics`, `bio/neuro` |
| **The Library** (`library`) | The great works and their writers, every civilisation: what each argued, why it mattered, what it led to | `library.json`, `works/` | ~150 | `upsc/culture`, `upsc/world-history` |
| **How the World Got Here** (`world-story`) | The big transitions and what caused what: deep time to the AI wave | `story.json`, `story/` | ~120 | `upsc/world-history`, `upsc/colonial-india` |
| **The Nations** (`nations`) | How the world is governed and lives: forms of state, constitutions compared, the international order, geopolitics, beliefs, ways of life, arts, languages | `nations.json`, `nations/`, `culture/` | ~150 | `upsc/*` polity and IR, `upsc/culture` |
| **The Ledger** (`ledger`) | Accounting, cost, financial management, tax, audit and business law to a chartered accountant's map (ICAI's new scheme, May 2024) | `ledger.json`, `ledger/` | ~150 | `life/money`, `upsc/money-and-banking` |
| **Money at Scale** (`money-at-scale`) | Markets, valuation, portfolios, banks, and world finance: the gold standard to the dollar system, the IMF, every great crisis | `markets.json`, `markets/`, `worldfin/` | ~90 | `life/econ`, `upsc/external-sector` |
| **The Chain** (`chain`) | Blockchain engineering: primitives, consensus, Bitcoin, Ethereum, contracts and DeFi, scaling, security, zero knowledge | `chain.json`, `chain/` | ~100 | `tech/dsa` hashing, `tech/sec`, `math/number` |
| **The Blueprint** (`blueprint`) | System design to an expert's depth: distributed systems theory, storage engines, streams, scale, reliability, and ten classic designs | `blueprint.json`, `sys/` | ~70 | `tech/hld`, `tech/lld`, `tech/db` |
| **The Language of Everything** (`math-everywhere`) | The mathematics that solves large problems: number, structure, linear algebra, change, chance, graphs, shape, transforms, optimisation, games, dynamics, foundations, the landmark equations, the open problems, and the maths inside the tech stack | `math.json`, `math/` | ~150 | `quant/*`, `engg/calculus`, `math/stats` |
| **Every Pattern** (`patterns`) | Every DSA problem pattern and the classic problem that teaches it: arrays to flows, DP to strings | `patterns.json`, `dsa/` | ~130 | `tech/dsa` (all 18) |
| **Life, Deep** (`life-deep`) | Biology all the way down: the cell, the molecule, genetics, evolution, the brain, immunity, the body's systems, ecology, biotech, and the discoveries | `life.json`, `bio/` | ~140 | `mbbs-preclinical.json`, `world/life` |
| **Polymath** (`polymath`) | All twelve, as one: an overlay weighting the spine of each - about 250 concepts *core* or *common*, everything else *occasional* or *rare* - the way Domain Expansion carries UPSC | `polymath.json` (no concepts) | - | everything above |

About **1,600 new concepts**, with roughly 4,800 cards and 640 diagrams, on
top of today's 1,005. Every district stays at twenty or fewer (ADR-0091).

### 2. The districts

Each row is one district; the names are the concepts that shape it, not all
of it. Prerequisites run left to right where they can.

**The Language of Everything** - `math/number` (primes, modular arithmetic,
Euclid's algorithm, Fermat's little theorem, Euler's theorem, the Chinese
remainder theorem) · `math/structures` (groups, rings and fields, finite
fields, symmetry, elliptic-curve groups) · `math/linear` (vectors, matrices as
maps, determinants, eigenvectors, SVD, least squares, PCA) · `math/change`
(limits, derivative, integral, the fundamental theorem, Taylor series,
gradients, the chain rule) · `math/chance` (conditional probability, Bayes'
theorem, expectation, the law of large numbers, the central limit theorem,
Markov chains, Monte Carlo) · `math/discrete` (proof and induction,
counting, recurrences, graphs, colouring, Ramsey) · `math/shape` (Euclid,
non-Euclidean geometry, topology, Euler characteristic, manifolds, fractals)
· `math/transforms` (Fourier series and transform, the FFT, convolution,
sampling, wavelets) · `math/optimisation` (linear programming, convexity,
gradient descent, Lagrange multipliers, Bellman's principle) · `math/games`
(Nash equilibrium, the prisoner's dilemma, mechanism design, Vickrey
auctions, Arrow's theorem, the Shapley value) · `math/dynamics` (stability
and feedback, chaos, the logistic map, the SIR model) · `math/foundations`
(Cantor's infinities, Gödel's incompleteness, Turing machines, the halting
problem, P and NP, NP-completeness) · `math/landmarks` (the equations that
changed the world: Pythagoras, logarithms, gravitation, Euler's identity,
Maxwell, entropy, relativity, Schrödinger, Shannon, Black-Scholes,
Navier-Stokes) · `math/open` (the Millennium problems, Riemann, Goldbach,
Collatz, and why open problems matter) · `math/applied` (the maths inside the
stack: RSA, elliptic-curve cryptography, the birthday bound, PageRank, the
DCT in JPEG, GPS's relativity correction, the Kalman filter, Reed-Solomon in
QR codes, backpropagation, matrix factorisation in recommenders, Bloom
filters, consistent hashing, zero-knowledge proofs)

**Every Pattern** - `dsa/arrays` (two pointers, sliding window, prefix sums,
Kadane, cyclic sort) · `dsa/search` (binary search on the answer, rotated
arrays, quickselect, the median of two sorted arrays) · `dsa/stacks`
(monotonic stacks, the largest rectangle, min-stack, deque maximum) ·
`dsa/hashing` (two sum, anagram groups, subarray sums, the LRU cache) ·
`dsa/heaps` (top-k, k-way merge, the running median, scheduling) ·
`dsa/intervals` (merging, sweep lines, interval scheduling) · `dsa/trees`
(traversals, lowest common ancestor, diameter, serialisation, balanced
trees, tree DP) · `dsa/graph-search` (grids and islands, topological sort,
cycles, bipartiteness) · `dsa/graph-paths` (Dijkstra, Bellman-Ford,
Floyd-Warshall, A*, spanning trees) · `dsa/graph-structure` (union-find,
strongly connected components, bridges, max flow, matching) · `dsa/dp`
(state design, coin change, knapsack, LIS, LCS, edit distance, interval DP,
bitmask DP) · `dsa/greedy` (exchange arguments, Huffman, when greedy fails) ·
`dsa/backtracking` (subsets, permutations, N-queens, pruning) · `dsa/strings`
(KMP, Rabin-Karp, Z, tries, Manacher) · `dsa/advanced` (segment and Fenwick
trees, sparse tables, skip lists, B-trees, LSM trees, reservoir sampling) ·
`dsa/bits` · `dsa/craft` (constraints to a complexity budget, invariants,
edge cases, talking it through). Problems are named by their common names
and described in our own words - never another site's statement.

**Life, Deep** - `bio/cell` · `bio/molecular` (the double helix, the central
dogma, gene regulation, epigenetics, protein folding) · `bio/genetics` ·
`bio/evolution` (selection, drift, speciation, kin selection, the evolution of
cooperation) · `bio/neuro` (the action potential, synapses, plasticity and
LTP, memory consolidation, sleep and memory, dopamine and prediction error,
attention) · `bio/immune` (innate and adaptive, antibodies, T cells,
vaccines, mRNA) · `bio/body` (homeostasis, hormones, the microbiome,
circadian rhythm, ageing, cancer as evolution) · `bio/ecology` ·
`bio/biotech` (PCR, sequencing, CRISPR, gene therapy, bioinformatics) ·
`bio/discoveries` (germ theory, penicillin, the double helix, the genome,
induced pluripotent stem cells, CRISPR, AlphaFold, and how biology knows:
controls, trials, replication)

**The Cave** - `body/training` (overload, strength, VO2max, recovery,
periodisation) · `body/fuel` (energy, macronutrients, hydration, caffeine -
facts, never advice) · `mind/attention` (deep work, the cost of switching,
flow) · `mind/habits` (cue and reward, friction, why streaks trap - the
product's own rule) · `mind/emotion` (the stress response, reappraisal,
fear and courage) · `mind/thinking` (biases, base rates, Bayesian updating,
Fermi estimates, first principles, inversion, second-order effects) ·
`mind/deduction` (observation against inference, abduction, eliminating
hypotheses, evidence, fallacies, forensic science's real limits) ·
`mind/stoic` (the dichotomy of control, virtue, nishkama karma in the Gita,
bushido and the *Hagakure*, duty) · `mind/learning` (spacing, retrieval,
interleaving, the forgetting curve - the method this app runs on) ·
`mind/influence` (persuasion, negotiation and BATNA, rhetoric, leading)

**The Library** - one concept per work, its `when` and author in `sources`
(ADR-0107): `works/ancient` (Gilgamesh, Hammurabi, Homer, Herodotus,
Thucydides, Euclid) · `works/greece-rome` (Plato's *Republic*, Aristotle's
*Ethics*, Sophocles, Lucretius, Virgil, Marcus Aurelius) · `works/india`
(the Rigveda, the Upanishads, the Ramayana, the Mahabharata and the Gita, the
*Arthashastra*, the *Yoga Sutras*, the *Tirukkural*, the *Panchatantra*,
Charaka and Sushruta, Aryabhata, Kalidasa, the *Dhammapada*) ·
`works/east-asia` (the *Analects*, the *Tao Te Ching*, *The Art of War*,
Zhuangzi, Sima Qian, *Journey to the West*, *The Tale of Genji*, *The Book of
Five Rings*, the *Hunminjeongeum*) · `works/islamic-world` (al-Khwarizmi,
Ibn Sina's *Canon*, Ibn al-Haytham's *Optics*, Ibn Khaldun's *Muqaddimah*,
Rumi) · `works/medieval-renaissance` (Augustine, Aquinas, Dante, Magna
Carta, Machiavelli, More, Montaigne, Shakespeare, Cervantes, Copernicus) ·
`works/science` (Galileo, Bacon, Descartes, Newton's *Principia*, Darwin,
Mendel, Maxwell, Einstein's 1905, Shannon's 1948) · `works/enlightenment`
(Hobbes, Locke, Montesquieu, Rousseau, Smith, Kant, *The Federalist*,
Wollstonecraft, Mill) · `works/novels` (Austen, Mary Shelley, Tolstoy,
Dostoevsky, George Eliot, Melville, Tagore, Premchand, Kafka, Orwell,
Achebe, García Márquez) · `works/modern-thought` (Marx and Engels, Nietzsche,
Freud, Weber, Keynes, Hayek, Gandhi's *Hind Swaraj*, Ambedkar's
*Annihilation of Caste*, Beauvoir, Kuhn, Rawls, Arendt) · `works/strategy`
(Clausewitz, Musashi, Seneca, Franklin) · `works/science-for-all` (Carson,
Sagan, Dawkins, Hawking, Feynman, Kahneman). **A quotation only from a work
in the public domain**; a modern work is described, never quoted at length.

**How the World Got Here** - `story/deep-time` · `story/first-revolutions`
(fire, language, farming, cities, writing, coinage, law codes) ·
`story/axial-age` · `story/empires-and-trade` (the Silk Road, the Indian
Ocean, the Mongols, the Black Death) · `story/knowledge-engines` (paper, zero
and the Hindu-Arabic numerals, the university, the printing press, the
Reformation, the scientific revolution) · `story/globalisation` (the compass,
the Columbian exchange, colonialism, slavery and abolition, the joint-stock
company) · `story/revolutions` (steam, the railway, the telegraph,
electricity, germ theory, nationalism, the Meiji restoration) ·
`story/twentieth-century` (the Depression, Bretton Woods, decolonisation, the
Green Revolution, the space race, the end of the USSR) ·
`story/information-age` (the transistor, the integrated circuit, Moore's law,
ARPANET and TCP/IP, the web, the smartphone, open source, deep learning, the
transformer) · `story/patterns` (path dependence, general-purpose
technologies, the diffusion of innovations, unintended consequences, the
Great Divergence). **This bundle is mostly `lineage`** (ADR-0107): what led
to what, with a sentence saying why.

**The Nations** - `nations/forms` · `nations/constitutions` (the United
States, the United Kingdom, France, Germany, Japan, China; India's stays in
`upsc/`) · `nations/order` (Westphalia, the UN and the Security Council,
international law, the UDHR, the ICJ and the ICC, NATO, the EU, ASEAN, the
AU, the G20, sanctions) · `nations/geopolitics` (chokepoints, energy,
deterrence, the Global South, migration) · `nations/development` ·
`culture/belief` (every major tradition's core ideas, described, never
ranked) · `culture/ways-of-life` (kinship, festivals and calendars, food,
rites of passage) · `culture/arts` · `culture/language` (language families,
writing systems - the alphabet, Devanagari's abugida, Chinese characters,
hangul's design) · `culture/japan-korea`

**The Ledger** - `ledger/basics` (the accounting equation, double entry,
accruals, depreciation, inventories, reconciliation) · `ledger/statements`
(the three statements, ratios, reading an annual report) ·
`ledger/standards` (IFRS and Ind AS: revenue, leases, financial
instruments, consolidation, impairment) · `ledger/company` · `ledger/cost`
(marginal costing, break-even, standard costing, variances, ABC,
budgeting) · `ledger/fm` (the cost of capital, NPV and IRR, working capital,
Modigliani-Miller, dividends) · `ledger/tax-direct` (residence, heads of
income, capital gains, TDS, DTAA, transfer pricing, BEPS - principles, and
any figure with its year) · `ledger/tax-indirect` (GST: supply, input tax
credit, place of supply, reverse charge; customs) · `ledger/audit`
(materiality, internal control, evidence and sampling, the audit risk model,
opinions, forensic accounting, independence) · `ledger/law` (contract,
companies, LLPs, negotiable instruments, insolvency, securities) ·
`ledger/strategy` (five forces, the value chain, the BCG matrix). It follows
ICAI's map and **does not claim to prepare anybody for the CA exams**.

**Money at Scale** - `markets/instruments` · `markets/valuation` (DCF,
multiples, enterprise value, CAPM, the efficient-market hypothesis,
bubbles) · `markets/portfolio` (Markowitz, Kelly, Black-Scholes as
intuition, hedging) · `markets/banks` (credit creation, runs, deposit
insurance, Basel, shadow banking) · `worldfin/system` (the gold standard,
Bretton Woods, the Nixon shock, the dollar, exchange-rate regimes, the IMF,
the World Bank, the BIS, sovereign debt) · `worldfin/crises` (the South Sea
bubble, 1929, 1991 in India, 1997, 2008, the eurozone) · `worldfin/payments`
(card rails, UPI, SWIFT, CBDCs, stablecoins)

**The Chain** - `chain/primitives` · `chain/consensus` (double spending, the
Byzantine generals, PBFT, Nakamoto consensus, proof of stake, finality, FLP)
· `chain/bitcoin` (UTXOs, mining and difficulty, script, the halving, HD
wallets, Lightning) · `chain/ethereum` (accounts, the EVM, gas, Solidity, the
Merge, MEV) · `chain/contracts` (ERC-20, ERC-721, AMMs, lending and
liquidation, oracles, flash loans, DAOs) · `chain/scaling` (the trilemma,
optimistic and ZK rollups, data availability, bridges) · `chain/security`
(reentrancy and The DAO, front-running, oracle manipulation, audits, key
management) · `chain/zk` · `chain/society` (regulation, dated; what works and
what was hype)

**The Blueprint** - `sys/distributed` (Lamport and vector clocks, Paxos and
Raft, quorums, two-phase commit, sagas, CRDTs, gossip) · `sys/storage` (B-
and LSM trees, write-ahead logs, column stores, event sourcing - which is how
this app keeps its own log) · `sys/streams` · `sys/scale` · `sys/reliability`
(SLOs and error budgets, circuit breakers, retries with jitter, postmortems)
· `sys/designs` (a URL shortener, chat, a feed, payments, ride dispatch,
search, video, notifications, a collaborative editor, a rate limiter)

**The Workshop** - `make/energy` (energy density, batteries and
electrochemistry, fuel and solar cells, supercapacitors) · `make/materials`
(metals and alloys, heat treatment, composites, ceramics, polymers,
semiconductors, smart materials, Ashby charts) · `make/motion` (motors,
actuators, gears, linkages) · `make/robots` (degrees of freedom, inverse
kinematics, sensors, PID, SLAM) · `make/flight` (lift, thrust, quadcopters,
jets, the rocket equation, orbits) · `make/fabrication` (CAD, 3D printing,
CNC, tolerances, design for manufacture) · `make/interfaces` (haptics,
AR and VR, brain-computer interfaces) · `make/ai` (vision, reinforcement
learning, on-device models) · `make/method` (the design process,
prototyping, failure analysis, patents, prototype to product, unit
economics)

### 3. How things work becomes the doors into all of it

`curious.json` grows from 33 to about 150 pages: the eight areas deepened to
eight to ten each, and ten new ones - **the body, the mind, your phone, the
internet, energy, space, the city, food, money moving, society**. *How your
phone's camera makes a photo*, *how a card payment clears*, *how a vaccine
trains you*, *how a web page reaches you*, *how a rocket stays in orbit*.

**Every page leads somewhere deep**, by an `example_of` edge from the page to
the concept it shows at work: the camera to the DCT in `math/applied`, the
card payment to double entry in `ledger/basics` and to card rails in
`worldfin/payments`, the vaccine to `bio/immune`, the web page to
`sys/distributed` and `tech/net`. That is the common ground, and it runs
both ways:

- **On Curious**, a page ends with *the deep version*: the concept it shows,
  and the roadmap that teaches it.
- **In a roadmap**, a deep concept shows *where you have already met it*: the
  everyday page. Reading that page in Curious lights the same star (ADR-0034)
  - one graph, one sky.
- **The Polymath roadmap weights every Curious page** as *rare*: the on-ramp.
  A reader who only ever browses How things work is already on the path.

Curious keeps its rule: browsing writes `ConceptTouched` and schedules
nothing. Its areas stop being a list in `curious.dart` and come from the
content (ADR-0107 §1), so a new area is a bundle change, not an app release.

### 4. What every bundle here must be

Everything in `docs/content-worker-prompt.md`, and these on top:

- **Prerequisites are real.** A theorem `requires` what its proof needs; a
  problem pattern `requires` the structure it uses; a book `requires`
  nothing, and `lineage` says what it answered and what it led to.
- **Time-sensitive facts carry their year or stay out**: tax rates and
  thresholds, regulation, market figures, any "current".
- **Medicine stays principle, never advice; law and tax stay principle, never
  advice to a taxpayer.**
- **Quotations come only from works in the public domain.** A modern work is
  summarised in our words.
- **No Marvel, DC or Shueisha names** anywhere a reader sees; the inventor
  and the detective are described, not named.
- Every concept reachable from a roadmap; every district at twenty or fewer;
  `node tools/links.cjs` run on each bundle, and every same-name pair it
  reports either joined or explained.

### 5. Writing it, in three waves

1. **The spine (~450):** How things work's 120 new pages; the maths spine
   (`number`, `linear`, `chance`, `foundations`, `applied`); the first 60
   patterns; 50 works; 60 of the world's story; the Polymath roadmap over
   these and what already exists.
2. **The professions (~650):** The Ledger, Money at Scale, The Chain, The
   Blueprint, Life, Deep, The Cave.
3. **The rest (~500):** The Workshop, The Nations, and the remaining
   districts of maths, patterns, works and story; the discoveries.

Each wave: one writer per bundle, working from the prompt and an assignment
block (as on 26 Sep), then a second pass that checks every fact against the
standard texts, then `check-content`, `links`, `build-content-site` and
`cargo test -p brain-wire`, then the merge to `master` that puts it on every
phone (`docs/runbooks/update-the-roadmaps.md`).

### 6. What it costs a phone

A roadmap downloads only its own bundles (ADR-0082). Polymath names
concepts in about twenty bundles, so it pulls nearly the whole library - an
estimated 6-8 MB of JSON once all three waves are in. **That is measured
before wave 2 ships**, and if it is too much, Polymath's own weights move to
the spine and the rest is offered district by district.

### 7. What the owner decides first

The roadmap and shelf names; the order of the waves; whether writers may run
in parallel (one AI agent per bundle, as on 26 Sep); and whether
`richer-map` reaches `master` first, so the new bundles start from the live
syllabus.

## Consequences

- **The library almost triples**, and every check that runs over `content/`
  takes longer; `check-content` stays under a few seconds.
- **The Atlas gets a new continent.** Districts sit beside what they link to
  (ADR-0091), so the more honest the edges, the better it lies; a bundle
  with no edges out is an island, and `links.cjs` says so.
- **Accuracy is the risk, not the code.** 1,600 concepts is a textbook
  shelf. The second, fact-checking pass is not optional, and a concept the
  checker doubts is cut rather than shipped.
- **Curious stops being small.** Its screen needs the areas from content
  (ADR-0107) before wave 1 ships, or ten new areas are invisible.

## Revisit when

- Wave 1 is on a phone and the owner says where it reads wrong.
- Polymath's download is measured (§6).
- A district needs more than twenty concepts and cannot be split honestly.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
