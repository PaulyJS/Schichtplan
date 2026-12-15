# Schichtplan

Rave-Schichtplan der Crew: Club-Events, Festivals und Line-up-Ankündigungen für Hard Techno, Bounce, Groove und Trance in Europa.

**App:** https://paulyjs.github.io/Schichtplan/

## Aufbau

| Teil | Wo | Wer schreibt |
|---|---|---|
| App (`index.html`, Icons, `sw.js`) | dieses Repository, ausgeliefert über GitHub Pages | Pauly (über Claude) |
| Öffentliche Daten (`data/events.json`, `festivals.json`, `news.json`, `meta.json`) | dieses Repository | tägliche Kontrolle von Claude, 07:17 |
| Persönliches (DJ-Listen, Schichten, Profile) | Supabase, geschützt per Login und Row Level Security | jeder Nutzer selbst |
| `data/crew-djs.json` (nur DJ-Namen aller Nutzer) | dieses Repository | GitHub Action „Crew-DJs exportieren“, täglich |

Die App funktioniert ohne Claude: Fällt die tägliche Kontrolle aus, bleiben alle Daten und Funktionen erhalten, es kommen nur keine neuen Events dazu.

## Einrichtung

1. `supabase.sql`, danach `supabase-fix-1.sql` und `supabase-update-2.sql` nacheinander im Supabase SQL Editor ausführen.
2. Supabase → Authentication → Sign In / Providers → Email: „Confirm email“ ausschalten.
3. Supabase → Authentication → URL Configuration: Site URL `https://paulyjs.github.io/Schichtplan/`.
4. GitHub → Settings → Pages: „Deploy from a branch“, Branch `main`, Ordner `/ (root)`.
5. Das erste Konto, das sich anmeldet, wird Admin. Seine DJ-Liste ist die Startliste für alle neuen Nutzer und das, was Gäste ohne Login sehen.
