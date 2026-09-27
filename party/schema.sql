-- The party host's database (ADR-0096): Cloudflare D1, free tier.
--
--   npx wrangler d1 execute 11x-party --remote --file party/schema.sql
--
-- (`stand-up.cjs` runs this for you.) Safe to run again: every statement is
-- `if not exists`.
--
-- ## What is stored about a person, in full
--
-- Their email (so a new phone can sign in as them), their party key's public
-- half, when the account was made, the names they chose to offer the people
-- they study with, who those people are, and boxes sealed on their phone that
-- this host cannot open, each with the day it was sealed. **Nothing they
-- study, nothing countable, and no email of anybody else's.**

create table if not exists reader (
    -- Random, 16 bytes as hex. Never the email.
    id       text primary key,
    -- Lowercased. Used to sign in and for nothing else; never shown to anyone.
    email    text not null unique,
    -- The party key's public half, 64 hex. Null until the phone sends it.
    public   text,
    created  integer not null
);

-- One sign-in in flight per address. The code is kept only as a hash.
create table if not exists sign_in (
    email       text primary key,
    code_hash   text not null,
    expires     integer not null,
    tries       integer not null default 0,
    -- The hour the last codes went out, and how many: five an hour at most.
    sent_hour   integer not null,
    sent_count  integer not null
);

-- A signed-in phone. The token is kept only as a hash.
create table if not exists session (
    token_hash  text primary key,
    reader      text not null,
    created     integer not null
);

-- A code somebody can enter. 'pair' and 'guardian' are used once; 'group'
-- until it runs out.
create table if not exists invite (
    code     text primary key,
    owner    text not null,
    kind     text not null check (kind in ('pair', 'guardian', 'group')),
    -- The group, for kind 'group'.
    circle   text,
    -- What the owner offered to be called.
    name     text not null,
    expires  integer not null
);

-- A group. Named "circle" because "group" is a word SQL keeps for itself.
create table if not exists circle (
    id       text primary key,
    name     text not null,
    created  integer not null
);

create table if not exists member (
    circle  text not null,
    reader  text not null,
    -- What this member offered the group to call them.
    name    text not null,
    primary key (circle, reader)
);

-- One reader sharing with another: `owner`'s boxes may be sealed for, and
-- collected by, `partner`. A pair is two links; a guardian one.
create table if not exists link (
    owner         text not null,
    partner       text not null,
    -- What each offered to be called, so each phone can name the other.
    owner_name    text not null,
    partner_name  text not null,
    -- 'pair', 'guardian', or the group it came from.
    via           text not null,
    since         integer not null,
    primary key (owner, partner)
);
create index if not exists link_by_partner on link (partner);

-- A box: what `owner` shares, sealed on their phone for `partner` alone.
create table if not exists box (
    owner    text not null,
    partner  text not null,
    sealed   text not null,
    -- The day it was sealed, as the owner's phone saw it: the only liveness
    -- there is, and no finer than a day.
    day      text not null,
    primary key (owner, partner)
);
create index if not exists box_by_partner on box (partner);
