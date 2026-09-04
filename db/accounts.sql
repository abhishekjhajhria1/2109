-- Readers, what they are entitled to, and what they used.
--
-- Apply *after* schema.sql:  psql "$DATABASE_URL" -f db/accounts.sql
--
-- ## Credentials are not in here, deliberately
--
-- Supabase Auth owns `auth.users` - password hashing, reset, email
-- verification, session expiry, refresh tokens. All four are things
-- `crates/server/src/accounts.rs` does not have and the startup banner admits
-- to. Everything below hangs off `auth.uid()` and stores no password, no email
-- and no token.
--
-- ## What is stored about a person, in full
--
-- Three things, and nothing else:
--
--   1. **Entitlement** - their tier and when they signed up. This is the one
--      fact about a reader the reader must not be able to assert (ADR-0022),
--      which is exactly why it lives server-side rather than as an op.
--   2. **Minutes** - how long they had the app open, per day, as a count.
--   3. **Counters** - how many cards they answered and pages they read, per
--      day, as counts.
--
-- **Not stored:** which concepts they know, what they got wrong, what they
-- captured, what they read. That is the op log, it is a portrait of somebody's
-- mind, and it stays on their phone until sync is built and they ask for it.
-- The three above are enough to answer "is anybody using this and does the
-- limit bite", which is the only question this table exists for.
--
-- ## The limit, and why it is the shape it is
--
-- **Breadth is capped. Depth never is.**
--
-- A free reader holds 3 roadmaps at once; in their first week, 9 - the 300%
-- that was asked for. Swapping is free and unlimited: dropping one gives the
-- slot back immediately, and dropping never loses history, because the op log
-- keeps every card ever answered (ADR-0023).
--
-- What is **never** capped: reviews, cards per day, minutes, or reading
-- anything already in scope. Telling somebody who sat down to study that they
-- have studied enough today is the exact wall this product exists to remove,
-- and it would be the first thing a competitor quotes. The ceiling has to be
-- felt where it is honest - *how many subjects you can juggle* - and 29 open
-- roadmaps was never a study plan anyway.
--
-- The first week is generous because week one is when somebody is deciding
-- whether this is for them, and a person who has met nine roadmaps knows what
-- they would be paying for. It narrows on day eight to something that is still
-- a real product on its own.

begin;

-- ------------------------------------------------------------- entitlement --

create table if not exists reader (
    -- The Supabase Auth user. Deleting the account deletes this row and
    -- everything hanging off it.
    id            uuid primary key references auth.users(id) on delete cascade,
    -- 'free' or 'pro'. **Never writable by the reader** - no policy below grants
    -- update, so it changes through the service role only: an operator by hand
    -- today, a payment webhook later. A tier a client could set is a free
    -- upgrade for anybody who reads the schema.
    tier          text not null default 'free' check (tier in ('free', 'pro')),
    -- When the trial started. Set once, on first sight, and never moved -
    -- otherwise reinstalling restarts the generous week forever.
    first_seen_at timestamptz not null default now(),
    created_at    timestamptz not null default now()
);

-- How many roadmaps somebody may hold at once.
--
-- A view rather than a column, because it is *derived* - from the tier and the
-- clock - and a stored copy would be wrong the morning the week ends, silently,
-- for everybody.
create or replace view reader_allowance
    -- **Without this, every reader sees every other reader's row.** A view is
    -- security definer by default in Postgres 15+, so it reads past the
    -- `id = auth.uid()` policy on `reader` and returns the whole table to
    -- anybody who selects from it - tier, signup date, the lot. `security
    -- invoker` runs it as the caller, so the policy applies and somebody asking
    -- for their allowance gets exactly one row: their own.
    with (security_invoker = true)
as
select
    r.id,
    r.tier,
    r.first_seen_at,
    (now() < r.first_seen_at + interval '7 days') as in_first_week,
    case
        when r.tier = 'pro' then 2147483647          -- effectively no ceiling
        when now() < r.first_seen_at + interval '7 days' then 9
        else 3
    end as roadmaps_allowed,
    greatest(
        0,
        ceil(extract(epoch from (r.first_seen_at + interval '7 days' - now())) / 86400)
    )::int as trial_days_left
from reader r;

-- ------------------------------------------------------------------ scope --

