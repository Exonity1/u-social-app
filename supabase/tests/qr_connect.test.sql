-- pgTAP-Tests für Story 2: Verbinden per QR-Code (Fachregel 3, RLS, geheime Einsortierung).
-- Quelle: docs/specs/02-qr-verbindung.md
-- Ausführen mit: npm run db:test
begin;
create extension if not exists pgtap with schema extensions;

select plan(39);

-- Testdaten: drei Nutzer (Björn, Saskia, Clara)
insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'bjoern@test.de', '{"display_name": "Björn"}'),
  ('22222222-2222-2222-2222-222222222222', 'saskia@test.de', '{"display_name": "Saskia"}'),
  ('33333333-3333-3333-3333-333333333333', 'clara@test.de',  '{"display_name": "Clara"}');

-- Hilfstabelle zum Zwischenspeichern erzeugter Tokens über Rollenwechsel hinweg
create temp table _tokens (
  label text primary key,
  value text not null
);
grant all on table _tokens to authenticated;

-- =========================================================================
-- 1. Struktur und RLS
-- =========================================================================

-- Test 1: Tabelle connections existiert
select has_table('public', 'connections', 'Tabelle connections existiert');

-- Test 2: Tabelle qr_tokens existiert
select has_table('public', 'qr_tokens', 'Tabelle qr_tokens existiert');

-- Test 3: RLS ist auf connections aktiviert
select is(
  (select relrowsecurity from pg_class where oid = 'public.connections'::regclass),
  true,
  'RLS ist auf connections aktiviert'
);

-- Test 4: RLS ist auf qr_tokens aktiviert
select is(
  (select relrowsecurity from pg_class where oid = 'public.qr_tokens'::regclass),
  true,
  'RLS ist auf qr_tokens aktiviert'
);

-- =========================================================================
-- 2. Token erzeugen (create_qr_token) und Hash-Speicherung
-- =========================================================================

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

insert into _tokens (label, value)
values ('t1', public.create_qr_token('2026-12-05 12:00:00+00'::timestamptz));

-- Test 5: Token besteht aus genau 64 Kleinbuchstaben-Hex-Zeichen
select matches(
  (select value from _tokens where label = 't1'),
  '^[0-9a-f]{64}$',
  'create_qr_token liefert genau 64 Hex-Zeichen in Kleinbuchstaben'
);

reset role;

-- Test 6: In qr_tokens wird exakt der SHA-256-Hash des Tokens gespeichert, nie das Klartext-Token
select is(
  (select count(*)::int from public.qr_tokens
   where user_id = '11111111-1111-1111-1111-111111111111'
     and token_hash = encode(sha256(convert_to((select value from _tokens where label = 't1'), 'UTF8')), 'hex')),
  1,
  'qr_tokens speichert exakt den SHA-256-Hash des Tokens'
);

-- Test 7: expires_at ist genau 30 Sekunden nach p_now und used_at ist null
select is(
  (select expires_at = '2026-12-05 12:00:30+00'::timestamptz and used_at is null
   from public.qr_tokens
   where user_id = '11111111-1111-1111-1111-111111111111'),
  true,
  'Neues Token ist genau 30 Sekunden gültig und noch unbenutzt'
);

-- Test 8: create_qr_token löscht abgelaufene Tokens derselben Person
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

insert into _tokens (label, value)
values ('t2', public.create_qr_token('2026-12-05 12:01:00+00'::timestamptz));

reset role;

select is(
  (select count(*)::int from public.qr_tokens
   where user_id = '11111111-1111-1111-1111-111111111111'),
  1,
  'create_qr_token löscht abgelaufene Tokens derselben Person'
);

-- =========================================================================
-- 3. Verbinden (connect_via_qr): Normalfall, Grenzen und Fehlerfälle
-- =========================================================================

-- Björn erzeugt ein frisches Token t_ok um 12:00:00
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

insert into _tokens (label, value)
values ('t_ok', public.create_qr_token('2026-12-05 12:00:00+00'::timestamptz));

-- Test 9: AK 5 – Eigenes Token einlösen wird mit token_own abgelehnt
select throws_matching(
  $$ select public.connect_via_qr((select value from _tokens where label = 't_ok'), '2026-12-05 12:00:05+00'::timestamptz) $$,
  'token_own',
  'Eigenes Token einlösen wird mit token_own abgelehnt'
);

reset role;

