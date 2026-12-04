---
applyTo: "supabase/**"
---
# Datenbank: Migrationen, Fachregeln, pgTAP-Tests

## Migrationen
- Neue Migration nur mit `npx supabase migration new <name>` anlegen.
- Gemergte Migrationen nie ändern; Korrekturen als neue Migration.
- Jede neue Tabelle: `alter table ... enable row level security;` und
  ausdrückliche Policies. `revoke all ... from anon, authenticated;` und dann
  nur die nötigen Rechte vergeben (bei Bedarf spaltenweise).
- Funktionen mit `security definer` immer mit `set search_path = ''` und
  voll qualifizierten Namen (`public.tabelle`).
- Trigger- und Hilfsfunktionen, die nicht per RPC aufgerufen werden sollen:
  `revoke execute ... from public, anon, authenticated;` – sonst sind sie über
  PostgREST für eingeloggte Nutzer aufrufbar. Nur Funktionen, die die App
  bewusst per RPC aufruft, bekommen `grant execute ... to authenticated;`.
- Fachregeln als SQL-Funktionen, die RLS-Policies und Trigger aufrufen –
  nicht in TypeScript nachbauen.
- Zeitabhängige Funktionen bekommen `p_now timestamptz default now()`.
- Fehler mit sprechender Meldung auslösen (`raise exception '...'`), aber nie
  verraten, in welchem Kreis jemand bei anderen steht.

## pgTAP-Tests (`supabase/tests/*.test.sql`)
- Aufbau: `begin; create extension if not exists pgtap with schema extensions;
  select plan(n); ... select * from finish(); rollback;`
- Je Akzeptanzkriterium und Randfall der Spec mindestens ein Test mit festem
  erwartetem Wert; die Testbeschreibung nennt die Regel.
- Als Nutzer handeln: `set local role authenticated;` und
  `select set_config('request.jwt.claims', '{"sub": "<uuid>", "role": "authenticated"}', true);`
- Mindestens ein Test je Tabelle prüft unberechtigten Zugriff (fremde Zeilen,
  `anon`, verbotene Spalten).
- Testdaten erfunden, feste UUIDs, Zeiten über `p_now` statt `now()`.
- Bestehende Tests nicht abschwächen oder löschen, um etwas grün zu bekommen.
