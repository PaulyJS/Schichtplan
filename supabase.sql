-- ============================================================
-- SCHICHTPLAN – Datenbank-Setup für Supabase
-- Einmal komplett im SQL Editor ausführen („Run“).
-- ============================================================

-- Profile: Name für die Crew-Anzeige, Admin-Kennzeichen
create table if not exists public.profiles (
  id uuid primary key references auth.users on delete cascade,
  name text not null default '',
  is_admin boolean not null default false,
  created_at timestamptz not null default now()
);

-- DJs: owner = NULL  -> Basis-Liste (nur Admin bearbeitet, alle nutzen sie)
--      owner = Nutzer -> eigene Zusatz-DJs dieses Nutzers
create table if not exists public.djs (
  id bigint generated always as identity primary key,
  owner uuid references auth.users on delete cascade,
  name text not null,
  aliases text[] not null default '{}',
  created_at timestamptz not null default now()
);
create unique index if not exists djs_unique_name
  on public.djs (coalesce(owner, '00000000-0000-0000-0000-000000000000'::uuid), lower(name));

-- Schichten (Merkliste) je Nutzer
create table if not exists public.marks (
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  kind text not null check (kind in ('event','festival')),
  ref text not null,
  status text not null check (status in ('int','tix','war')),
  at timestamptz not null default now(),
  primary key (user_id, kind, ref)
);

-- Startwerte für deine bisherigen Schichten (gehen beim ersten Login an dich)
create table if not exists public.seed_marks (kind text, ref text, status text);
revoke all on public.seed_marks from anon, authenticated;

-- Hilfsfunktion: ist der angemeldete Nutzer Admin?
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select is_admin from public.profiles where id = auth.uid()), false)
$$;

-- Neues Konto -> Profil anlegen. Das ALLERERSTE Konto wird Admin
-- und bekommt die bisherigen Schichten.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare first_user boolean;
begin
  select not exists (select 1 from public.profiles) into first_user;
  insert into public.profiles (id, name, is_admin)
  values (new.id, coalesce(nullif(new.raw_user_meta_data->>'name',''), split_part(new.email,'@',1)), first_user);
  if first_user then
    insert into public.marks (user_id, kind, ref, status)
      select new.id, kind, ref, status from public.seed_marks
      on conflict do nothing;
  end if;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- Zugriffsregeln (Row Level Security) ----------
alter table public.profiles enable row level security;
alter table public.djs enable row level security;
alter table public.marks enable row level security;

drop policy if exists "profiles lesen" on public.profiles;
create policy "profiles lesen" on public.profiles for select to authenticated using (true);
drop policy if exists "eigenes profil" on public.profiles;
create policy "eigenes profil" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
revoke update on public.profiles from authenticated;
grant update (name) on public.profiles to authenticated;

drop policy if exists "djs lesen" on public.djs;
create policy "djs lesen" on public.djs for select to anon, authenticated
  using (owner is null or owner = auth.uid());
drop policy if exists "djs anlegen" on public.djs;
create policy "djs anlegen" on public.djs for insert to authenticated
  with check (owner = auth.uid() or (owner is null and public.is_admin()));
drop policy if exists "djs aendern" on public.djs;
create policy "djs aendern" on public.djs for update to authenticated
  using (owner = auth.uid() or (owner is null and public.is_admin()))
  with check (owner = auth.uid() or (owner is null and public.is_admin()));
drop policy if exists "djs loeschen" on public.djs;
create policy "djs loeschen" on public.djs for delete to authenticated
  using (owner = auth.uid() or (owner is null and public.is_admin()));

