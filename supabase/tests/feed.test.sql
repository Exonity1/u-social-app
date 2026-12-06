-- pgTAP-Tests für Story 5: Chronologischer Feed (get_feed, open_feed, user_state).
-- Quelle: docs/specs/05-feed.md
-- Ausführen mit: npm run db:test
begin;
create extension if not exists pgtap with schema extensions;

select plan(30);

-- Testdaten: vier Nutzer
-- Björn <-> Saskia (beide Kreis 1), Clara <-> Saskia (beide Kreis 3), Dana (nicht verbunden).
insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'bjoern@test.de', '{"display_name": "Björn"}'),
  ('22222222-2222-2222-2222-222222222222', 'saskia@test.de', '{"display_name": "Saskia"}'),
  ('33333333-3333-3333-3333-333333333333', 'clara@test.de',  '{"display_name": "Clara"}'),
  ('44444444-4444-4444-4444-444444444444', 'dana@test.de',   '{"display_name": "Dana"}');

insert into public.connections (owner_id, friend_id, circle_level, connected_at, last_contact_at) values
  ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 1, '2026-12-05 09:00:00+00', '2026-12-05 09:00:00+00'),
  ('22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 1, '2026-12-05 09:00:00+00', '2026-12-05 09:00:00+00'),
  ('33333333-3333-3333-3333-333333333333', '22222222-2222-2222-2222-222222222222', 3, '2026-12-05 09:00:00+00', '2026-12-05 09:00:00+00'),
  ('22222222-2222-2222-2222-222222222222', '33333333-3333-3333-3333-333333333333', 3, '2026-12-05 09:00:00+00', '2026-12-05 09:00:00+00');

create temp table _feed_posts (
  label text primary key,
  id uuid not null
);
grant all on table _feed_posts to authenticated;

-- Testposts über create_post anlegen (alle Zählungen filtern auf _feed_posts)
set local role authenticated;

-- Björn: zwei aktive Posts (Kreis 1 um 10:00, Kreis 3 um 12:00) + ein garantiert abgelaufener (2020)
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);
insert into _feed_posts (label, id) values
  ('b_c1_10h',  public.create_post('Björn Kreis 1', 1, 24, '2026-12-05 10:00:00+00'::timestamptz)),
  ('b_c3_12h',  public.create_post('Björn Kreis 3', 3, 24, '2026-12-05 12:00:00+00'::timestamptz)),
  ('b_api_old', public.create_post('Björn 2020',    1, 24, '2020-01-01 10:00:00+00'::timestamptz));

-- Clara: Post nur für Kreis 1 (Saskia steht bei Clara in Kreis 3 -> unsichtbar)
select set_config('request.jwt.claims', '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);
insert into _feed_posts (label, id) values
  ('c_c1_11h', public.create_post('Clara nur Kreis 1', 1, 24, '2026-12-05 11:00:00+00'::timestamptz));

-- Saskia: eigener aktiver Post (13:00), eigener abgelaufener Post (04.12. 08:00) + ein garantiert abgelaufener (2020)
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);
insert into _feed_posts (label, id) values
  ('s_own_13h', public.create_post('Saskia aktiv',      1, 24, '2026-12-05 13:00:00+00'::timestamptz)),
  ('s_own_old', public.create_post('Saskia abgelaufen', 1, 24, '2026-12-04 08:00:00+00'::timestamptz)),
  ('s_api_old', public.create_post('Saskia 2020',       1, 24, '2020-01-01 11:00:00+00'::timestamptz));

-- Dana: nicht verbunden, Post für alle Kreise (für Saskia unsichtbar)
select set_config('request.jwt.claims', '{"sub": "44444444-4444-4444-4444-444444444444", "role": "authenticated"}', true);
insert into _feed_posts (label, id) values
  ('d_c3_13h30', public.create_post('Dana alle Kreise', 3, 24, '2026-12-05 13:30:00+00'::timestamptz));

reset role;

