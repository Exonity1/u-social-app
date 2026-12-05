-- Story 3: Kreise verwalten (docs/specs/03-kreise-verwalten.md)

-- 1. Letzter Kontakt: je Zeile (Blickrichtung), Sortierung der Freundesliste.
--    Bestehende Verbindungen starten mit connected_at. Story 7 und 8 setzen
--    den Wert später bei DMs und Kommentaren.
alter table public.connections add column last_contact_at timestamptz;
update public.connections set last_contact_at = connected_at;
alter table public.connections alter column last_contact_at set not null;

comment on column public.connections.last_contact_at is
  'Zeitpunkt des letzten Kontakts aus Sicht von owner_id; nur die Datenbank setzt ihn.';

create index connections_owner_last_contact_idx
  on public.connections (owner_id, last_contact_at desc, connected_at desc);

-- 2. connect_via_qr setzt last_contact_at mit (Story-2-Migration bleibt unverändert).
--    Rechte bleiben bei create or replace erhalten.
create or replace function public.connect_via_qr(p_token text, p_now timestamptz default now())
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

  insert into public.connections (owner_id, friend_id, circle_level, connected_at, last_contact_at)
  values (v_token.user_id, v_me, 3, v_now, v_now),
         (v_me, v_token.user_id, 3, v_now, v_now);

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

-- 3. Kreis ändern: nur die Spalte circle_level und nur in eigenen Zeilen.
--    friend_id, owner_id, connected_at und last_contact_at bleiben gesperrt,
--    sonst könnte man sich ohne QR-Code verbinden oder die Sortierung fälschen.
grant update (circle_level) on public.connections to authenticated;

create policy "connections: eigenen Kreis ändern"
  on public.connections for update
  to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

-- 4. Eigene Kreisnamen. Fehlt eine Zeile, zeigt die App den Standardnamen.
create table public.circle_names (
  owner_id     uuid     not null references public.profiles (id) on delete cascade,
  circle_level smallint not null check (circle_level between 1 and 3),
  name         text     not null check (char_length(name) between 1 and 30),
  primary key (owner_id, circle_level)
);

comment on table public.circle_names is 'Eigene Namen für die drei Kreise; nur für die eigene Person sichtbar.';

-- Trimmen vor den Check-Constraints. Anders als bio/pronouns (Story 1) wird ein
-- leerer Name nicht zu null: Er soll an der Längenregel scheitern. Zurücksetzen
-- auf den Standardnamen heißt: Zeile löschen.
create function public.normalize_circle_name()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.name := btrim(new.name, E' \t\r\n');
  return new;
end;
$$;

revoke execute on function public.normalize_circle_name() from public, anon, authenticated;

create trigger circle_names_normalize
  before insert or update on public.circle_names
  for each row execute function public.normalize_circle_name();

alter table public.circle_names enable row level security;

create policy "circle_names: eigene lesen"
  on public.circle_names for select
  to authenticated
  using (owner_id = (select auth.uid()));

create policy "circle_names: eigene anlegen"
  on public.circle_names for insert
  to authenticated
  with check (owner_id = (select auth.uid()));

create policy "circle_names: eigene ändern"
  on public.circle_names for update
  to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy "circle_names: eigene löschen"
  on public.circle_names for delete
  to authenticated
  using (owner_id = (select auth.uid()));

-- Ändern nur des Namens: owner_id und circle_level einer Zeile bleiben fest.
revoke all on public.circle_names from anon, authenticated;
grant select, insert, delete on public.circle_names to authenticated;
grant update (name) on public.circle_names to authenticated;
