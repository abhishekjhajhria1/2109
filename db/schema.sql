-- The content database.
--
-- Roadmaps, editable as rows, served as bundles.
--
-- ## The one idea this schema is built on
--
-- The core reads a **bundle** - one JSON document with concepts, edges, cards
-- and exam overlays in it - and it has read one since ADR-0021. Nothing here
-- changes that, and nothing here should: the wire format is the contract three
-- surfaces already agree on, and a database that made the app parse rows would
-- put a second definition of "what a roadmap is" in a place the core cannot
-- check.
--
-- So the tables are the **editing** surface and the bundle is the **wire**
-- surface. You add a roadmap by inserting rows - in the Supabase table editor,
-- from a script, from an admin page later - and `bundle_json` assembles the
-- document the app already knows how to read. The core is untouched.
--
-- ## Why the version is a hash and not a number
--
-- Same reason as the file server (`crates/server/src/content.rs`): nobody has
-- to remember to bump it. A version a human increments is a version that is
-- eventually wrong, and wrong here means clients caching a syllabus that has
-- changed underneath them. `bundle_index.version` is the sha256 of the exact
-- bytes served, so a client holding the version holds those bytes.
--
-- ## Reading is public. Writing is not.
--
-- A syllabus belongs to nobody and needs no account - that is why the file
-- server serves it unauthenticated. Row level security below allows `anon` to
-- SELECT and nothing else, so the publishable key in a shipped app can read
-- roadmaps and cannot change one.
--
-- Apply with:  psql "$DATABASE_URL" -f db/schema.sql

begin;

-- ---------------------------------------------------------------- bundles --

create table if not exists bundle (
    -- The filename the app fetches, e.g. 'study.json'. Kept as a name rather
    -- than an id because it is also the cache key on the device.
    name        text primary key,
    -- What this collection is, for a human reading the table.
    about       text not null default '',
    -- The content format the rows are written against. Bumping it means an
    -- older build refuses the bundle *whole* - see ADR-0034 before you do.
    format      integer not null default 1,
    updated_at  timestamptz not null default now()
);

-- --------------------------------------------------------------- concepts --

create table if not exists concept (
    -- `section/topic/concept`, lowercase, hyphens inside a segment. **Global
    -- and permanent**: this id is the join key between the syllabus, every
    -- user's op log and every archive ever exported.
    --
    -- Renaming one orphans every op that mentions it - the concept goes unlit
    -- and somebody's history silently detaches. There is no migration for
    -- content, because content is not versioned per user. Add a new id and
    -- leave the old one.
    id          text primary key,
    bundle      text not null references bundle(name) on delete cascade,
    -- What to call it. The core matches prose against this (ADR-0026), so it
    -- is not merely a display string.
    title       text not null,
    -- Anything else somebody might call it: 'bayes rule', 'hcf', 'nCr'.
    aliases     text[] not null default '{}',
    -- What the idea *is*, in a paragraph (ADR-0034). Plain prose, blank lines
    -- between paragraphs, no markup. Null is the ordinary case; the empty
    -- string is refused, so that absent and blank cannot mean the same thing.
    explanation text check (explanation is null or length(btrim(explanation)) > 0)
);

create index if not exists concept_bundle_idx on concept (bundle);

-- ------------------------------------------------------------------ edges --

create table if not exists edge (
    id       bigint generated always as identity primary key,
    bundle   text not null references bundle(name) on delete cascade,
    -- Reads as "**from** must be understood before **to**" for `requires`.
    from_id  text not null references concept(id) on delete cascade,
    to_id    text not null references concept(id) on delete cascade,
    kind     text not null check (kind in ('requires', 'part_of', 'example_of', 'contradicts')),
    -- The same edge twice is a content defect, not a stronger edge.
    unique (from_id, to_id, kind),
    -- A concept cannot require itself. Longer cycles are refused by the core
    -- at load, which is the only place that can see across bundles.
    check (from_id <> to_id)
);

create index if not exists edge_bundle_idx on edge (bundle);

-- ------------------------------------------------------------------ cards --

create table if not exists card (
    -- **Permanent, like a concept id**: it is what ties a question to the
    -- history of answering it. Change it and somebody's review history detaches
    -- from the card it belongs to.
    id       text primary key,
    bundle   text not null references bundle(name) on delete cascade,
    concept  text not null references concept(id) on delete cascade,
    prompt   text not null check (length(btrim(prompt)) > 0),
    answer   text not null check (length(btrim(answer)) > 0)
);

