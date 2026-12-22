-- Tidewound Endless Trench: friends' best depths.
-- Paste all of this into Supabase: SQL Editor > New query > Run. It's safe to run more than once.
-- Run it in Tidewound's own Supabase project (the same one as the cloud save and the daily dive).
-- It needs the daily dive SQL (tidewound-daily.sql) to have been run first, for names and friend codes.

create table if not exists public.tw_trench (
  user_id uuid primary key references auth.users(id) on delete cascade,
  depth int not null default 0,
  diver text not null default 'wren',
  updated_at timestamptz not null default now()
);
alter table public.tw_trench enable row level security;
revoke all on public.tw_trench from anon, authenticated;

-- Save a trench dive. Only your best depth is kept.
create or replace function public.tw_trench_submit(p_depth int, p_diver text)
returns void language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); d int := greatest(0, least(coalesce(p_depth, 0), 999));
begin
  if me is null then raise exception 'Please sign in first'; end if;
  perform public.tw_profile(null);
  insert into public.tw_trench(user_id, depth, diver) values (me, d, left(coalesce(p_diver, 'wren'), 12))
  on conflict (user_id) do update set depth = excluded.depth, diver = excluded.diver, updated_at = now()
  where public.tw_trench.depth < excluded.depth;
end $$;

-- Best depths for you and your friends, deepest first.
create or replace function public.tw_trench_board()
returns table(name text, diver text, depth int, me boolean)
language sql security definer set search_path = public as $$
  select p.name, t.diver, t.depth, t.user_id = auth.uid()
  from public.tw_trench t join public.tw_players p on p.user_id = t.user_id
  where t.user_id = auth.uid() or t.user_id in (select friend_id from public.tw_friends where user_id = auth.uid())
  order by t.depth desc limit 50
$$;

revoke all on function public.tw_trench_submit(int, text), public.tw_trench_board() from public, anon;
grant execute on function public.tw_trench_submit(int, text), public.tw_trench_board() to authenticated;

-- check: this should show tw_trench with row security on
select relname, relrowsecurity from pg_class where relname = 'tw_trench';