-- Which roadmaps a reader currently holds.
--
-- The op log is still the source of truth on the device - `ExamChosen` and
-- `ExamDropped` are ops and stay ops. This is the **enforceable** copy, so the
-- ceiling is a fact on a server rather than a number a client agreed to.
create table if not exists reader_roadmap (
    reader   uuid not null references reader(id) on delete cascade,
    roadmap  text not null references exam(id) on delete cascade,
    added_at timestamptz not null default now(),
    primary key (reader, roadmap)
);

-- Refuses the one past the allowance.
--
-- In the database rather than in the app, because a limit the client checks is
-- a limit the client can be talked out of. The app checks it too, so the row is
-- greyed out before it is tapped - but that check is a courtesy and this one is
-- the answer.
create or replace function enforce_roadmap_allowance() returns trigger as $$
declare
    held    integer;
    allowed integer;
begin
    select count(*) into held from reader_roadmap where reader = new.reader;
    select roadmaps_allowed into allowed from reader_allowance where id = new.reader;

    if allowed is null then
        raise exception 'no such reader';
    end if;

    if held >= allowed then
        -- Named so a surface can catch this one specifically and say something
        -- useful, rather than showing a database error to somebody who just
        -- wanted to learn Python.
        raise exception 'roadmap_allowance_reached: holding % of %', held, allowed
            using errcode = 'check_violation';
    end if;

    return new;
end $$ language plpgsql security definer set search_path = public;

drop trigger if exists reader_roadmap_allowance on reader_roadmap;
create trigger reader_roadmap_allowance
    before insert on reader_roadmap
    for each row execute function enforce_roadmap_allowance();

-- ------------------------------------------------------------------ usage --

-- One row per reader per day. **Counts only.**
--
-- Per day rather than per event, so the table stays small forever and so it
-- cannot become a timeline of somebody's evenings. A row says "on the 4th they
-- had it open 25 minutes and answered 40 cards", which answers every question
-- worth asking here and none of the ones that are not ours to ask.
create table if not exists reader_day (
    reader    uuid not null references reader(id) on delete cascade,
    -- The reader's own local date, sent by the client. Their Tuesday, not UTC's.
    on_date   date not null,
    minutes   integer not null default 0 check (minutes >= 0),
    reviews   integer not null default 0 check (reviews >= 0),
    pages     integer not null default 0 check (pages >= 0),
    primary key (reader, on_date)
);

-- Adds to today rather than replacing it, so a client that reports twice, or
-- reports after a crash, does not lose what came before.
create or replace function note_usage(
    on_date date, add_minutes integer, add_reviews integer, add_pages integer
) returns void as $$
begin
    insert into reader (id) values (auth.uid()) on conflict (id) do nothing;

    insert into reader_day (reader, on_date, minutes, reviews, pages)
    values (auth.uid(), on_date,
            greatest(0, add_minutes), greatest(0, add_reviews), greatest(0, add_pages))
    on conflict (reader, on_date) do update set
        minutes = reader_day.minutes + greatest(0, excluded.minutes),
        reviews = reader_day.reviews + greatest(0, excluded.reviews),
        pages   = reader_day.pages   + greatest(0, excluded.pages);
end $$ language plpgsql security definer set search_path = public;

-- ------------------------------------------------------ who may read what --

alter table reader         enable row level security;
alter table reader_roadmap enable row level security;
alter table reader_day     enable row level security;

-- **Your own row and nobody else's**, in every direction.
drop policy if exists reader_self on reader;
create policy reader_self on reader
    for select using (id = auth.uid());

-- A reader may create their own row on first launch, and that is all: no
-- update policy exists, so `tier` and `first_seen_at` cannot be moved by the
-- person they describe.
drop policy if exists reader_insert_self on reader;
create policy reader_insert_self on reader
    for insert with check (id = auth.uid());

drop policy if exists reader_roadmap_self on reader_roadmap;
create policy reader_roadmap_self on reader_roadmap
    for all using (reader = auth.uid()) with check (reader = auth.uid());

drop policy if exists reader_day_self on reader_day;
create policy reader_day_self on reader_day
    for select using (reader = auth.uid());

grant select on reader, reader_allowance to authenticated;
grant insert on reader to authenticated;
grant select, insert, delete on reader_roadmap to authenticated;
grant select on reader_day to authenticated;
grant execute on function note_usage(date, integer, integer, integer) to authenticated;

commit;
