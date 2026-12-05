-- Story 1: Profil bearbeiten (docs/specs/01-profil-bearbeiten.md)

-- 1. Trimmen und null – gilt auch für Zugriffe an der App vorbei.
--    Der Trigger läuft vor den Check-Constraints, die Längengrenzen gelten
--    damit nach dem Trimmen. Der Anzeigename wird nur getrimmt, nie null:
--    leer verletzt weiterhin den bestehenden Check-Constraint.
create function public.normalize_profile()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.display_name := btrim(new.display_name, E' \t\r\n');
  new.bio          := nullif(btrim(new.bio, E' \t\r\n'), '');
  new.pronouns     := nullif(btrim(new.pronouns, E' \t\r\n'), '');
  return new;
end;
$$;

revoke execute on function public.normalize_profile() from public, anon, authenticated;

create trigger profiles_normalize
  before insert or update on public.profiles
  for each row execute function public.normalize_profile();

-- 2. Bildpfade dürfen nur auf die eigenen Dateien zeigen.
alter table public.profiles
  add constraint profiles_avatar_path_own
    check (avatar_path is null or avatar_path = id::text || '/avatar.jpg'),
  add constraint profiles_favorite_photo_path_own
    check (favorite_photo_path is null or favorite_photo_path = id::text || '/favorite.jpg');

-- 3. Privater Bucket: nur JPEG (die App wandelt jedes Bild um), höchstens 5 MB.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('profile-images', 'profile-images', false, 5242880, array['image/jpeg']);

-- 4. Storage-Policies: Jede Person darf genau ihre zwei Dateien lesen,
--    anlegen, ersetzen und löschen. Lesen durch Verbundene folgt mit Story 2.
create policy "profile-images: eigene Bilder lesen"
  on storage.objects for select
  to authenticated
  using (
    bucket_id = 'profile-images'
    and name in ((select auth.uid())::text || '/avatar.jpg', (select auth.uid())::text || '/favorite.jpg')
  );

create policy "profile-images: eigene Bilder hochladen"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'profile-images'
    and name in ((select auth.uid())::text || '/avatar.jpg', (select auth.uid())::text || '/favorite.jpg')
  );

create policy "profile-images: eigene Bilder ersetzen"
  on storage.objects for update
  to authenticated
  using (
    bucket_id = 'profile-images'
    and name in ((select auth.uid())::text || '/avatar.jpg', (select auth.uid())::text || '/favorite.jpg')
  )
  with check (
    bucket_id = 'profile-images'
    and name in ((select auth.uid())::text || '/avatar.jpg', (select auth.uid())::text || '/favorite.jpg')
  );

create policy "profile-images: eigene Bilder löschen"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'profile-images'
    and name in ((select auth.uid())::text || '/avatar.jpg', (select auth.uid())::text || '/favorite.jpg')
  );
