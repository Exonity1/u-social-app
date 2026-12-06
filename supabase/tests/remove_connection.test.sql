-- pgTAP-Tests für Story 9: Freund entfernen (remove_connection).
-- Quelle: docs/specs/09-freund-entfernen.md
-- Ausführen mit: npm run db:test
begin;
create extension if not exists pgtap with schema extensions;

select plan(21);

-- Testdaten: vier Nutzer
-- Björn <-> Saskia (Kreis 1), Björn <-> Clara (Kreis 2), Saskia <-> Clara (Kreis 2), Dana (nicht verbunden).
insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'bjoern@test.de', '{"display_name": "Björn"}'),
  ('22222222-2222-2222-2222-222222222222', 'saskia@test.de', '{"display_name": "Saskia"}'),
  ('33333333-3333-3333-3333-333333333333', 'clara@test.de',  '{"display_name": "Clara"}'),
  ('44444444-4444-4444-4444-444444444444', 'dana@test.de',   '{"display_name": "Dana"}');

insert into public.connections (owner_id, friend_id, circle_level, connected_at, last_contact_at) values
  ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 1, '2026-12-05 10:00:00+00', '2026-12-05 10:00:00+00'),
  ('22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 1, '2026-12-05 10:00:00+00', '2026-12-05 10:00:00+00'),
  ('11111111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333333', 2, '2026-12-05 10:00:00+00', '2026-12-05 10:00:00+00'),
  ('33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', 2, '2026-12-05 10:00:00+00', '2026-12-05 10:00:00+00'),
  ('22222222-2222-2222-2222-222222222222', '33333333-3333-3333-3333-333333333333', 2, '2026-12-05 10:00:00+00', '2026-12-05 10:00:00+00'),
  ('33333333-3333-3333-3333-333333333333', '22222222-2222-2222-2222-222222222222', 2, '2026-12-05 10:00:00+00', '2026-12-05 10:00:00+00');

-- Profilbilder für Björn und Saskia im privaten Bucket profile-images
insert into storage.objects (bucket_id, name, owner) values
  ('profile-images', '11111111-1111-1111-1111-111111111111/avatar.jpg', '11111111-1111-1111-1111-111111111111'),
  ('profile-images', '22222222-2222-2222-2222-222222222222/avatar.jpg', '22222222-2222-2222-2222-222222222222');

-- Eigener Kreisname für Björn (muss nach dem Entfernen erhalten bleiben)
insert into public.circle_names (owner_id, circle_level, name) values
  ('11111111-1111-1111-1111-111111111111', 1, 'Engste');

create temp table _rm_posts (
  label text primary key,
  id uuid not null
);
create temp table _rm_tokens (
  label text primary key,
  value text not null
);
grant all on table _rm_posts to authenticated;
grant all on table _rm_tokens to authenticated;

-- Je ein aktiver Post „bis Kreis 3“ für Björn und Saskia + Feed-Besuch für Björn
set local role authenticated;

select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);
insert into _rm_posts (label, id)
values ('b_post', public.create_post('Björns Post', 3, 24, now()));
select public.open_feed('2026-12-06 10:00:00+00'::timestamptz);

select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);
insert into _rm_posts (label, id)
values ('s_post', public.create_post('Saskias Post', 3, 24, now()));

reset role;

-- =========================================================================
-- 1. Funktion und Ausgangszustand
-- =========================================================================

-- Test 1: RPC-Funktion remove_connection(uuid) existiert
select has_function(
  'public',
  'remove_connection',
  array['uuid'],
  'Funktion public.remove_connection(uuid) existiert'
);

-- Test 2: Vor dem Entfernen sieht Saskia Björns Post, Profil und Profilbild
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

select is(
  public.can_see_post((select id from _rm_posts where label = 'b_post'))
    and (select count(*) from public.profiles where id = '11111111-1111-1111-1111-111111111111') = 1
    and (select count(*) from storage.objects
         where bucket_id = 'profile-images'
           and name = '11111111-1111-1111-1111-111111111111/avatar.jpg') = 1,
  true,
  'Vor dem Entfernen sieht Saskia Björns Post, Profil und Profilbild'
);

-- =========================================================================
-- 2. AK 1: Entfernen löscht beide Richtungen, lässt anderes unberührt
-- =========================================================================

select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);
select public.remove_connection('22222222-2222-2222-2222-222222222222');