-- Schichten: die Crew sieht, wer wohin geht; ändern nur die eigenen
drop policy if exists "marks lesen" on public.marks;
create policy "marks lesen" on public.marks for select to authenticated using (true);
drop policy if exists "marks eigene" on public.marks;
create policy "marks eigene" on public.marks for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Für die tägliche Kontrolle: alle DJ-Namen (ohne Nutzerdaten), öffentlich lesbar
create or replace function public.crew_dj_names()
returns table (name text, aliases text[], fans integer)
language sql stable security definer set search_path = public as $$
  select n.name,
         coalesce((select array_agg(distinct a) from public.djs d2, unnest(d2.aliases) a where lower(d2.name) = n.k), '{}'::text[]) as aliases,
         n.fans
  from (select lower(name) as k, min(name) as name, count(distinct coalesce(owner::text, 'basis'))::int as fans
        from public.djs group by lower(name)) n
  order by n.name
$$;
grant execute on function public.crew_dj_names() to anon, authenticated;

-- Für die tägliche Kontrolle: welche Events/Festivals jemand vorgemerkt hat (nur Anzahl, keine Namen)
create or replace function public.crew_marked()
returns table (kind text, ref text, people integer)
language sql stable security definer set search_path = public as $$
  select kind, ref, count(*)::int from public.marks where status in ('int','tix') group by kind, ref order by 1, 2
$$;
grant execute on function public.crew_marked() to anon, authenticated;

-- Zugriffsrechte für die App
grant select on public.djs to anon, authenticated;
grant insert, update, delete on public.djs to authenticated;
grant select, insert, update, delete on public.marks to authenticated;
grant select on public.profiles to authenticated;
grant update (name) on public.profiles to authenticated;
grant usage, select on all sequences in schema public to authenticated;