create index if not exists card_bundle_idx on card (bundle);
create index if not exists card_concept_idx on card (concept);

-- ------------------------------------------------------------------ exams --

-- One exam or roadmap: an *opinion about* the shared concepts, never a copy of
-- them (ADR-0003). This indirection is why GMAT, GRE and CAT cost roughly 1.3x
-- one exam instead of 3x, and why a corrected prerequisite reaches all of them
-- at once.
create table if not exists exam (
    id      text primary key,
    bundle  text not null references bundle(name) on delete cascade,
    -- What the picker shows. The core drops all three of these on purpose: it
    -- renders nothing, so a display name it only carried around would be a
    -- second source of truth about what an exam is called.
    name    text not null,
    blurb   text not null default '',
    -- Which shelf the picker files it under: 'Exams', 'Engineering', 'Life'.
    -- Authored, never derived (see `app/lib/screens/arrival.dart`), which is
    -- why it is a column rather than something computed from the bundle name.
    --
    -- Quoted because `group` is reserved in SQL. Named `group` anyway because
    -- the field in the bundle is `group`, and a column that had to be renamed
    -- on the way out is a place for the two to drift.
    --
    -- **This column was missing until 6 Sep 2026**, and nothing caught it: the
    -- core drops the field, so every test that compared the database against
    -- the files through the core saw two identical syllabuses while the
    -- database quietly filed all twenty-nine roadmaps under "More".
    "group" text not null default ''
);

-- For databases created before that column existed. `create table if not
-- exists` above does nothing to a table that is already there, so a schema file
-- meant to be re-run needs this to be the thing that actually applies.
alter table exam add column if not exists "group" text not null default '';

create table if not exists exam_concept (
    exam          text not null references exam(id) on delete cascade,
    concept       text not null references concept(id) on delete cascade,
    -- Four coarse bands, deliberately. Weighting is a judgement made from past
    -- papers, and false precision here invites false precision downstream.
    weight        text not null check (weight in ('rare', 'occasional', 'common', 'core')),
    -- Roughly how many of the last ten papers contained it. Zero means nobody
    -- counted, which ranks like `rare` and reads honestly.
    papers_in_ten smallint not null default 0 check (papers_in_ten between 0 and 10),
    formats       text[] not null default '{}',
    primary key (exam, concept)
);

create index if not exists exam_bundle_idx on exam (bundle);

-- ------------------------------------------------- the bundle, assembled --

-- Exactly the document `brain_load_content` reads.
--
-- `jsonb` rather than `json` on purpose: it normalises key order and
-- whitespace, so the same content always produces the same bytes and therefore
-- the same hash. A `json` column would change its version every time somebody
-- re-saved a row without editing it.
create or replace view bundle_json
    -- **Runs as the caller, not as the owner.** A view in Postgres 15+ is
    -- security definer by default, so it would read straight past row level
    -- security on the tables underneath it. That is harmless for content, which
    -- is public anyway - and it is a real leak on `reader_allowance` in
    -- accounts.sql, which is why both files set this rather than only the one
    -- that needs it. A rule applied inconsistently is a rule nobody can check.
    with (security_invoker = true)
as
select
    b.name,
    jsonb_build_object(
        'format', b.format,
        'about', b.about,
        'concepts', coalesce((
            -- `jsonb_strip_nulls` so an absent alias list or explanation is
            -- **omitted** rather than sent as null. The core reads either, but
            -- a bundle out of here should be the same shape as a hand-written
            -- one - otherwise the two drift and nobody can diff them.
            select jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
                       'id', concept.id,
                       'title', concept.title,
                       'aliases', case when cardinality(concept.aliases) > 0
                                       then to_jsonb(concept.aliases) end,
                       'explanation', concept.explanation))
                   order by concept.id)
            from concept where concept.bundle = b.name
        ), '[]'::jsonb),
        'edges', coalesce((
            select jsonb_agg(jsonb_build_object(
                       'from', edge.from_id, 'kind', edge.kind, 'to', edge.to_id)
                   order by edge.from_id, edge.to_id, edge.kind)
            from edge where edge.bundle = b.name
        ), '[]'::jsonb),
        'cards', coalesce((
            select jsonb_agg(jsonb_build_object(
                       'id', card.id, 'concept', card.concept,
                       'prompt', card.prompt, 'answer', card.answer)
                   order by card.id)
            from card where card.bundle = b.name
        ), '[]'::jsonb),
        'exams', coalesce((
            -- `jsonb_strip_nulls` for the same reason as concepts: a blank
            -- shelf is **omitted** rather than sent as an empty string, so a
            -- bundle out of here is the same shape as a hand-written one.
            select jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
                       'id', exam.id, 'name', exam.name, 'blurb', exam.blurb,
                       'group', case when exam."group" <> '' then exam."group" end,
                       'concepts', coalesce((
                           select jsonb_agg(jsonb_build_object(
                                      'concept', ec.concept,
                                      'weight', ec.weight,
                                      'papers_in_ten', ec.papers_in_ten,
                                      'formats', to_jsonb(ec.formats))
                                  order by ec.concept)
                           from exam_concept ec where ec.exam = exam.id
                       ), '[]'::jsonb)))
                   order by exam.id)
            from exam where exam.bundle = b.name
        ), '[]'::jsonb)
    ) as body