-- =========================================================================
-- 1. Struktur und RLS von user_state
-- =========================================================================

-- Test 1: Tabelle user_state existiert
select has_table('public', 'user_state', 'Tabelle user_state existiert');

-- Test 2: Spalte user_id existiert
select has_column('public', 'user_state', 'user_id', 'user_state hat Spalte user_id');

-- Test 3: Spalte feed_seen_at existiert
select has_column('public', 'user_state', 'feed_seen_at', 'user_state hat Spalte feed_seen_at');

-- Test 4: RLS auf user_state aktiviert
select is(
  (select relrowsecurity from pg_class where oid = 'public.user_state'::regclass),
  true,
  'RLS ist auf user_state aktiviert'
);

-- Test 5: AK 5 – user_state enthält nur user_id und feed_seen_at (keine Spalten für Lesespuren je Post)
select columns_are(
  'public',
  'user_state',
  array['user_id', 'feed_seen_at'],
  'user_state speichert nur user_id und feed_seen_at (keine Lesespuren je Post)'
);

-- =========================================================================
-- 2. get_feed: Inhalt, Reihenfolge, Grenzen und Sichtbarkeit
-- =========================================================================

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

-- Test 6: AK 1 – get_feed liefert für Saskia genau die sichtbaren, nicht abgelaufenen Posts, neueste zuerst.
-- WITH ORDINALITY hält die Rückgabereihenfolge von get_feed fest, damit array_agg sie verlässlich prüft.
select is(
  (select array_agg(f.id order by f.ordinality)
   from public.get_feed('2026-12-05 14:00:00+00'::timestamptz) with ordinality as f
   where f.id in (select id from _feed_posts)),
  array[
    (select id from _feed_posts where label = 's_own_13h'),
    (select id from _feed_posts where label = 'b_c3_12h'),
    (select id from _feed_posts where label = 'b_c1_10h')
  ],
  'get_feed liefert sichtbare, aktive Posts (inkl. eigene) in Reihenfolge neueste zuerst'
);

-- Test 7: AK 1 – Eigener abgelaufener Post erscheint nicht in get_feed
select is(
  (select count(*)::int from public.get_feed('2026-12-05 14:00:00+00'::timestamptz)
   where id = (select id from _feed_posts where label = 's_own_old')),
  0,
  'Eigener abgelaufener Post ist nicht in get_feed enthalten'
);

-- Test 8: Missbrauchsfall – Post außerhalb des eigenen Kreises wird von get_feed nicht geliefert
select is(
  (select count(*)::int from public.get_feed('2026-12-05 14:00:00+00'::timestamptz)
   where id = (select id from _feed_posts where label = 'c_c1_11h')),
  0,
  'get_feed liefert keinen Post für Kreis 1, wenn Betrachterin in Kreis 3 steht'
);

-- Test 9: Missbrauchsfall – Post einer nicht verbundenen Person wird von get_feed nicht geliefert
select is(
  (select count(*)::int from public.get_feed('2026-12-05 14:00:00+00'::timestamptz)
   where id = (select id from _feed_posts where label = 'd_c3_13h30')),
  0,
  'get_feed liefert keinen Post einer nicht verbundenen Person'
);

-- Test 10: AK 2 – Grenze (fremder Post b_c3_12h, läuft 2026-12-06 12:00 ab): um 11:59:59.999 noch enthalten
select is(
  (select count(*)::int from public.get_feed('2026-12-06 11:59:59.999+00'::timestamptz)
   where id = (select id from _feed_posts where label = 'b_c3_12h')),
  1,
  'Fremder Post ist eine Millisekunde vor Ablauf noch in get_feed enthalten'
);

-- Test 11: AK 2 – Grenze (fremder Post b_c3_12h): exakt um 12:00:00 nicht mehr enthalten
select is(
  (select count(*)::int from public.get_feed('2026-12-06 12:00:00+00'::timestamptz)
   where id = (select id from _feed_posts where label = 'b_c3_12h')),
  0,
  'Fremder Post ist exakt zum Ablaufzeitpunkt nicht mehr in get_feed enthalten'
);