reset role;

-- Test 3: Beide Zeilen zwischen Björn und Saskia sind gelöscht
select is(
  (select count(*)::int from public.connections
   where (owner_id = '11111111-1111-1111-1111-111111111111' and friend_id = '22222222-2222-2222-2222-222222222222')
      or (owner_id = '22222222-2222-2222-2222-222222222222' and friend_id = '11111111-1111-1111-1111-111111111111')),
  0,
  'remove_connection löscht die Verbindung in beiden Richtungen'
);

-- Test 4: Andere Verbindungen von Björn und Saskia (zu Clara) bleiben unverändert
select is(
  (select count(*)::int from public.connections
   where owner_id in ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', '33333333-3333-3333-3333-333333333333')
     and friend_id in ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', '33333333-3333-3333-3333-333333333333')),
  4,
  'Andere Verbindungen von Björn und Saskia bleiben unberührt'
);

-- Test 5: Eigene Kreisnamen, Posts und letzter Besuch bleiben erhalten
select is(
  (select count(*) from public.circle_names where owner_id = '11111111-1111-1111-1111-111111111111' and circle_level = 1 and name = 'Engste') = 1
    and (select count(*) from public.posts where id = (select id from _rm_posts where label = 'b_post')) = 1
    and (select feed_seen_at from public.user_state where user_id = '11111111-1111-1111-1111-111111111111') = '2026-12-06 10:00:00+00'::timestamptz,
  true,
  'Eigene Kreisnamen, Posts und letzter Besuch bleiben nach dem Entfernen unverändert'
);

-- =========================================================================
-- 3. AK 3: Keine Sicht mehr (beidseitig: Posts, Feed, Profil, Profilbilder)
-- =========================================================================

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

-- Test 6: Saskia sieht Björns Post über can_see_post nicht mehr
select is(
  public.can_see_post((select id from _rm_posts where label = 'b_post')),
  false,
  'Nach dem Entfernen liefert can_see_post für Björns Post false für Saskia'
);

-- Test 7: Saskia sieht Björns Post nicht mehr in get_feed
select is(
  (select count(*)::int from public.get_feed()
   where id = (select id from _rm_posts where label = 'b_post')),
  0,
  'Nach dem Entfernen erscheint Björns Post nicht mehr in Saskias Feed'
);

-- Test 8: Saskia kann Björns Profil nicht mehr lesen
select is(
  (select count(*)::int from public.profiles
   where id = '11111111-1111-1111-1111-111111111111'),
  0,
  'Nach dem Entfernen kann Saskia Björns Profil nicht mehr lesen'
);

-- Test 9: Saskia kann Björns Profilbild nicht mehr laden
select is(
  (select count(*)::int from storage.objects
   where bucket_id = 'profile-images'
     and name = '11111111-1111-1111-1111-111111111111/avatar.jpg'),
  0,
  'Nach dem Entfernen kann Saskia Björns Profilbild nicht mehr laden'
);

-- Umgekehrt: als Björn handeln
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

-- Test 10: Björn sieht Saskias Post über can_see_post nicht mehr
select is(
  public.can_see_post((select id from _rm_posts where label = 's_post')),
  false,
  'Nach dem Entfernen liefert can_see_post für Saskias Post false für Björn'
);

-- Test 11: Björn sieht Saskias Post nicht mehr in get_feed
select is(
  (select count(*)::int from public.get_feed()
   where id = (select id from _rm_posts where label = 's_post')),
  0,
  'Nach dem Entfernen erscheint Saskias Post nicht mehr in Björns Feed'
);

-- Test 12: Björn kann Saskias Profil nicht mehr lesen
select is(
  (select count(*)::int from public.profiles
   where id = '22222222-2222-2222-2222-222222222222'),
  0,
  'Nach dem Entfernen kann Björn Saskias Profil nicht mehr lesen'
);

-- Test 13: Björn kann Saskias Profilbild nicht mehr laden
select is(
  (select count(*)::int from storage.objects
   where bucket_id = 'profile-images'
     and name = '22222222-2222-2222-2222-222222222222/avatar.jpg'),
  0,
  'Nach dem Entfernen kann Björn Saskias Profilbild nicht mehr laden'
);

-- =========================================================================
-- 4. AK 5: Leise (keine Spur in connections für Saskia)
-- =========================================================================

select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

-- Test 14: Saskia sieht keine connections-Zeile mit Bezug zu Björn
select is(
  (select count(*)::int from public.connections
   where owner_id = '11111111-1111-1111-1111-111111111111'
      or friend_id = '11111111-1111-1111-1111-111111111111'),
  0,
  'Nach dem Entfernen sieht Saskia keine Zeile mit Bezug zu Björn'
);

-- =========================================================================
-- 5. AK 4: Nicht verbunden & doppelter Aufruf ohne Fehler
-- =========================================================================

select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

-- Test 15: Zweiter Aufruf nach dem Entfernen läuft ohne Fehler
select lives_ok(
  $$ select public.remove_connection('22222222-2222-2222-2222-222222222222') $$,
  'Zweiter Aufruf von remove_connection nach dem Entfernen läuft ohne Fehler'
);

-- Test 16: Aufruf für eine nicht verbundene Person (Dana) läuft ohne Fehler
select lives_ok(
  $$ select public.remove_connection('44444444-4444-4444-4444-444444444444') $$,
  'remove_connection für eine nicht verbundene Person läuft ohne Fehler'
);

reset role;

-- Test 17: Die Aufrufe ohne Verbindung haben bestehende Verbindungen nicht verändert
select is(
  (select count(*)::int from public.connections
   where owner_id in ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', '33333333-3333-3333-3333-333333333333')
     and friend_id in ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', '33333333-3333-3333-3333-333333333333')),
  4,
  'Aufrufe von remove_connection ohne Verbindung ändern bestehende Verbindungen nicht'
);

-- =========================================================================
-- 6. AK 6 & AK 2: Erneut verbinden per QR (Kreis 3) und Entfernen durch Saskia
-- =========================================================================

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);
insert into _rm_tokens (label, value)
values ('reconnect', public.create_qr_token('2026-12-06 11:00:00+00'::timestamptz));

select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);
select public.connect_via_qr((select value from _rm_tokens where label = 'reconnect'), '2026-12-06 11:00:10+00'::timestamptz);

