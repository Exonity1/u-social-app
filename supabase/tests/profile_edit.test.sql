-- pgTAP-Tests für Story 1: Profil bearbeiten (Trim/Null-Trigger, Längengrenzen, Storage-Bucket & RLS).
-- Quelle: docs/specs/01-profil-bearbeiten.md
-- Ausführen mit: npm run db:test
begin;
create extension if not exists pgtap with schema extensions;

select plan(37);

-- Testdaten: zwei Nutzer (Björn und Saskia)
insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'bjoern@test.de', '{"display_name": "Björn"}'),
  ('22222222-2222-2222-2222-222222222222', 'saskia@test.de', '{"display_name": "Saskia"}');

-- =========================================================================
-- 1. Trigger (Trimmen & null) sowie Längengrenzen auf public.profiles
-- =========================================================================

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

-- Test 1: Anzeigename mit Leerzeichen am Rand wird getrimmt gespeichert
update public.profiles
set display_name = '  Björn Neu  '
where id = '11111111-1111-1111-1111-111111111111';

select is(
  (select display_name from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  'Björn Neu',
  'Anzeigename mit Leerzeichen am Rand wird getrimmt gespeichert'
);

-- Test 2: Anzeigename genau 50 Zeichen plus Leerzeichen am Rand wird gespeichert
update public.profiles
set display_name = '  ' || repeat('a', 50) || '  '
where id = '11111111-1111-1111-1111-111111111111';

select is(
  (select display_name from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  repeat('a', 50),
  'Anzeigename mit genau 50 Zeichen nach dem Trimmen wird gespeichert'
);

-- Test 3: Anzeigename mit 51 Zeichen wird abgelehnt
select throws_ok(
  $$ update public.profiles set display_name = repeat('a', 51) where id = '11111111-1111-1111-1111-111111111111' $$,
  '23514',
  null,
  'Anzeigename mit 51 Zeichen wird vom Check-Constraint abgelehnt'
);

-- Test 4: Anzeigename nur aus Leerzeichen wird abgelehnt
select throws_ok(
  $$ update public.profiles set display_name = '   ' where id = '11111111-1111-1111-1111-111111111111' $$,
  '23514',
  null,
  'Anzeigename nur aus Leerzeichen wird abgelehnt'
);

-- Test 5: Bio mit Leerzeichen am Rand wird getrimmt gespeichert
update public.profiles
set bio = '  Mag 3D-Druck  '
where id = '11111111-1111-1111-1111-111111111111';

select is(
  (select bio from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  'Mag 3D-Druck',
  'Bio mit Leerzeichen am Rand wird getrimmt gespeichert'
);

-- Test 6: Bio genau 300 Zeichen plus Leerzeichen am Rand wird gespeichert (Grenze nach dem Trimmen)
update public.profiles
set bio = '   ' || repeat('b', 300) || '   '
where id = '11111111-1111-1111-1111-111111111111';

select is(
  (select bio from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  repeat('b', 300),
  'Bio mit genau 300 Zeichen nach dem Trimmen wird gespeichert'
);

-- Test 7: Bio mit 301 Zeichen wird abgelehnt
select throws_ok(
  $$ update public.profiles set bio = repeat('b', 301) where id = '11111111-1111-1111-1111-111111111111' $$,
  '23514',
  null,
  'Bio mit 301 Zeichen wird abgelehnt'
);

-- Test 8: Missbrauchsfall – Bio mit 10.000 Zeichen wird abgelehnt
select throws_ok(
  $$ update public.profiles set bio = repeat('x', 10000) where id = '11111111-1111-1111-1111-111111111111' $$,
  '23514',
  null,
  'Bio mit 10.000 Zeichen wird vom Check-Constraint abgelehnt'
);

-- Test 9: Bio nur aus Leerzeichen wird zu null normalisiert
update public.profiles
set bio = '    '
where id = '11111111-1111-1111-1111-111111111111';

select is(
  (select bio from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  null,
  'Bio mit nur Leerzeichen wird als null gespeichert'
);

-- Test 10: Pronomen mit Leerzeichen am Rand wird getrimmt gespeichert
update public.profiles
set pronouns = '  er/ihm  '
where id = '11111111-1111-1111-1111-111111111111';

select is(
  (select pronouns from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  'er/ihm',
  'Pronomen mit Leerzeichen am Rand wird getrimmt gespeichert'
);

-- Test 11: Pronomen genau 30 Zeichen plus Leerzeichen am Rand wird gespeichert
update public.profiles
set pronouns = '  ' || repeat('p', 30) || '  '
where id = '11111111-1111-1111-1111-111111111111';

select is(
  (select pronouns from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  repeat('p', 30),
  'Pronomen mit genau 30 Zeichen nach dem Trimmen wird gespeichert'
);

-- Test 12: Pronomen mit 31 Zeichen wird abgelehnt
select throws_ok(
  $$ update public.profiles set pronouns = repeat('p', 31) where id = '11111111-1111-1111-1111-111111111111' $$,
  '23514',
  null,
  'Pronomen mit 31 Zeichen wird abgelehnt'
);

-- Test 13: Pronomen leer oder nur aus Leerzeichen wird zu null normalisiert
update public.profiles
set pronouns = '   '
where id = '11111111-1111-1111-1111-111111111111';

select is(
  (select pronouns from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  null,
  'Pronomen mit nur Leerzeichen wird als null gespeichert'
);

-- Test 14: Eigene gültige Bildpfade können gesetzt werden
update public.profiles
set avatar_path = '11111111-1111-1111-1111-111111111111/avatar.jpg',
    favorite_photo_path = '11111111-1111-1111-1111-111111111111/favorite.jpg'
where id = '11111111-1111-1111-1111-111111111111';

select is(
  (select avatar_path = '11111111-1111-1111-1111-111111111111/avatar.jpg'
      and favorite_photo_path = '11111111-1111-1111-1111-111111111111/favorite.jpg'
   from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  true,
  'Eigene gültige Bildpfade werden im Profil gespeichert'
);

-- Test 15: Bildpfade im eigenen Profil können wieder auf null zurückgesetzt werden
update public.profiles
set avatar_path = null,
    favorite_photo_path = null
where id = '11111111-1111-1111-1111-111111111111';

select is(
  (select avatar_path is null and favorite_photo_path is null
   from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  true,
  'avatar_path und favorite_photo_path können im eigenen Profil auf null zurückgesetzt werden'
);

-- Test 16: Missbrauchsfall – avatar_path mit fremder Nutzer-ID wird abgelehnt (23514 = check_violation)
select throws_ok(
  $$ update public.profiles
     set avatar_path = '22222222-2222-2222-2222-222222222222/avatar.jpg'
     where id = '11111111-1111-1111-1111-111111111111' $$,
  '23514',
  null,
  'avatar_path mit fremder Nutzer-ID wird vom Check-Constraint abgelehnt'
);

-- Test 17: Missbrauchsfall – avatar_path mit beliebigem anderem Pfad wird abgelehnt
select throws_ok(
  $$ update public.profiles
     set avatar_path = 'x.jpg'
     where id = '11111111-1111-1111-1111-111111111111' $$,
  '23514',
  null,
  'avatar_path mit beliebigem anderem Pfad wird vom Check-Constraint abgelehnt'
);

-- Test 18: Missbrauchsfall – avatar_path mit Path-Traversal wird abgelehnt
select throws_ok(
  $$ update public.profiles
     set avatar_path = '11111111-1111-1111-1111-111111111111/../22222222-2222-2222-2222-222222222222/avatar.jpg'
     where id = '11111111-1111-1111-1111-111111111111' $$,
  '23514',
  null,
  'avatar_path mit Path-Traversal wird vom Check-Constraint abgelehnt'
);

-- Test 19: Missbrauchsfall – favorite_photo_path mit fremder Nutzer-ID wird abgelehnt
select throws_ok(
  $$ update public.profiles
     set favorite_photo_path = '22222222-2222-2222-2222-222222222222/favorite.jpg'
     where id = '11111111-1111-1111-1111-111111111111' $$,
  '23514',
  null,
  'favorite_photo_path mit fremder Nutzer-ID wird vom Check-Constraint abgelehnt'
);

-- Test 20: Missbrauchsfall – favorite_photo_path mit beliebigem anderem Pfad wird abgelehnt
select throws_ok(
  $$ update public.profiles
     set favorite_photo_path = 'x.jpg'
     where id = '11111111-1111-1111-1111-111111111111' $$,
  '23514',
  null,
  'favorite_photo_path mit beliebigem anderem Pfad wird vom Check-Constraint abgelehnt'
);

-- Test 21: Missbrauchsfall – favorite_photo_path mit Path-Traversal wird abgelehnt
select throws_ok(
  $$ update public.profiles
     set favorite_photo_path = '11111111-1111-1111-1111-111111111111/../22222222-2222-2222-2222-222222222222/favorite.jpg'
     where id = '11111111-1111-1111-1111-111111111111' $$,
  '23514',
  null,
  'favorite_photo_path mit Path-Traversal wird vom Check-Constraint abgelehnt'
);

-- =========================================================================
-- 2. Storage-Bucket profile-images: Konfiguration
-- =========================================================================

reset role;

-- Test 22: Bucket profile-images existiert
select is(
  (select count(*)::int from storage.buckets where id = 'profile-images'),
  1,
  'Storage-Bucket profile-images existiert'
);

-- Test 23: Bucket ist privat
select is(
  (select public from storage.buckets where id = 'profile-images'),
  false,
  'Storage-Bucket profile-images ist privat'
);

-- Test 24: Bucket erlaubt ausschließlich image/jpeg
select is(
  (select allowed_mime_types from storage.buckets where id = 'profile-images'),
  array['image/jpeg']::text[],
  'Storage-Bucket profile-images erlaubt ausschließlich image/jpeg'
);

-- Test 25: Bucket begrenzt Dateigröße auf 5 MB (5242880 Bytes)
select is(
  (select file_size_limit from storage.buckets where id = 'profile-images'),
  5242880::bigint,
  'Storage-Bucket profile-images hat ein Dateigrößenlimit von 5 MB'
);

-- =========================================================================
-- 3. Storage-Policies auf storage.objects für profile-images
-- =========================================================================

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

-- Test 26: Eigenes Profilbild hochladen erlaubt
select lives_ok(
  $$ insert into storage.objects (bucket_id, name)
     values ('profile-images', '11111111-1111-1111-1111-111111111111/avatar.jpg') $$,
  'Nutzer kann Profilbild im eigenen Ordner hochladen'
);

-- Test 27: Eigenes Lieblingsfoto hochladen erlaubt
select lives_ok(
  $$ insert into storage.objects (bucket_id, name)
     values ('profile-images', '11111111-1111-1111-1111-111111111111/favorite.jpg') $$,
  'Nutzer kann Lieblingsfoto im eigenen Ordner hochladen'
);

-- Test 28: Eigenes Profilbild überschreiben (UPDATE) erlaubt
select lives_ok(
  $$ update storage.objects
     set metadata = '{"size": 1234}'::jsonb
     where bucket_id = 'profile-images'
       and name = '11111111-1111-1111-1111-111111111111/avatar.jpg' $$,
  'Nutzer kann eigenes Profilbild aktualisieren'
);

-- Test 29: Eigene Dateien lesen erlaubt
select is(
  (select count(*)::int from storage.objects where bucket_id = 'profile-images'),
  2,
  'Nutzer sieht seine eigenen Bilder im Bucket profile-images'
);

-- Test 30: Missbrauchsfall – Upload in fremden Nutzerordner wird abgelehnt
select throws_ok(
  $$ insert into storage.objects (bucket_id, name)
     values ('profile-images', '22222222-2222-2222-2222-222222222222/avatar.jpg') $$,
  '42501',
  null,
  'Upload in den Ordner eines anderen Nutzers wird von der Storage-Policy abgelehnt'
);

-- Test 31: Missbrauchsfall – Upload im Bucket-Root ohne eigenen Nutzerordner wird abgelehnt
select throws_ok(
  $$ insert into storage.objects (bucket_id, name)
     values ('profile-images', 'avatar.jpg') $$,
  '42501',
  null,
  'Upload ohne eigenen Nutzerordner wird von der Storage-Policy abgelehnt'
);

-- Saskia legt ihr eigenes Profilbild an (als Admin vorbereitet)
reset role;
insert into storage.objects (bucket_id, name, metadata)
values ('profile-images', '22222222-2222-2222-2222-222222222222/avatar.jpg', '{"origin": "saskia"}'::jsonb);

-- Zurück als Björn
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

-- Test 32: Missbrauchsfall – Fremdes Profilbild lesen liefert nichts
select is(
  (select count(*)::int from storage.objects
   where bucket_id = 'profile-images'
     and name = '22222222-2222-2222-2222-222222222222/avatar.jpg'),
  0,
  'Fremdes Profilbild ist über Storage nicht lesbar'
);

-- Test 33: Missbrauchsfall – Fremdes Profilbild ändern verändert nichts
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
  'Fremdes Profilbild kann nicht geändert werden'
);

-- Test 34: Missbrauchsfall – Fremdes Profilbild löschen löscht nichts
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
  'Fremdes Profilbild kann nicht gelöscht werden'
);

-- Test 35: Eigenes Bild löschen funktioniert
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);
select set_config('storage.allow_delete_query', 'true', true);

delete from storage.objects
where bucket_id = 'profile-images'
  and name = '11111111-1111-1111-1111-111111111111/favorite.jpg';

reset role;
select is(
  (select count(*)::int from storage.objects
   where bucket_id = 'profile-images'
     and name = '11111111-1111-1111-1111-111111111111/favorite.jpg'),
  0,
  'Nutzer kann sein eigenes Bild aus profile-images löschen'
);

-- Test 36 & 37: Anonyme Besucher können weder lesen noch hochladen
set local role anon;

select is(
  (select count(*)::int from storage.objects where bucket_id = 'profile-images'),
  0,
  'Ohne Login sind keine Bilder in profile-images lesbar'
);

select throws_ok(
  $$ insert into storage.objects (bucket_id, name)
     values ('profile-images', '11111111-1111-1111-1111-111111111111/hack.jpg') $$,
  '42501',
  null,
  'Ohne Login ist kein Upload in profile-images möglich'
);

reset role;

select * from finish();
rollback;
