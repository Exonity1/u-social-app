-- pgTAP-Tests für Story 3: Kreise verwalten (connections.circle_level, last_contact_at, circle_names, RLS).
-- Quelle: docs/specs/03-kreise-verwalten.md
-- Ausführen mit: npm run db:test
begin;
create extension if not exists pgtap with schema extensions;

select plan(33);

-- Testdaten: drei Nutzer (Björn, Saskia, Clara)
insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'bjoern@test.de', '{"display_name": "Björn"}'),
  ('22222222-2222-2222-2222-222222222222', 'saskia@test.de', '{"display_name": "Saskia"}'),
  ('33333333-3333-3333-3333-333333333333', 'clara@test.de',  '{"display_name": "Clara"}');

create temp table _tokens (
  label text primary key,
  value text not null
);
grant all on table _tokens to authenticated;

-- =========================================================================
-- 1. Struktur und RLS
-- =========================================================================

-- Test 1: Tabelle circle_names existiert
select has_table('public', 'circle_names', 'Tabelle circle_names existiert');

-- Test 2: RLS ist auf circle_names aktiviert
select is(
  (select relrowsecurity from pg_class where oid = 'public.circle_names'::regclass),
  true,
  'RLS ist auf circle_names aktiviert'
);

-- Test 3: Spalte last_contact_at existiert auf connections
select has_column('public', 'connections', 'last_contact_at', 'Spalte last_contact_at existiert auf connections');

-- =========================================================================
-- 2. Letzter Kontakt und Kreis ändern (connections)
-- =========================================================================

-- Björn und Saskia verbinden sich per QR-Code um 12:00:10
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

insert into _tokens (label, value)
values ('t1', public.create_qr_token('2026-12-05 12:00:00+00'::timestamptz));

select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);
select public.connect_via_qr((select value from _tokens where label = 't1'), '2026-12-05 12:00:10+00'::timestamptz);

reset role;

-- Test 4: AK 9 – Nach dem Verbinden ist last_contact_at in beiden Zeilen gleich connected_at
select is(
  (select count(*)::int from public.connections
   where connected_at = '2026-12-05 12:00:10+00'::timestamptz
     and last_contact_at = connected_at
     and ((owner_id = '11111111-1111-1111-1111-111111111111' and friend_id = '22222222-2222-2222-2222-222222222222')
       or (owner_id = '22222222-2222-2222-2222-222222222222' and friend_id = '11111111-1111-1111-1111-111111111111'))),
  2,
  'Nach dem Verbinden ist last_contact_at in beiden Zeilen gleich connected_at'
);

-- Als Björn handeln
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

-- Test 5: AK 1 – Björn setzt Saskia in Kreis 1; Saskias eigene Zeile bleibt unverändert auf 3
update public.connections
set circle_level = 1
where owner_id = '11111111-1111-1111-1111-111111111111'
  and friend_id = '22222222-2222-2222-2222-222222222222';

reset role;

select is(
  (select (select circle_level from public.connections
           where owner_id = '11111111-1111-1111-1111-111111111111'
             and friend_id = '22222222-2222-2222-2222-222222222222') = 1
      and (select circle_level from public.connections
           where owner_id = '22222222-2222-2222-2222-222222222222'
             and friend_id = '11111111-1111-1111-1111-111111111111') = 3),
  true,
  'Björn setzt Saskia in Kreis 1; Saskias eigene Zeile bleibt auf Kreis 3'
);

-- Zurück als Björn
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

-- Test 6: Randfall – Kreis auf denselben Wert setzen erzeugt keinen Fehler
select lives_ok(
  $$ update public.connections set circle_level = 1
     where owner_id = '11111111-1111-1111-1111-111111111111'
       and friend_id = '22222222-2222-2222-2222-222222222222' $$,
  'Kreis auf den bereits gesetzten Wert setzen gelingt ohne Fehler'
);

-- Test 7: AK 4 – circle_level 0 wird abgelehnt
select throws_ok(
  $$ update public.connections set circle_level = 0
     where owner_id = '11111111-1111-1111-1111-111111111111'
       and friend_id = '22222222-2222-2222-2222-222222222222' $$,
  '23514',
  null,
  'circle_level 0 wird vom Check-Constraint abgelehnt'
);

-- Test 8: AK 4 – circle_level 4 wird abgelehnt
select throws_ok(
  $$ update public.connections set circle_level = 4
     where owner_id = '11111111-1111-1111-1111-111111111111'
       and friend_id = '22222222-2222-2222-2222-222222222222' $$,
  '23514',
  null,
  'circle_level 4 wird vom Check-Constraint abgelehnt'
);