reset role;

-- Test 18: AK 6 – Neuverbindung per QR klappt und startet in Kreis 3 mit neuem connected_at
select is(
  (select count(*)::int from public.connections
   where ((owner_id = '11111111-1111-1111-1111-111111111111' and friend_id = '22222222-2222-2222-2222-222222222222')
       or (owner_id = '22222222-2222-2222-2222-222222222222' and friend_id = '11111111-1111-1111-1111-111111111111'))
     and circle_level = 3
     and connected_at = '2026-12-06 11:00:10+00'::timestamptz),
  2,
  'Nach dem Entfernen können sich beide per QR neu verbinden und starten in Kreis 3'
);

-- Test 19: AK 2 – Auch Saskia kann die Verbindung beidseitig entfernen
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);
select public.remove_connection('11111111-1111-1111-1111-111111111111');

reset role;

select is(
  (select count(*)::int from public.connections
   where (owner_id = '11111111-1111-1111-1111-111111111111' and friend_id = '22222222-2222-2222-2222-222222222222')
      or (owner_id = '22222222-2222-2222-2222-222222222222' and friend_id = '11111111-1111-1111-1111-111111111111')),
  0,
  'Auch wenn Saskia remove_connection aufruft, werden beide Zeilen gelöscht'
);

-- =========================================================================
-- 7. Missbrauchsfälle: Fremde Verbindung trennen & ohne Login (anon)
-- =========================================================================

-- Test 20: Missbrauchsfall – Dana kann die Verbindung zwischen Björn/Saskia und Clara nicht trennen
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "44444444-4444-4444-4444-444444444444", "role": "authenticated"}', true);
select public.remove_connection('33333333-3333-3333-3333-333333333333');

reset role;

select is(
  (select count(*)::int from public.connections
   where owner_id in ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', '33333333-3333-3333-3333-333333333333')
     and friend_id in ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', '33333333-3333-3333-3333-333333333333')),
  4,
  'Dritte Person kann bestehende Verbindungen anderer nicht trennen'
);

-- Test 21: Missbrauchsfall – Ohne Login (anon) ist remove_connection verweigert
set local role anon;

select throws_ok(
  $$ select public.remove_connection('11111111-1111-1111-1111-111111111111') $$,
  '42501',
  null,
  'remove_connection ist ohne Login nicht aufrufbar'
);

reset role;

select * from finish();
rollback;
