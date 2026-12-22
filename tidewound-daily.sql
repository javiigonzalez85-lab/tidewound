-- Tidewound daily dive: friend codes and friends' daily scores.
-- Paste all of this into Supabase: SQL Editor > New query > Run. It's safe to run more than once.
-- Run it in Tidewound's own Supabase project (the same one as the cloud save), not the reading shelf's.

create table if not exists public.tw_players (
  user_id uuid primary key references auth.users(id) on delete cascade,
  name text not null default 'Diver',
  code text not null unique,
  created_at timestamptz not null default now()
);
create table if not exists public.tw_friends (
  user_id uuid not null references auth.users(id) on delete cascade,
  friend_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, friend_id)
);
create table if not exists public.tw_daily (
  day date not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  diver text not null,
  ch int not null,
  depth int not null,
  score int not null,
  win boolean not null default false,
  created_at timestamptz not null default now(),
  primary key (day, user_id)
);

-- Row level security on, and no direct access: the game only talks to the functions below.
alter table public.tw_players enable row level security;
alter table public.tw_friends enable row level security;
alter table public.tw_daily enable row level security;
revoke all on public.tw_players, public.tw_friends, public.tw_daily from anon, authenticated;

-- Your own name and friend code (makes them the first time). Pass a name to change it.
create or replace function public.tw_profile(p_name text default null)
returns json language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); r public.tw_players; c text;
begin
  if me is null then raise exception 'Please sign in first'; end if;
  select * into r from public.tw_players where user_id = me;
  if not found then
    loop
      c := upper(substr(translate(md5(random()::text || clock_timestamp()::text), '01', ''), 1, 6));
      exit when length(c) = 6 and not exists (select 1 from public.tw_players where code = c);
    end loop;
    insert into public.tw_players(user_id, name, code) values (me, 'Diver ' || substr(c, 1, 3), c) returning * into r;
  end if;
  if p_name is not null and length(btrim(p_name)) between 2 and 16 then
    update public.tw_players set name = btrim(p_name) where user_id = me returning * into r;
  end if;
  return json_build_object('name', r.name, 'code', r.code);
end $$;

-- Add a friend by their code. Friends are added both ways.
create or replace function public.tw_add_friend(p_code text)
returns json language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); f public.tw_players;
begin
  if me is null then raise exception 'Please sign in first'; end if;
  select * into f from public.tw_players where code = upper(btrim(p_code));
  if not found then raise exception 'No diver has that code'; end if;
  if f.user_id = me then raise exception 'That is your own code'; end if;
  insert into public.tw_friends(user_id, friend_id) values (me, f.user_id), (f.user_id, me) on conflict do nothing;
  return json_build_object('name', f.name);
end $$;

-- Post today's score. Only the first score of the day counts.
create or replace function public.tw_submit(p_day date, p_diver text, p_ch int, p_depth int, p_score int, p_win boolean)
returns void language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'Please sign in first'; end if;
  if p_day < current_date - 1 or p_day > current_date + 1 then raise exception 'That day is closed'; end if;
  perform public.tw_profile(null);
  insert into public.tw_daily(day, user_id, diver, ch, depth, score, win)
  values (p_day, me, left(p_diver, 12), greatest(1, least(p_ch, 4)), greatest(0, least(p_depth, 20)), greatest(0, least(p_score, 5000)), coalesce(p_win, false))
  on conflict (day, user_id) do nothing;
end $$;

-- Today's scores for you and your friends, best first.
create or replace function public.tw_board(p_day date)
returns table(name text, diver text, ch int, depth int, score int, win boolean, me boolean)
language sql security definer set search_path = public as $$
  select p.name, d.diver, d.ch, d.depth, d.score, d.win, d.user_id = auth.uid()
  from public.tw_daily d join public.tw_players p on p.user_id = d.user_id
  where d.day = p_day and (d.user_id = auth.uid() or d.user_id in (select friend_id from public.tw_friends where user_id = auth.uid()))
  order by d.score desc limit 50
$$;

-- Your friends, for the list on the daily screen.
create or replace function public.tw_friend_list()
returns table(name text) language sql security definer set search_path = public as $$
  select p.name from public.tw_friends f join public.tw_players p on p.user_id = f.friend_id where f.user_id = auth.uid() order by p.name
$$;

revoke all on function public.tw_profile(text), public.tw_add_friend(text), public.tw_submit(date, text, int, int, int, boolean), public.tw_board(date), public.tw_friend_list() from public, anon;
grant execute on function public.tw_profile(text), public.tw_add_friend(text), public.tw_submit(date, text, int, int, int, boolean), public.tw_board(date), public.tw_friend_list() to authenticated;

-- check: this should list the three tables with row security on
select relname, relrowsecurity from pg_class where relname in ('tw_players', 'tw_friends', 'tw_daily');