-- Test 9: AK 2 / Missbrauchsfall – Björn kann Saskias Zeile nicht ändern (keine Wirkung)
update public.connections
set circle_level = 1
where owner_id = '22222222-2222-2222-2222-222222222222'
  and friend_id = '11111111-1111-1111-1111-111111111111';

reset role;

select is(
  (select circle_level from public.connections
   where owner_id = '22222222-2222-2222-2222-222222222222'
     and friend_id = '11111111-1111-1111-1111-111111111111'),
  3::smallint,
  'Fremde Verbindungszeile kann nicht geändert werden'
);

-- Test 10: AK 5 / Missbrauchsfall – Saskia sieht nach Björns Änderung weiterhin nur ihre eigene Zeile
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

select is(
  (select count(*)::int from public.connections),
  1,
  'Geheime Einsortierung bleibt: Saskia sieht nur ihre eigene Zeile'
);

-- Test 11–14: AK 3 & AK 9 / Missbrauchsfälle – Spaltenrechte auf connections (nur circle_level änderbar)
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

select throws_ok(
  $$ update public.connections set friend_id = '33333333-3333-3333-3333-333333333333'
     where owner_id = '11111111-1111-1111-1111-111111111111' $$,
  '42501',
  null,
  'friend_id in eigener connections-Zeile kann nicht geändert werden'
);

select throws_ok(
  $$ update public.connections set owner_id = '33333333-3333-3333-3333-333333333333'
     where owner_id = '11111111-1111-1111-1111-111111111111' $$,
  '42501',
  null,
  'owner_id in eigener connections-Zeile kann nicht geändert werden'
);

select throws_ok(
  $$ update public.connections set connected_at = '2026-12-05 18:00:00+00'::timestamptz
     where owner_id = '11111111-1111-1111-1111-111111111111' $$,
  '42501',
  null,
  'connected_at in eigener connections-Zeile kann nicht geändert werden'
);

select throws_ok(
  $$ update public.connections set last_contact_at = '2026-12-05 18:00:00+00'::timestamptz
     where owner_id = '11111111-1111-1111-1111-111111111111' $$,
  '42501',
  null,
  'last_contact_at in eigener connections-Zeile kann nicht geändert werden'
);

-- =========================================================================
-- 3. Kreise umbenennen (circle_names): Regeln und Grenzen
-- =========================================================================

-- Test 15: AK 6 – Björn legt Namen 'Familie' für Kreis 1 an und liest ihn
insert into public.circle_names (owner_id, circle_level, name)
values ('11111111-1111-1111-1111-111111111111', 1, 'Familie');

select is(
  (select name from public.circle_names
   where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 1),
  'Familie',
  'Nutzer kann eigenen Kreisnamen anlegen und lesen'
);

-- Test 16: AK 7 – Name mit Rand-Leerzeichen wird getrimmt gespeichert
insert into public.circle_names (owner_id, circle_level, name)
values ('11111111-1111-1111-1111-111111111111', 2, '  Engste  ');

select is(
  (select name from public.circle_names
   where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 2),
  'Engste',
  'Kreisname mit Leerzeichen am Rand wird getrimmt gespeichert'
);

-- Test 17: Randfall – Name mit genau 30 Zeichen plus Rand-Leerzeichen wird gespeichert
insert into public.circle_names (owner_id, circle_level, name)
values ('11111111-1111-1111-1111-111111111111', 3, '  ' || repeat('k', 30) || '  ');

select is(
  (select name from public.circle_names
   where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 3),
  repeat('k', 30),
  'Kreisname mit genau 30 Zeichen nach dem Trimmen wird gespeichert'
);

-- Test 18: AK 7 / Randfall – Name mit 31 Zeichen wird abgelehnt
select throws_ok(
  $$ update public.circle_names set name = repeat('k', 31)
     where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 3 $$,
  '23514',
  null,
  'Kreisname mit 31 Zeichen wird abgelehnt'
);

-- Test 19: AK 7 – Leerer Kreisname wird abgelehnt
select throws_ok(
  $$ update public.circle_names set name = ''
     where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 3 $$,
  '23514',
  null,
  'Leerer Kreisname wird abgelehnt'
);

-- Test 20: AK 7 – Kreisname nur aus Leerzeichen wird abgelehnt
select throws_ok(
  $$ update public.circle_names set name = '   '
     where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 3 $$,
  '23514',
  null,
  'Kreisname nur aus Leerzeichen wird abgelehnt'
);

