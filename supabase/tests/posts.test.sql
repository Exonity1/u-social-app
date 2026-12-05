-- pgTAP-Tests für Story 4: Text-Post mit Sichtbarkeit (Fachregel 1) und Ablauf (Fachregel 2).
-- Quelle: docs/specs/04-text-post.md
-- Ausführen mit: npm run db:test
begin;
create extension if not exists pgtap with schema extensions;

select plan(43);

-- Testdaten: vier Nutzer (Björn = Autor, Saskia = Kreis 1, Clara = Kreis 3, Dana = nicht verbunden)
insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'bjoern@test.de', '{"display_name": "Björn"}'),
  ('22222222-2222-2222-2222-222222222222', 'saskia@test.de', '{"display_name": "Saskia"}'),
  ('33333333-3333-3333-3333-333333333333', 'clara@test.de',  '{"display_name": "Clara"}'),
  ('44444444-4444-4444-4444-444444444444', 'dana@test.de',   '{"display_name": "Dana"}');

-- Verbindungen einrichten: Björn <-> Saskia (Björn hat Saskia in Kreis 1, Saskia hat Björn in Kreis 1),
-- Björn <-> Clara (Björn hat Clara in Kreis 3). Dana ist mit niemandem verbunden.
insert into public.connections (owner_id, friend_id, circle_level, connected_at, last_contact_at) values
  ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 1, '2026-12-05 11:00:00+00', '2026-12-05 11:00:00+00'),
  ('22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 1, '2026-12-05 11:00:00+00', '2026-12-05 11:00:00+00'),
  ('11111111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333333', 3, '2026-12-05 11:00:00+00', '2026-12-05 11:00:00+00'),
  ('33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', 3, '2026-12-05 11:00:00+00', '2026-12-05 11:00:00+00');

create temp table _posts (
  label text primary key,
  id uuid not null
);
grant all on table _posts to authenticated;

-- =========================================================================
-- 1. Struktur und RLS
-- =========================================================================

-- Test 1: Tabelle posts existiert
select has_table('public', 'posts', 'Tabelle posts existiert');

-- Test 2: Tabelle post_audiences existiert
select has_table('public', 'post_audiences', 'Tabelle post_audiences existiert');

-- Test 3: Missbrauchsfall – posts enthält keine Kreisangabe, die Betrachter lesen könnten
-- Die Auslagerung nach post_audiences schützt die geheime Einsortierung nur,
-- wenn posts selbst keine Spalte max_circle hat.
select hasnt_column('public', 'posts', 'max_circle', 'posts hat keine Spalte max_circle');

-- Test 4: RLS auf posts aktiviert
select is(
  (select relrowsecurity from pg_class where oid = 'public.posts'::regclass),
  true,
  'RLS ist auf posts aktiviert'
);

-- Test 5: RLS auf post_audiences aktiviert
select is(
  (select relrowsecurity from pg_class where oid = 'public.post_audiences'::regclass),
  true,
  'RLS ist auf post_audiences aktiviert'
);

-- =========================================================================
-- 2. create_post: Ablauf, Text- und Kreisregeln
-- =========================================================================

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

-- Test 6: AK 1 & AK 9 – Post mit 24 h angelegt, Text getrimmt, expires_at = created_at + 24 h
insert into _posts (label, id)
values ('p_c1_24h', public.create_post('  Hallo Kreis 1  ', 1, 24, '2026-12-05 12:00:00+00'::timestamptz));

select is(
  (select type = 'text'
      and author_id = '11111111-1111-1111-1111-111111111111'
      and body = 'Hallo Kreis 1'
      and duration_hours = 24
      and created_at = '2026-12-05 12:00:00+00'::timestamptz
      and expires_at = '2026-12-06 12:00:00+00'::timestamptz
   from public.posts where id = (select id from _posts where label = 'p_c1_24h')),
  true,
  'Post mit 24 h wird getrimmt mit expires_at = created_at + 24 h angelegt'
);

-- Test 7: AK 1 – Post mit 72 h angelegt
insert into _posts (label, id)
values ('p_c2_72h', public.create_post('Hallo Kreis 2', 2, 72, '2026-12-05 12:00:00+00'::timestamptz));

select is(
  (select duration_hours = 72 and expires_at = '2026-12-08 12:00:00+00'::timestamptz
   from public.posts where id = (select id from _posts where label = 'p_c2_72h')),
  true,
  'Post mit 72 h hat expires_at = created_at + 72 h'
);

-- Test 8: AK 1 – Post mit 168 h angelegt
insert into _posts (label, id)
values ('p_c3_168h', public.create_post('Hallo alle Kreise', 3, 168, '2026-12-05 12:00:00+00'::timestamptz));

select is(
  (select duration_hours = 168 and expires_at = '2026-12-12 12:00:00+00'::timestamptz
   from public.posts where id = (select id from _posts where label = 'p_c3_168h')),
  true,
  'Post mit 168 h hat expires_at = created_at + 168 h'
);

-- Test 9–12: AK 2 – Ungültige Dauern (0, 12, 48, 169) werden mit duration_invalid abgelehnt
select throws_matching(
  $$ select public.create_post('Test', 3, 0, '2026-12-05 12:00:00+00'::timestamptz) $$,
  'duration_invalid',
  'Dauer 0 h wird mit duration_invalid abgelehnt'
);

select throws_matching(
  $$ select public.create_post('Test', 3, 12, '2026-12-05 12:00:00+00'::timestamptz) $$,
  'duration_invalid',
  'Dauer 12 h wird mit duration_invalid abgelehnt'
);

select throws_matching(
  $$ select public.create_post('Test', 3, 48, '2026-12-05 12:00:00+00'::timestamptz) $$,
  'duration_invalid',
  'Dauer 48 h wird mit duration_invalid abgelehnt'
);

select throws_matching(
  $$ select public.create_post('Test', 3, 169, '2026-12-05 12:00:00+00'::timestamptz) $$,
  'duration_invalid',
  'Dauer 169 h wird mit duration_invalid abgelehnt'
);

-- Test 13–14: Ungültige Kreise (0, 4) werden mit circle_invalid abgelehnt
select throws_matching(
  $$ select public.create_post('Test', 0, 24, '2026-12-05 12:00:00+00'::timestamptz) $$,
  'circle_invalid',
  'Kreis 0 wird mit circle_invalid abgelehnt'
);

select throws_matching(
  $$ select public.create_post('Test', 4, 24, '2026-12-05 12:00:00+00'::timestamptz) $$,
  'circle_invalid',
  'Kreis 4 wird mit circle_invalid abgelehnt'
);

-- Test 15–16: AK 9 – Leerer Text und nur Leerzeichen werden mit body_invalid abgelehnt
select throws_matching(
  $$ select public.create_post('', 3, 24, '2026-12-05 12:00:00+00'::timestamptz) $$,
  'body_invalid',
  'Leerer Text wird mit body_invalid abgelehnt'
);

select throws_matching(
  $$ select public.create_post('   ', 3, 24, '2026-12-05 12:00:00+00'::timestamptz) $$,
  'body_invalid',
  'Text nur aus Leerzeichen wird mit body_invalid abgelehnt'
);

-- Test 17: Randfall – Genau 1000 Zeichen nach dem Trimmen werden gespeichert
insert into _posts (label, id)
values ('p_1000', public.create_post('  ' || repeat('x', 1000) || '  ', 3, 24, '2026-12-05 12:00:00+00'::timestamptz));

select is(
  (select char_length(body) from public.posts where id = (select id from _posts where label = 'p_1000')),
  1000,
  'Text mit genau 1000 Zeichen nach dem Trimmen wird gespeichert'
);

-- Test 18: Randfall / AK 9 – 1001 Zeichen werden mit body_invalid abgelehnt
select throws_matching(
  $$ select public.create_post(repeat('x', 1001), 3, 24, '2026-12-05 12:00:00+00'::timestamptz) $$,
  'body_invalid',
  'Text mit 1001 Zeichen wird mit body_invalid abgelehnt'
);

-- Test 19: Autor kann max_circle seines eigenen Posts in post_audiences lesen
select is(
  (select max_circle from public.post_audiences where post_id = (select id from _posts where label = 'p_c1_24h')),
  1::smallint,
  'Autor sieht max_circle seines eigenen Posts in post_audiences'
);

-- =========================================================================
-- 3. can_see_post und RLS auf posts: Grenze, Kreis, Richtung, Kreiswechsel
-- =========================================================================

-- Als Saskia (bei Björn in Kreis 1)
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

-- Test 20: AK 3 – Um 12:00 + 23:59:59.999 ist der 24h-Post noch sichtbar
select is(
  public.can_see_post((select id from _posts where label = 'p_c1_24h'), '2026-12-06 11:59:59.999+00'::timestamptz),
  true,
  'Post ist eine Millisekunde vor expires_at noch sichtbar'
);

-- Test 21: AK 3 / Randfall – Genau zum Ablaufzeitpunkt (12:00 + 24:00:00) nicht mehr sichtbar
select is(
  public.can_see_post((select id from _posts where label = 'p_c1_24h'), '2026-12-06 12:00:00+00'::timestamptz),
  false,
  'Post ist genau zum Ablaufzeitpunkt nicht mehr sichtbar (p_now < expires_at)'
);

-- Test 22: AK 4 – Saskia (Kreis 1) sieht Posts bis Kreis 1 und bis Kreis 3
select is(
  public.can_see_post((select id from _posts where label = 'p_c1_24h'), '2026-12-05 12:05:00+00'::timestamptz)
    and public.can_see_post((select id from _posts where label = 'p_c3_168h'), '2026-12-05 12:05:00+00'::timestamptz),
  true,
  'Freundin in Kreis 1 sieht Posts für Kreis 1 und für Kreis 3'
);

-- Test 23: AK 4 – Clara (Kreis 3) sieht Post bis Kreis 1 nicht, aber Post bis Kreis 3 schon
select set_config('request.jwt.claims', '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);

select is(
  not public.can_see_post((select id from _posts where label = 'p_c1_24h'), '2026-12-05 12:05:00+00'::timestamptz)
    and public.can_see_post((select id from _posts where label = 'p_c3_168h'), '2026-12-05 12:05:00+00'::timestamptz),
  true,
  'Freundin in Kreis 3 sieht Post für Kreis 1 nicht, aber Post für Kreis 3'
);

-- Test 24: AK 5 – Dana (nicht verbunden) sieht keinen Post von Björn
select set_config('request.jwt.claims', '{"sub": "44444444-4444-4444-4444-444444444444", "role": "authenticated"}', true);

select is(
  not public.can_see_post((select id from _posts where label = 'p_c3_168h'), '2026-12-05 12:05:00+00'::timestamptz)
    and (select count(*)::int from public.posts where author_id = '11111111-1111-1111-1111-111111111111') = 0,
  true,
  'Nicht verbundene Person sieht keinen Post des Autors (auch nicht bis Kreis 3)'
);

-- Test 25: AK 6 – Autor sieht eigene Posts immer, auch abgelaufene
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

select is(
  public.can_see_post((select id from _posts where label = 'p_c1_24h'), '2026-12-20 12:00:00+00'::timestamptz),
  true,
  'Autor sieht seinen eigenen Post auch nach Ablauf'
);

-- Test 26: AK 7 – Björn verschiebt Saskia von Kreis 1 in Kreis 3 -> Saskia verliert sofort Zugriff
update public.connections
set circle_level = 3
where owner_id = '11111111-1111-1111-1111-111111111111'
  and friend_id = '22222222-2222-2222-2222-222222222222';

select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

select is(
  public.can_see_post((select id from _posts where label = 'p_c1_24h'), '2026-12-05 12:05:00+00'::timestamptz),
  false,
  'Nach Verschieben in einen äußeren Kreis verliert die Person sofort den Zugriff'
);

-- Test 27: AK 8 – Richtung: Saskia hat Björn in Kreis 1, Björn Saskia in Kreis 3 -> nicht sichtbar
select is(
  (select circle_level from public.connections
   where owner_id = '22222222-2222-2222-2222-222222222222'
     and friend_id = '11111111-1111-1111-1111-111111111111') = 1
    and not public.can_see_post((select id from _posts where label = 'p_c1_24h'), '2026-12-05 12:05:00+00'::timestamptz),
  true,
  'Maßgeblich ist der Kreis beim Autor, nicht wie die Betrachterin den Autor einsortiert hat'
);

-- Test 28: AK 7 – Zurück in Kreis 1 -> Saskia sieht den Post wieder
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

update public.connections
set circle_level = 1
where owner_id = '11111111-1111-1111-1111-111111111111'
  and friend_id = '22222222-2222-2222-2222-222222222222';

select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

select is(
  public.can_see_post((select id from _posts where label = 'p_c1_24h'), '2026-12-05 12:05:00+00'::timestamptz),
  true,
  'Nach Zurückschieben in Kreis 1 ist der Post wieder sichtbar'
);

-- Test 29: RLS auf public.posts filtert über can_see_post(id) mit aktueller Zeit
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

insert into _posts (label, id) values
  ('p_now_c1', public.create_post('Jetzt Kreis 1', 1, 24, now())),
  ('p_now_c3', public.create_post('Jetzt Kreis 3', 3, 24, now()));

select set_config('request.jwt.claims', '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);

select is(
  (select count(*)::int from public.posts
   where id in ((select id from _posts where label = 'p_now_c1'), (select id from _posts where label = 'p_now_c3'))),
  1,
  'RLS auf posts liefert für Kreis 3 nur den Kreis-3-Post, nicht den Kreis-1-Post'
);

-- =========================================================================
-- 4. Löschen und Missbrauchsfälle
-- =========================================================================

-- Als Saskia handeln
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

-- Test 30: Missbrauchsfall – Nicht-Autor sieht kein max_circle in post_audiences
select is(
  (select count(*)::int from public.post_audiences
   where post_id in (select id from _posts)),
  0,
  'post_audiences liefert für Nicht-Autoren nichts (max_circle bleibt geheim)'
);

-- Test 31: AK 10 / Missbrauchsfall – Fremden Post löschen hat keine Wirkung
delete from public.posts
where id = (select id from _posts where label = 'p_1000');

reset role;
select is(
  (select count(*)::int from public.posts where id = (select id from _posts where label = 'p_1000')),
  1,
  'Fremder Post kann nicht gelöscht werden'
);

-- Test 32: AK 10 – Autor löscht eigenen Post; Post und post_audiences-Zeile verschwinden
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

delete from public.posts
where id = (select id from _posts where label = 'p_1000');

reset role;
select is(
  (select (select count(*) from public.posts where id = (select id from _posts where label = 'p_1000')) = 0
      and (select count(*) from public.post_audiences where post_id = (select id from _posts where label = 'p_1000')) = 0),
  true,
  'Löschen des eigenen Posts entfernt Zeile in posts und post_audiences'
);

-- Test 33–37: Missbrauchsfälle – direktes INSERT, UPDATE und DELETE auf posts/post_audiences verweigert
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

select throws_ok(
  $$ insert into public.posts (author_id, type, body, duration_hours, created_at, expires_at)
     values ('11111111-1111-1111-1111-111111111111', 'text', 'Direkt', 24, now(), '2099-01-01 00:00:00+00'::timestamptz) $$,
  '42501',
  null,
  'Direktes INSERT in posts wird verweigert (nur über create_post)'
);

select throws_ok(
  $$ insert into public.post_audiences (post_id, max_circle)
     values ((select id from _posts where label = 'p_c1_24h'), 3) $$,
  '42501',
  null,
  'Direktes INSERT in post_audiences wird verweigert'
);

select throws_ok(
  $$ update public.posts set expires_at = '2099-01-01 00:00:00+00'::timestamptz
     where id = (select id from _posts where label = 'p_c1_24h') $$,
  '42501',
  null,
  'Ändern von expires_at auf einem eigenen Post wird verweigert'
);

select throws_ok(
  $$ update public.post_audiences set max_circle = 3
     where post_id = (select id from _posts where label = 'p_c1_24h') $$,
  '42501',
  null,
  'Direktes UPDATE auf post_audiences wird verweigert'
);

-- Missbrauchsfall – Autor kann die Kreisangabe seines Posts nicht direkt löschen.
-- Ohne Zeile in post_audiences darf ein Post nicht plötzlich anders sichtbar werden;
-- gelöscht wird post_audiences nur zusammen mit dem Post über den Fremdschlüssel.
select throws_ok(
  $$ delete from public.post_audiences
     where post_id = (select id from _posts where label = 'p_c1_24h') $$,
  '42501',
  null,
  'Direktes DELETE auf post_audiences wird verweigert'
);

-- Test 38: Missbrauchsfall – API-Aufruf create_post mit p_now in der Zukunft nutzt Serverzeit now()
insert into _posts (label, id)
values ('p_old_api', public.create_post('Alt für API-Test', 1, 24, '2020-01-01 12:00:00+00'::timestamptz));

select set_config('request.method', 'POST', true);

insert into _posts (label, id)
values ('p_future_api', public.create_post('Zukunft per API', 3, 24, '2099-01-01 00:00:00+00'::timestamptz));

reset role;
select is(
  (select created_at = now() and expires_at = now() + interval '24 hours'
   from public.posts where id = (select id from _posts where label = 'p_future_api')),
  true,
  'API-Aufruf von create_post ignoriert künftiges p_now und nutzt Serverzeit now()'
);

-- Test 39: Missbrauchsfall – API-Aufruf can_see_post mit alter p_now nutzt Serverzeit now()
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);

select is(
  public.can_see_post((select id from _posts where label = 'p_old_api'), '2020-01-01 12:05:00+00'::timestamptz),
  false,
  'API-Aufruf von can_see_post ignoriert altes p_now: abgelaufener Post bleibt unsichtbar'
);

select set_config('request.method', '', true);

-- Test 40–43: Missbrauchsfälle ohne Login (anon)
set local role anon;

select throws_ok(
  $$ select * from public.posts $$,
  '42501',
  null,
  'posts ist ohne Login nicht lesbar'
);

select throws_ok(
  $$ select * from public.post_audiences $$,
  '42501',
  null,
  'post_audiences ist ohne Login nicht lesbar'
);

select throws_ok(
  $$ select public.create_post('Anon', 3, 24) $$,
  '42501',
  null,
  'create_post ist ohne Login nicht aufrufbar'
);

select throws_ok(
  $$ select public.can_see_post('11111111-1111-1111-1111-111111111111'::uuid) $$,
  '42501',
  null,
  'can_see_post ist ohne Login nicht aufrufbar'
);

reset role;

select * from finish();
rollback;
