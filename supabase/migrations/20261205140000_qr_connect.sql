-- Story 2: Verbinden per QR-Code (docs/specs/02-qr-verbindung.md)

create extension if not exists pgcrypto with schema extensions;

-- 1. Verbindungen: gerichtet, zwei Zeilen pro Freundschaft. Jede Person sieht
--    nur ihre eigenen Zeilen und damit nie, in welchem Kreis sie bei anderen steht.
create table public.connections (
  owner_id     uuid        not null references public.profiles (id) on delete cascade,
  friend_id    uuid        not null references public.profiles (id) on delete cascade,
  circle_level smallint    not null default 3 check (circle_level between 1 and 3),
  connected_at timestamptz not null default now(),
  primary key (owner_id, friend_id),
  constraint connections_not_self check (owner_id <> friend_id)
);

comment on table public.connections is 'Gerichtete Verbindung: owner_id hat friend_id in Kreis circle_level einsortiert.';

create index connections_friend_id_idx on public.connections (friend_id);

alter table public.connections enable row level security;

create policy "connections: eigene Zeilen lesen"
  on public.connections for select
  to authenticated
  using (owner_id = (select auth.uid()));

-- Anlegen nur über connect_via_qr; Ändern und Löschen folgen mit Story 3 und 9.
revoke all on public.connections from anon, authenticated;
grant select on public.connections to authenticated;

-- 2. QR-Tokens: gespeichert wird nur der SHA-256-Hash. Für Nutzer nicht lesbar,
--    Zugriff nur über die beiden Funktionen unten.
create table public.qr_tokens (
  token_hash text        primary key check (token_hash ~ '^[0-9a-f]{64}$'),
  user_id    uuid        not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null,
  expires_at timestamptz not null,
  used_at    timestamptz,
  used_by    uuid        references public.profiles (id) on delete set null,
  constraint qr_tokens_lifetime check (expires_at = created_at + interval '30 seconds')
);

comment on table public.qr_tokens is 'Rotierende QR-Tokens (nur Hash), 30 Sekunden gültig, einmal verwendbar.';

create index qr_tokens_user_id_idx on public.qr_tokens (user_id);

alter table public.qr_tokens enable row level security;
revoke all on public.qr_tokens from anon, authenticated;

-- 3. Zeit: p_now gibt es nur für Tests (Grenzen wie 12:00:29.999 exakt prüfen).
--    Kommt der Aufruf über die API (PostgREST setzt request.method), gilt immer
--    die Serverzeit. Sonst könnte ein Client mit einer alten Zeit einen
--    abgelaufenen Code einlösen oder mit einer Zeit in der Zukunft einen
--    Code erzeugen, der länger als 30 Sekunden gilt.
create function public.effective_now(p_now timestamptz)
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select case
    when coalesce(current_setting('request.method', true), '') = '' then coalesce(p_now, now())
    else now()
  end;
$$;

revoke execute on function public.effective_now(timestamptz) from public, anon, authenticated;

-- 4. Token erzeugen: 32 Zufallsbytes als 64 Hex-Zeichen. Abgelaufene Tokens
--    derselben Person werden dabei gelöscht.
create function public.create_qr_token(p_now timestamptz default now())
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me    uuid        := auth.uid();
  v_now   timestamptz := public.effective_now(p_now);
  v_token text;
begin
  if v_me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  delete from public.qr_tokens where user_id = v_me and expires_at <= v_now;

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  insert into public.qr_tokens (token_hash, user_id, created_at, expires_at)
  values (encode(sha256(convert_to(v_token, 'UTF8')), 'hex'), v_me, v_now, v_now + interval '30 seconds');

  return v_token;
end;
$$;

-- 5. Token einlösen. Die Zeile wird mit FOR UPDATE gesperrt: Scannen zwei
--    Personen gleichzeitig, wartet die zweite und sieht danach used_at gesetzt
--    (token_used). Die Prüfreihenfolge ist fest, die Fehlerschlüssel übersetzt die App.
--    Eine Sperre pro Personenpaar verhindert Deadlocks, wenn sich zwei Personen
--    gleichzeitig gegenseitig scannen.
create function public.connect_via_qr(p_token text, p_now timestamptz default now())
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me    uuid        := auth.uid();
  v_now   timestamptz := public.effective_now(p_now);
  v_token public.qr_tokens%rowtype;
begin
  if v_me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then
    raise exception 'token_invalid';
  end if;

  select * into v_token
  from public.qr_tokens
  where token_hash = encode(sha256(convert_to(p_token, 'UTF8')), 'hex')
  for update;

  if not found then
    raise exception 'token_invalid';
  end if;
  if v_token.user_id = v_me then
    raise exception 'token_own';
  end if;
  if v_token.used_at is not null then
    raise exception 'token_used';
  end if;
  if v_now >= v_token.expires_at then
    raise exception 'token_expired';
  end if;

  -- Paar-Sperre: Scannen sich zwei Personen gleichzeitig gegenseitig, wartet
  -- die zweite Einlösung hier, sieht danach die Verbindung und bekommt
  -- already_connected – statt eines Deadlocks beim Einfügen in umgekehrter Reihenfolge.
  perform pg_advisory_xact_lock(
    hashtextextended(least(v_me, v_token.user_id)::text || greatest(v_me, v_token.user_id)::text, 0)
  );

  if exists (select 1 from public.connections where owner_id = v_me and friend_id = v_token.user_id) then
    raise exception 'already_connected';
  end if;

  insert into public.connections (owner_id, friend_id, circle_level, connected_at)
  values (v_token.user_id, v_me, 3, v_now),
         (v_me, v_token.user_id, 3, v_now);

  update public.qr_tokens
  set used_at = v_now, used_by = v_me
  where token_hash = v_token.token_hash;

  return v_token.user_id;
exception
  -- Zwei verschiedene Codes derselben Person gleichzeitig eingelöst.
  when unique_violation then
    raise exception 'already_connected';
end;
$$;

revoke execute on function public.create_qr_token(timestamptz) from public, anon;
revoke execute on function public.connect_via_qr(text, timestamptz) from public, anon;
grant execute on function public.create_qr_token(timestamptz) to authenticated;
grant execute on function public.connect_via_qr(text, timestamptz) to authenticated;

-- 6. Profile: Verbundene lesen sich gegenseitig, aber nur ausgewählte Spalten
--    (kein is_admin, auch nicht beim eigenen Profil).
revoke select on public.profiles from authenticated;
grant select (id, display_name, bio, pronouns, avatar_path, favorite_photo_path, created_at)
  on public.profiles to authenticated;

create policy "profiles: Verbundene lesen"
  on public.profiles for select
  to authenticated
  using (
    exists (
      select 1 from public.connections c
      where c.owner_id = (select auth.uid()) and c.friend_id = profiles.id
    )
  );

-- 7. Profilbilder: Verbundene dürfen die beiden Bilder der anderen Person lesen.
create policy "profile-images: Bilder von Verbundenen lesen"
  on storage.objects for select
  to authenticated
  using (
    bucket_id = 'profile-images'
    and exists (
      select 1 from public.connections c
      where c.owner_id = (select auth.uid())
        and objects.name in (c.friend_id::text || '/avatar.jpg', c.friend_id::text || '/favorite.jpg')
    )
  );
