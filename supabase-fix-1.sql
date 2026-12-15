-- Schichtplan – Nachtrag 1: Zugriffsrechte für die App freigeben
-- (neue Supabase-Projekte geben neue Tabellen nicht mehr automatisch frei)
grant usage on schema public to anon, authenticated;
grant select on public.djs to anon, authenticated;
grant insert, update, delete on public.djs to authenticated;
grant select, insert, update, delete on public.marks to authenticated;
grant select on public.profiles to authenticated;
grant update (name) on public.profiles to authenticated;
grant usage, select on all sequences in schema public to authenticated;

-- Kontrolle: so sollte dein Profil aussehen (is_admin = true)
select name, is_admin, (select count(*) from public.marks where user_id = profiles.id) as schichten
from public.profiles order by created_at;