-- Test 10: AK 5 – Nach abgelehnter Selbst-Verbindung bleibt das Token unbenutzt und es gibt keine Verbindung
select is(
  (select (select count(*) from public.connections) = 0
      and (select count(*) from public.qr_tokens where user_id = '11111111-1111-1111-1111-111111111111' and used_at is not null) = 0),
  true,
  'Nach Selbst-Verbindungsversuch gibt es keine Verbindung und das Token bleibt unbenutzt'
);

-- Test 11: AK 2 – Saskia löst Björns Token um 12:00:10 ein und erhält Björns ID
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

select is(
  public.connect_via_qr((select value from _tokens where label = 't_ok'), '2026-12-05 12:00:10+00'::timestamptz),
  '11111111-1111-1111-1111-111111111111'::uuid,
  'connect_via_qr liefert die UUID der neu verbundenen Person zurück'
);

reset role;

-- Test 12: AK 2 – Beide Verbindungszeilen existieren in Kreis 3 mit connected_at = 12:00:10
select is(
  (select count(*)::int from public.connections
   where circle_level = 3
     and connected_at = '2026-12-05 12:00:10+00'::timestamptz
     and ((owner_id = '11111111-1111-1111-1111-111111111111' and friend_id = '22222222-2222-2222-2222-222222222222')
       or (owner_id = '22222222-2222-2222-2222-222222222222' and friend_id = '11111111-1111-1111-1111-111111111111'))),
  2,
  'Verbindung legt beide Richtungen in Kreis 3 mit connected_at = p_now an'
);

-- Test 13: AK 2 – Token ist als benutzt markiert (used_at und used_by)
select is(
  (select count(*)::int from public.qr_tokens
   where user_id = '11111111-1111-1111-1111-111111111111'
     and used_at = '2026-12-05 12:00:10+00'::timestamptz
     and used_by = '22222222-2222-2222-2222-222222222222'),
  1,
  'Eingelöstes Token wird mit used_at und used_by markiert'
);

-- Test 14: AK 4 – Bereits benutztes Token wird für Clara mit token_used abgelehnt
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);

select throws_matching(
  $$ select public.connect_via_qr((select value from _tokens where label = 't_ok'), '2026-12-05 12:00:15+00'::timestamptz) $$,
  'token_used',
  'Bereits verwendetes Token wird mit token_used abgelehnt'
);

reset role;

-- Test 15: AK 4 – Für Clara entstand keine Verbindung
select is(
  (select count(*)::int from public.connections
   where owner_id = '33333333-3333-3333-3333-333333333333'
      or friend_id = '33333333-3333-3333-3333-333333333333'),
  0,
  'Nach abgelehnter Zweitverwendung entsteht keine Verbindung für Clara'
);

-- Björn erzeugt Token t_exp um 12:00:00 (Grenze 12:00:30 = abgelaufen)
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

insert into _tokens (label, value)
values ('t_exp', public.create_qr_token('2026-12-05 12:00:00+00'::timestamptz));

