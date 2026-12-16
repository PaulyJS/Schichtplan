-- Schichtplan Update 3: Club-Wünsche
-- Wenn jemand in der App einen Club sucht, den wir noch nicht kennen, landet er hier.
-- Die tägliche Kontrolle liest die Tabelle und nimmt die Clubs in data/clubs.json auf.
-- Einmal im Supabase-Dashboard unter "SQL Editor" ausführen.
create table if not exists public.club_requests (
  id bigint generated always as identity primary key,
  name text not null check (char_length(name) between 2 and 80),
  city text check (city is null or char_length(city) <= 60),
  user_id uuid references auth.users(id) on delete set null,
  at timestamptz not null default now()
);
alter table public.club_requests enable row level security;
grant select, insert on public.club_requests to anon, authenticated;
drop policy if exists "club_requests anlegen" on public.club_requests;
create policy "club_requests anlegen" on public.club_requests for insert to anon, authenticated
  with check (user_id is null or user_id = auth.uid());
drop policy if exists "club_requests lesen" on public.club_requests;
create policy "club_requests lesen" on public.club_requests for select to anon, authenticated using (true);