from bundle b;

-- What the app asks for first: what exists, and each one's version.
--
-- The same three fields the file server answers with, so the client cannot
-- tell which one it is talking to.
create or replace view bundle_index
    with (security_invoker = true)
as
select
    name,
    encode(sha256(convert_to(body::text, 'UTF8')), 'hex') as version,
    octet_length(convert_to(body::text, 'UTF8'))          as bytes
from bundle_json;

-- ------------------------------------ what a path needs, and the catalogue --

-- Which bundles each bundle leans on.
--
-- A bundle whose edges or overlays name a concept that lives in another bundle
-- needs that bundle loaded too, or the core would be handed half a graph and
-- the concept would arrive with no title and no prerequisites. ADR-0055.
create or replace view bundle_needs
    with (security_invoker = true)
as
select distinct e.bundle as bundle, c.bundle as needs
from edge e
join concept c on c.id in (e.from_id, e.to_id)
where c.bundle <> e.bundle
union
select distinct x.bundle, c.bundle
from exam_concept ec
join exam x on x.id = ec.exam
join concept c on c.id = ec.concept
where c.bundle <> x.bundle;

-- Every bundle a path needs, its own first, with the version the phone
-- compares against what it holds.
--
-- **Fetch by bundle, choose by path.** The unit a phone downloads is always a
-- whole bundle, because the core validates a bundle as a graph and a partial
-- one is a graph it has only seen half of. `union` rather than `union all`, so
-- two bundles that lean on each other end the walk instead of looping it.
create or replace view path_bundles
    with (security_invoker = true)
as
with recursive walk(exam, bundle) as (
    select id, bundle from exam
    union
    select w.exam, n.needs from walk w join bundle_needs n on n.bundle = w.bundle
)
select w.exam, w.bundle, i.version, i.bytes
from walk w
join bundle_index i on i.name = w.bundle;

-- The catalogue: every roadmap there is, with what a picker needs to draw its
-- row and what a phone needs to decide whether it already holds it. ADR-0055.
--
-- `bytes` is what following it from nothing would download. Most of it is
-- usually shared and already on the phone, which subtracts what it holds.
create or replace view roadmap_catalog
    with (security_invoker = true)
as
select
    x.id,
    x.name,
    x.blurb,
    x."group",
    x.bundle,
    (select count(*) from exam_concept ec where ec.exam = x.id) as concepts,
    (select coalesce(sum(p.bytes), 0) from path_bundles p where p.exam = x.id) as bytes
from exam x;

-- ------------------------------------------------------ who may read what --

alter table bundle       enable row level security;
alter table concept      enable row level security;
alter table edge         enable row level security;
alter table card         enable row level security;
alter table exam         enable row level security;
alter table exam_concept enable row level security;

-- A syllabus belongs to nobody. Anonymous read, and nothing else: no policy
-- grants insert, update or delete, so the key shipped in the app can read
-- roadmaps and cannot touch one. Editing goes through the service role, which
-- never leaves your machine or your CI.
do $$
declare t text;
begin
    foreach t in array array['bundle', 'concept', 'edge', 'card', 'exam', 'exam_concept']
    loop
        execute format('drop policy if exists %I on %I', t || '_read', t);
        execute format('create policy %I on %I for select using (true)', t || '_read', t);
    end loop;
end $$;

grant usage on schema public to anon, authenticated;
grant select on bundle, concept, edge, card, exam, exam_concept to anon, authenticated;
grant select on bundle_json, bundle_index, bundle_needs, path_bundles, roadmap_catalog
    to anon, authenticated;

commit;
