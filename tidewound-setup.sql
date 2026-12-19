-- Tidewound cloud saves: each signed-in player can read and change only their own save.
-- Paste all of this into Supabase: SQL Editor > New query > Run. It's safe to run more than once
-- Run it in Tidewound's own Supabase project, not the reading shelf's.
create table if not exists public.tidewound (
  user_id uuid primary key references auth.users(id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
alter table public.tidewound enable row level security;

do $$ declare p record; begin
  for p in select policyname from pg_policies where schemaname = 'public' and tablename = 'tidewound' loop
    execute format('drop policy %I on public.tidewound', p.policyname);
  end loop;
end $$;
create policy tidewound_select_own on public.tidewound for select to authenticated using (auth.uid() = user_id);
create policy tidewound_insert_own on public.tidewound for insert to authenticated with check (auth.uid() = user_id);
create policy tidewound_update_own on public.tidewound for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy tidewound_delete_own on public.tidewound for delete to authenticated using (auth.uid() = user_id);

revoke all on public.tidewound from anon;
grant select, insert, update, delete on public.tidewound to authenticated;

-- check: this should say true and list the four rules above
select (select relrowsecurity from pg_class where oid = 'public.tidewound'::regclass) as row_security_on,
       string_agg(policyname, ', ') as rules
from pg_policies where schemaname = 'public' and tablename = 'tidewound';