-- Test 16: AK 3 – Genau 30 Sekunden altes Token (12:00:30) wird mit token_expired abgelehnt
select set_config('request.jwt.claims', '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);

select throws_matching(
  $$ select public.connect_via_qr((select value from _tokens where label = 't_exp'), '2026-12-05 12:00:30+00'::timestamptz) $$,
  'token_expired',
  'Token genau 30 Sekunden nach Erzeugung wird mit token_expired abgelehnt'
);

-- Test 17: AK 3 – 29,999 Sekunden altes Token (12:00:29.999) wird noch angenommen
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

insert into _tokens (label, value)
values ('t_edge', public.create_qr_token('2026-12-05 12:00:00+00'::timestamptz));

select set_config('request.jwt.claims', '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);

select is(
  public.connect_via_qr((select value from _tokens where label = 't_edge'), '2026-12-05 12:00:29.999+00'::timestamptz),
  '11111111-1111-1111-1111-111111111111'::uuid,
  'Token um 12:00:29.999 wird noch angenommen'
);

-- Test 18: AK 6 – Doppelte Verbindung wird mit already_connected abgelehnt
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

insert into _tokens (label, value)
values ('t_dup', public.create_qr_token('2026-12-05 12:05:00+00'::timestamptz));

select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

select throws_matching(
  $$ select public.connect_via_qr((select value from _tokens where label = 't_dup'), '2026-12-05 12:05:05+00'::timestamptz) $$,
  'already_connected',
  'Erneutes Verbinden bereits verbundener Personen wird mit already_connected abgelehnt'
);

reset role;

-- Test 19: AK 6 – Bestehende Verbindung und ihr connected_at bleiben unverändert
select is(
  (select count(*)::int from public.connections
   where connected_at = '2026-12-05 12:00:10+00'::timestamptz
     and ((owner_id = '11111111-1111-1111-1111-111111111111' and friend_id = '22222222-2222-2222-2222-222222222222')
       or (owner_id = '22222222-2222-2222-2222-222222222222' and friend_id = '11111111-1111-1111-1111-111111111111'))),
  2,
  'Nach abgelehnter Doppelverbindung bleiben Zeilen und connected_at unverändert'
);

-- Test 20: Randfall – Unbekanntes Token wird mit token_invalid abgelehnt
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);

select throws_matching(
  $$ select public.connect_via_qr(repeat('f', 64), '2026-12-05 12:05:05+00'::timestamptz) $$,
  'token_invalid',
  'Unbekanntes Token wird mit token_invalid abgelehnt'
);

-- =========================================================================
-- 4. Geheime Einsortierung sowie Profile und Bilder von Verbundenen
--    Stand: Björn <-> Saskia und Björn <-> Clara verbunden; Saskia und Clara NICHT verbunden.
-- =========================================================================

reset role;

-- Björns Kreis für Saskia auf 1 setzen und Saskias Bilder im Storage vorbereiten
update public.connections
set circle_level = 1
where owner_id = '11111111-1111-1111-1111-111111111111'
  and friend_id = '22222222-2222-2222-2222-222222222222';

insert into storage.objects (bucket_id, name, metadata) values
  ('profile-images', '22222222-2222-2222-2222-222222222222/avatar.jpg',   '{"origin": "saskia"}'::jsonb),
  ('profile-images', '22222222-2222-2222-2222-222222222222/favorite.jpg', '{"origin": "saskia"}'::jsonb);

-- Als Saskia handeln
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

-- Test 21: AK 7 – Saskia sieht nur ihre eigene Verbindungszeile, nicht Björns Kreis-Einsortierung
select is(
  (select count(*)::int from public.connections),
  1,
  'Nutzer sieht nur seine eigene Verbindungszeile, nicht die Einsortierung bei anderen'
);

-- Test 22: AK 8 – Saskia kann die erlaubten Profilfelder von Björn lesen
select is(
  (select display_name from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  'Björn',
  'Verbundene Person kann das Profil der anderen Person lesen'
);

-- Test 23: AK 8 – Saskia sieht Claras Profil (nicht verbunden) nicht
select is(
  (select count(*)::int from public.profiles where id = '33333333-3333-3333-3333-333333333333'),
  0,
  'Nicht verbundene Person ist in profiles nicht lesbar'
);

-- Test 24: Missbrauchsfall – is_admin ist über das spaltenweise Leserecht nicht lesbar
select throws_ok(
  $$ select is_admin from public.profiles where id = '11111111-1111-1111-1111-111111111111' $$,
  '42501',
  null,
  'is_admin einer verbundenen Person ist nicht lesbar'
);

-- Test 25: AK 8 – Verbundene Person kann das fremde Profil nicht ändern
update public.profiles
set display_name = 'Gehackt'
where id = '11111111-1111-1111-1111-111111111111';

reset role;
select is(
  (select display_name from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  'Björn',
  'Verbundene Person kann das Profil der anderen Person nicht ändern'
);

-- Als Björn handeln (mit Saskia verbunden)
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

-- Test 26: AK 8 – Björn kann Saskias Profilbild und Lieblingsfoto in profile-images lesen
select is(
  (select count(*)::int from storage.objects
   where bucket_id = 'profile-images'
     and name in (
       '22222222-2222-2222-2222-222222222222/avatar.jpg',
       '22222222-2222-2222-2222-222222222222/favorite.jpg'
     )),
  2,
  'Verbundene Person kann Profilbild und Lieblingsfoto in profile-images lesen'
);

-- Test 27: AK 8 – Verbundene Person kann Saskias Bild nicht ändern
update storage.objects
set metadata = '{"origin": "hacked"}'::jsonb
where bucket_id = 'profile-images'
  and name = '22222222-2222-2222-2222-222222222222/avatar.jpg';

reset role;
select is(
  (select metadata ->> 'origin' from storage.objects
   where bucket_id = 'profile-images'
     and name = '22222222-2222-2222-2222-222222222222/avatar.jpg'),
  'saskia',
  'Verbundene Person kann das Bild der anderen Person nicht ändern'
);

-- Test 28: AK 8 – Verbundene Person kann Saskias Bild nicht löschen
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);
select set_config('storage.allow_delete_query', 'true', true);

delete from storage.objects
where bucket_id = 'profile-images'
  and name = '22222222-2222-2222-2222-222222222222/avatar.jpg';

reset role;
select is(
  (select count(*)::int from storage.objects
   where bucket_id = 'profile-images'
     and name = '22222222-2222-2222-2222-222222222222/avatar.jpg'),
  1,
  'Verbundene Person kann das Bild der anderen Person nicht löschen'
);

-- Test 29: AK 8 – Clara (nicht mit Saskia verbunden) sieht Saskias Bilder nicht
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);

select is(
  (select count(*)::int from storage.objects
   where bucket_id = 'profile-images'
     and name in (
       '22222222-2222-2222-2222-222222222222/avatar.jpg',
       '22222222-2222-2222-2222-222222222222/favorite.jpg'
     )),
  0,
  'Nicht verbundene Person sieht keine Bilder in profile-images'
);

-- =========================================================================
-- 5. Missbrauchsfälle: direkte Schreib-/Lesezugriffe und anon
-- =========================================================================

-- Test 30: Direktes INSERT in connections ist verboten (nur über connect_via_qr)
select throws_ok(
  $$ insert into public.connections (owner_id, friend_id, circle_level)
     values ('33333333-3333-3333-3333-333333333333', '22222222-2222-2222-2222-222222222222', 3) $$,
  '42501',
  null,
  'Direktes Anlegen einer Zeile in connections wird verweigert'
);

-- Test 31: Direktes UPDATE auf friend_id in connections ist verboten (circle_level ab Story 3 erlaubt)
select throws_ok(
  $$ update public.connections set friend_id = '22222222-2222-2222-2222-222222222222'
     where owner_id = '33333333-3333-3333-3333-333333333333' $$,
  '42501',
  null,
  'Direktes Ändern von friend_id in connections wird verweigert'
);

-- Test 32: Direktes DELETE auf connections ist in Story 2 verboten
select throws_ok(
  $$ delete from public.connections
     where owner_id = '33333333-3333-3333-3333-333333333333' $$,
  '42501',
  null,
  'Direktes Löschen einer Zeile in connections wird verweigert'
);

-- Test 33: qr_tokens ist für eingeloggte Nutzer nicht lesbar
select throws_ok(
  $$ select * from public.qr_tokens $$,
  '42501',
  null,
  'qr_tokens ist für eingeloggte Nutzer nicht lesbar'
);

-- Test 34: Missbrauchsfall Screenshot – Einlösen mit alter p_now über die API (PostgREST setzt request.method)
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

insert into _tokens (label, value)
values ('t_api_old', public.create_qr_token('2026-12-05 12:00:00+00'::timestamptz));

select set_config('request.method', 'POST', true);
select set_config('request.jwt.claims', '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);

select throws_matching(
  $$ select public.connect_via_qr((select value from _tokens where label = 't_api_old'), '2026-12-05 12:00:10+00'::timestamptz) $$,
  'token_expired',
  'API-Aufruf ignoriert altes p_now: abgelaufenes Token wird mit token_expired abgelehnt'
);

-- Test 35: Missbrauchsfall – Token mit p_now in der Zukunft über die API nutzt trotzdem Serverzeit now()
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

insert into _tokens (label, value)
values ('t_api_future', public.create_qr_token('2099-01-01 00:00:00+00'::timestamptz));

reset role;

select is(
  (select created_at = now() and expires_at = now() + interval '30 seconds'
   from public.qr_tokens
   where user_id = '22222222-2222-2222-2222-222222222222'
   order by created_at desc
   limit 1),
  true,
  'API-Aufruf ignoriert künftiges p_now: Token erhält Serverzeit now() und 30 s Gültigkeit'
);

select set_config('request.method', '', true);

-- Anonyme Besucher (ohne Login)
set local role anon;

-- Test 36: create_qr_token ohne Login verweigert
select throws_ok(
  $$ select public.create_qr_token('2026-12-05 12:10:00+00'::timestamptz) $$,
  '42501',
  null,
  'create_qr_token ist ohne Login nicht aufrufbar'
);

-- Test 37: connect_via_qr ohne Login verweigert
select throws_ok(
  $$ select public.connect_via_qr(repeat('a', 64), '2026-12-05 12:10:00+00'::timestamptz) $$,
  '42501',
  null,
  'connect_via_qr ist ohne Login nicht aufrufbar'
);

-- Test 38: connections ohne Login nicht lesbar
select throws_ok(
  $$ select * from public.connections $$,
  '42501',
  null,
  'connections ist ohne Login nicht lesbar'
);

-- Test 39: qr_tokens ohne Login nicht lesbar
select throws_ok(
  $$ select * from public.qr_tokens $$,
  '42501',
  null,
  'qr_tokens ist ohne Login nicht lesbar'
);

reset role;

select * from finish();
rollback;