-- Test 12: AK 2 – Grenze für eigenen Post (s_own_13h, läuft 2026-12-06 13:00 ab): um 13:00:00 nicht mehr enthalten
select is(
  (select count(*)::int from public.get_feed('2026-12-06 13:00:00+00'::timestamptz)
   where id = (select id from _feed_posts where label = 's_own_13h')),
  0,
  'Eigener Post ist exakt zum Ablaufzeitpunkt nicht mehr in get_feed enthalten'
);

-- Test 13: Missbrauchsfall – Nicht verbundene Person (Dana) sieht nur ihren eigenen Post, keinen von anderen
select set_config('request.jwt.claims', '{"sub": "44444444-4444-4444-4444-444444444444", "role": "authenticated"}', true);
select is(
  (select array_agg(id) from public.get_feed('2026-12-05 14:00:00+00'::timestamptz)
   where id in (select id from _feed_posts)),
  array[(select id from _feed_posts where label = 'd_c3_13h30')],
  'Nicht verbundene Person sieht in get_feed nur eigene Posts'
);

-- =========================================================================
-- 3. open_feed und user_state (letzter Besuch, keine Lesespuren)
-- =========================================================================

select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

-- Test 14: AK 4 – Erster Aufruf von open_feed liefert null
select is(
  public.open_feed('2026-12-05 14:00:00+00'::timestamptz),
  null::timestamptz,
  'Erster Aufruf von open_feed liefert null'
);

-- Test 15: AK 4 – Nach dem ersten Aufruf steht der Zeitpunkt in user_state
select is(
  (select feed_seen_at from public.user_state where user_id = '22222222-2222-2222-2222-222222222222'),
  '2026-12-05 14:00:00+00'::timestamptz,
  'Erster Aufruf von open_feed speichert feed_seen_at in user_state'
);

-- Test 16: AK 4 – Zweiter Aufruf liefert den Zeitpunkt des ersten
select is(
  public.open_feed('2026-12-05 15:30:00+00'::timestamptz),
  '2026-12-05 14:00:00+00'::timestamptz,
  'Zweiter Aufruf von open_feed liefert den bisherigen Zeitpunkt zurück'
);

-- Test 17: AK 4 – Danach steht der neue Zeitpunkt in user_state
select is(
  (select feed_seen_at from public.user_state where user_id = '22222222-2222-2222-2222-222222222222'),
  '2026-12-05 15:30:00+00'::timestamptz,
  'Zweiter Aufruf von open_feed aktualisiert feed_seen_at in user_state'
);

-- Als Björn handeln
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

-- Test 18: AK 5 / Missbrauchsfall – Niemand liest user_state einer anderen Person
select is(
  (select count(*)::int from public.user_state where user_id = '22222222-2222-2222-2222-222222222222'),
  0,
  'Fremdes feed_seen_at in user_state ist nicht lesbar'
);

-- Test 19: Missbrauchsfall – open_feed ändert nur die eigene Zeile, nicht die einer anderen Person
select public.open_feed('2026-12-05 16:00:00+00'::timestamptz);

reset role;
select is(
  (select feed_seen_at from public.user_state where user_id = '22222222-2222-2222-2222-222222222222'),
  '2026-12-05 15:30:00+00'::timestamptz,
  'open_feed einer anderen Person verändert das eigene feed_seen_at nicht'
);

-- =========================================================================
-- 4. Missbrauchsfälle – direkte Schreibzugriffe auf user_state verweigert
-- =========================================================================

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

-- Test 20: Direktes INSERT (eigene Zeile) verweigert
select throws_ok(
  $$ insert into public.user_state (user_id, feed_seen_at)
     values ('11111111-1111-1111-1111-111111111111', '2099-01-01 00:00:00+00'::timestamptz) $$,
  '42501',
  null,
  'Direktes INSERT in user_state (eigene Zeile) wird verweigert'
);