-- ---------- Startdaten ----------
insert into public.djs (owner, name, aliases)
select null, v.name, v.aliases from (values
  ('22 Interns', '{}'::text[]),
  ('Achim Feuervogel', array['DJ Achim Feuervogel']::text[]),
  ('ADB', '{}'::text[]),
  ('Adrián Mills', array['Adrian Mills','2High']::text[]),
  ('Afem Syko', '{}'::text[]),
  ('ALT8', array['Alt8']::text[]),
  ('Always 8:15', '{}'::text[]),
  ('Amazingblaze', '{}'::text[]),
  ('Amøn', array['AMON','Amon','AMØN']::text[]),
  ('Arman John', '{}'::text[]),
  ('August Kind', '{}'::text[]),
  ('Ben Gold', '{}'::text[]),
  ('Ben Techy', '{}'::text[]),
  ('Benleh', '{}'::text[]),
  ('Benwal', '{}'::text[]),
  ('BNZN', '{}'::text[]),
  ('Bruno Brero', '{}'::text[]),
  ('Callush', array['CALLUSH']::text[]),
  ('Cara Elizabeth', '{}'::text[]),
  ('Chris Stussy', array['Chris Stassy']::text[]),
  ('Cleopard2000', '{}'::text[]),
  ('Cloudy', '{}'::text[]),
  ('D4N', '{}'::text[]),
  ('Dave75', '{}'::text[]),
  ('David Strasser', '{}'::text[]),
  ('DICE', '{}'::text[]),
  ('DJ_Dave', '{}'::text[]),
  ('DJ Dings', '{}'::text[]),
  ('DJ Dreckisch', array['DJ DRECKISCH']::text[]),
  ('DJ Heartstring', '{}'::text[]),
  ('DJ Sonnenbrand', '{}'::text[]),
  ('dj try', array['DJ Try','DJ Try (US)','DJ TRY']::text[]),
  ('DVAID', '{}'::text[]),
  ('George Radsport', array['George Radhaus','GEORGE aka DR.RADSPORT','Dr. Radsport','GEORGE RADSPORT']::text[]),
  ('GIØ', array['GIØ (1)']::text[]),
  ('Grand V', '{}'::text[]),
  ('Gusta', '{}'::text[]),
  ('HANÀ', array['HANA','Hana']::text[]),
  ('HiTMiLØW', '{}'::text[]),
  ('HOTBOI2300', '{}'::text[]),
  ('HURTS', '{}'::text[]),
  ('Idemi', '{}'::text[]),
  ('Inverted', '{}'::text[]),
  ('Janis Zielinski', '{}'::text[]),
  ('Jim Jonathan', '{}'::text[]),
  ('JOKESONYOU', '{}'::text[]),
  ('JOR', '{}'::text[]),
  ('Kamäleon', array['Kamaeleon']::text[]),
  ('Kander', '{}'::text[]),
  ('Kellar', '{}'::text[]),
  ('KETTAMA', '{}'::text[]),
  ('KIKI', '{}'::text[]),
  ('Klangkuenstler', array['Klangkünstler']::text[]),
  ('Kø:lab', array['Ko:lab','KØLAB','KOLAB','KØ:LAB']::text[]),
  ('Kobosil', '{}'::text[]),
  ('KODA', '{}'::text[]),
  ('KUKO', '{}'::text[]),
  ('LEVT', '{}'::text[]),
  ('Linds', '{}'::text[]),
  ('Lukas Meunier', '{}'::text[]),
  ('Madpace', '{}'::text[]),
  ('Malugi', '{}'::text[]),
  ('Matty Ralph', '{}'::text[]),
  ('MCR-T', '{}'::text[]),
  ('Michel Ange', '{}'::text[]),
  ('Mika Heggemann', '{}'::text[]),
  ('Mischluft', '{}'::text[]),
  ('MRD', '{}'::text[]),
  ('Nachtwasser', '{}'::text[]),
  ('Nikolina', '{}'::text[]),
  ('Noimage', '{}'::text[]),
  ('NYCO', array['Nyco (FR)','Nyco']::text[]),
  ('ozzwald', '{}'::text[]),
  ('Pagan', '{}'::text[]),
  ('Paraçek', array['Paracek','PARAÇEK']::text[]),
  ('Partiboi69', '{}'::text[]),
  ('Pegassi', '{}'::text[]),
  ('PRADA2000', '{}'::text[]),
  ('PRAKAS', '{}'::text[]),
  ('Resa Utopica', '{}'::text[]),
  ('Schak', '{}'::text[]),
  ('Serafina', '{}'::text[]),
  ('SMVGGLERS', '{}'::text[]),
  ('snoritz', '{}'::text[]),
  ('Somewhen', '{}'::text[]),
  ('Southstar', '{}'::text[]),
  ('Stef de Haan', '{}'::text[]),
  ('STONY HAWK', '{}'::text[]),
  ('SUITSIDE', '{}'::text[]),
  ('SWIM', '{}'::text[]),
  ('t e s t p r e s s', array['testpress','Testpress','TESTPRESS']::text[]),
  ('Tim Rausch', '{}'::text[]),
  ('Trance Mums', '{}'::text[]),
  ('Trancemaster Krause', '{}'::text[]),
  ('two girls one mom', array['Two Girls One Mom']::text[]),
  ('TWOFACED', '{}'::text[]),
  ('Ueberrest', array['Überrest','ÜBERREST']::text[]),
  ('WILDERÍCH', '{}'::text[]),
  ('X CLUB.', '{}'::text[]),
  ('zwilling.', '{}'::text[])
) as v(name, aliases)
on conflict do nothing;

insert into public.seed_marks (kind, ref, status) values
  ('festival', '240-back-home', 'int'),
  ('festival', '44-festival', 'int'),
  ('festival', 'airbeat-one', 'int'),
  ('festival', 'copenhagen-distortion', 'int'),
  ('festival', 'dour-festival', 'int'),
  ('festival', 'echelon-festival', 'int'),
  ('festival', 'ferra-festival', 'int'),
  ('festival', 'hive-festival', 'int'),
  ('festival', 'kappa-futurfestival', 'int'),
  ('festival', 'nibirii-festival', 'int'),
  ('festival', 'pollerwiesen-festival', 'int'),
  ('festival', 'rheingrun-x-teletech', 'int'),
  ('festival', 'sea-you-festival', 'int'),
  ('festival', 'shifted-festival', 'int'),
  ('festival', 'sonne-mond-sterne', 'int'),
  ('festival', 'terminal-v', 'int'),
  ('festival', 'verknipt-festival', 'int'),
  ('festival', 'verknipt-germany-open-air', 'int'),
  ('festival', 'world-club-dome', 'int');
