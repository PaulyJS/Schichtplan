-- ============================================================
-- Schichtplan – Update 2: eine DJ-Liste pro Nutzer
-- • Deine bisherige Basis-Liste wird zu DEINER Liste.
-- • Neue Nutzer bekommen beim Registrieren eine Kopie deiner aktuellen Liste.
-- • Nicht angemeldete Besucher sehen die App mit deiner Liste.
-- Einmal komplett im SQL Editor ausführen („Run“).
-- ============================================================

create or replace function public.admin_id() returns uuid
language sql stable security definer set search_path = public as $$
  select id from public.profiles where is_admin order by created_at limit 1
$$;
grant execute on function public.admin_id() to anon, authenticated;

-- Basis-Liste -> Liste des Admins
insert into public.djs (owner, name, aliases)
  select public.admin_id(), name, aliases from public.djs where owner is null
  on conflict do nothing;
delete from public.djs where owner is null;

-- Neue Konten: Profil anlegen und Kopie der Admin-Liste bekommen
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare first_user boolean;
begin
  select not exists (select 1 from public.profiles) into first_user;
  insert into public.profiles (id, name, is_admin)
  values (new.id, coalesce(nullif(new.raw_user_meta_data->>'name',''), split_part(new.email,'@',1)), first_user);
  if first_user then
    insert into public.marks (user_id, kind, ref, status)
      select new.id, kind, ref, status from public.seed_marks on conflict do nothing;
    update public.djs set owner = new.id where owner is null;
  else
    insert into public.djs (owner, name, aliases)
      select new.id, name, aliases from public.djs where owner = public.admin_id()
      on conflict do nothing;
  end if;
  return new;
end $$;

-- Regeln: jeder liest und ändert nur seine eigene Liste; Gäste sehen die Admin-Liste
drop policy if exists "djs lesen" on public.djs;
create policy "djs lesen" on public.djs for select to anon, authenticated
  using (owner = auth.uid() or (auth.uid() is null and owner = public.admin_id()));
drop policy if exists "djs anlegen" on public.djs;
create policy "djs anlegen" on public.djs for insert to authenticated with check (owner = auth.uid());
drop policy if exists "djs aendern" on public.djs;
create policy "djs aendern" on public.djs for update to authenticated using (owner = auth.uid()) with check (owner = auth.uid());
drop policy if exists "djs loeschen" on public.djs;
create policy "djs loeschen" on public.djs for delete to authenticated using (owner = auth.uid());

-- Kontrolle: Anzahl DJs pro Person
select p.name, p.is_admin, count(d.id) as djs
from public.profiles p left join public.djs d on d.owner = p.id
group by p.name, p.is_admin, p.created_at order by p.created_at;