-- Test 21: AK 7 – circle_level 0 in circle_names wird abgelehnt
select throws_ok(
  $$ insert into public.circle_names (owner_id, circle_level, name)
     values ('11111111-1111-1111-1111-111111111111', 0, 'Ungültig') $$,
  '23514',
  null,
  'circle_level 0 in circle_names wird abgelehnt'
);

-- Test 22: AK 7 – circle_level 4 in circle_names wird abgelehnt
select throws_ok(
  $$ insert into public.circle_names (owner_id, circle_level, name)
     values ('11111111-1111-1111-1111-111111111111', 4, 'Ungültig') $$,
  '23514',
  null,
  'circle_level 4 in circle_names wird abgelehnt'
);

-- Test 23: Randfall – Zwei verschiedene Kreise mit demselben Namen sind erlaubt
select lives_ok(
  $$ update public.circle_names set name = 'Engste'
     where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 3 $$,
  'Zwei verschiedene Kreise derselben Person dürfen denselben Namen haben'
);

-- Test 24: AK 7 – Pro Person und Kreis gibt es höchstens einen Namen (Primary Key)
select throws_ok(
  $$ insert into public.circle_names (owner_id, circle_level, name)
     values ('11111111-1111-1111-1111-111111111111', 1, 'Doppelt') $$,
  '23505',
  null,
  'Zweiter Eintrag für dieselbe Person und denselben Kreis wird abgelehnt'
);

-- Test 25: Eigenen Kreisnamen ändern funktioniert
update public.circle_names
set name = 'Kernfamilie'
where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 1;

select is(
  (select name from public.circle_names
   where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 1),
  'Kernfamilie',
  'Nutzer kann seinen eigenen Kreisnamen ändern'
);

-- Test 26: Missbrauchsfall – Björn kann seinen Kreisnamen nicht einer anderen Person zuschieben
select throws_ok(
  $$ update public.circle_names set owner_id = '22222222-2222-2222-2222-222222222222'
     where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 1 $$,
  '42501',
  null,
  'owner_id eines eigenen Kreisnamens kann nicht geändert werden'
);

-- Test 27: Eigenen Kreisnamen löschen (Zurücksetzen auf Standardname) funktioniert
delete from public.circle_names
where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 3;

select is(
  (select count(*)::int from public.circle_names
   where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 3),
  0,
  'Nutzer kann eigenen Kreisnamen löschen (Zurücksetzen auf Standard)'
);

-- =========================================================================
-- 4. Missbrauchsfälle auf circle_names (fremde Daten und anon)
-- =========================================================================

-- Als Saskia handeln
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

-- Test 28: AK 6 / Missbrauchsfall – Saskia sieht keinen Kreisnamen von Björn
select is(
  (select count(*)::int from public.circle_names),
  0,
  'Fremde Kreisnamen sind nicht lesbar'
);

-- Test 29: Missbrauchsfall – Saskia kann Björns Kreisnamen nicht ändern (keine Wirkung)
update public.circle_names
set name = 'Gehackt'
where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 1;

reset role;
select is(
  (select name from public.circle_names
   where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 1),
  'Kernfamilie',
  'Fremder Kreisname kann nicht geändert werden'
);

-- Test 30: Missbrauchsfall – Saskia kann Björns Kreisnamen nicht löschen (keine Wirkung)
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

delete from public.circle_names
where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 1;

reset role;
select is(
  (select count(*)::int from public.circle_names
   where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 1),
  1,
  'Fremder Kreisname kann nicht gelöscht werden'
);

-- Test 31: Missbrauchsfall – Saskia kann keinen Kreisnamen für Björn anlegen
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

select throws_ok(
  $$ insert into public.circle_names (owner_id, circle_level, name)
     values ('11111111-1111-1111-1111-111111111111', 3, 'Fremd') $$,
  '42501',
  null,
  'Kreisname für eine andere Person anlegen wird von RLS abgelehnt'
);

-- Test 32 & 33: Missbrauchsfall – Ohne Login kein Zugriff auf circle_names
set local role anon;

select throws_ok(
  $$ select * from public.circle_names $$,
  '42501',
  null,
  'circle_names ist ohne Login nicht lesbar'
);

select throws_ok(
  $$ insert into public.circle_names (owner_id, circle_level, name)
     values ('11111111-1111-1111-1111-111111111111', 3, 'Anon') $$,
  '42501',
  null,
  'circle_names erlaubt ohne Login kein Anlegen'
);

reset role;

select * from finish();
rollback;