-- Test 21: Direktes INSERT (fremde Zeile) verweigert
select throws_ok(
  $$ insert into public.user_state (user_id, feed_seen_at)
     values ('44444444-4444-4444-4444-444444444444', '2026-12-05 16:00:00+00'::timestamptz) $$,
  '42501',
  null,
  'Direktes INSERT in user_state (fremde Zeile) wird verweigert'
);

-- Test 22: Direktes UPDATE (eigene Zeile) verweigert
select throws_ok(
  $$ update public.user_state set feed_seen_at = '2099-01-01 00:00:00+00'::timestamptz
     where user_id = '11111111-1111-1111-1111-111111111111' $$,
  '42501',
  null,
  'Direktes UPDATE auf user_state (eigene Zeile) wird verweigert'
);

-- Test 23: Direktes UPDATE (fremde Zeile) verweigert
select throws_ok(
  $$ update public.user_state set feed_seen_at = '2026-12-05 17:00:00+00'::timestamptz
     where user_id = '22222222-2222-2222-2222-222222222222' $$,
  '42501',
  null,
  'Direktes UPDATE auf user_state (fremde Zeile) wird verweigert'
);

-- Test 24: Direktes DELETE auf user_state verweigert
select throws_ok(
  $$ delete from public.user_state
     where user_id = '11111111-1111-1111-1111-111111111111' $$,
  '42501',
  null,
  'Direktes DELETE auf user_state wird verweigert'
);

-- =========================================================================
-- 5. Serverzeit über die API (request.method gesetzt -> p_now ignoriert)
-- =========================================================================

select set_config('request.method', 'POST', true);
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

-- Test 25: AK 3 / Missbrauchsfall – API-Aufruf get_feed mit altem p_now liefert keinen fremden abgelaufenen Post
select is(
  (select count(*)::int from public.get_feed('2020-01-01 12:00:00+00'::timestamptz)
   where id = (select id from _feed_posts where label = 'b_api_old')),
  0,
  'API-Aufruf von get_feed ignoriert altes p_now: fremder abgelaufener Post bleibt unsichtbar'
);

-- Test 26: AK 3 / Missbrauchsfall – API-Aufruf get_feed mit altem p_now liefert keinen eigenen abgelaufenen Post
select is(
  (select count(*)::int from public.get_feed('2020-01-01 12:00:00+00'::timestamptz)
   where id = (select id from _feed_posts where label = 's_api_old')),
  0,
  'API-Aufruf von get_feed ignoriert altes p_now: eigener abgelaufener Post bleibt verborgen'
);

-- Test 27: AK 4 / Missbrauchsfall – API-Aufruf open_feed mit künftigem p_now speichert Serverzeit now()
select public.open_feed('2099-01-01 00:00:00+00'::timestamptz);

reset role;
select is(
  (select feed_seen_at from public.user_state where user_id = '22222222-2222-2222-2222-222222222222'),
  now(),
  'API-Aufruf von open_feed ignoriert künftiges p_now und nutzt Serverzeit now()'
);

select set_config('request.method', '', true);

-- =========================================================================
-- 6. Missbrauchsfälle ohne Login (anon)
-- =========================================================================

set local role anon;

-- Test 28: user_state ohne Login nicht lesbar
select throws_ok(
  $$ select * from public.user_state $$,
  '42501',
  null,
  'user_state ist ohne Login nicht lesbar'
);

-- Test 29: get_feed ohne Login nicht aufrufbar
select throws_ok(
  $$ select * from public.get_feed() $$,
  '42501',
  null,
  'get_feed ist ohne Login nicht aufrufbar'
);

-- Test 30: open_feed ohne Login nicht aufrufbar
select throws_ok(
  $$ select public.open_feed() $$,
  '42501',
  null,
  'open_feed ist ohne Login nicht aufrufbar'
);

reset role;

select * from finish();
rollback;
