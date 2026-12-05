-- Story 4: Text-Post mit Sichtbarkeit und Ablauf (docs/specs/04-text-post.md)
-- Fachregel 1 (Sichtbarkeit) und Fachregel 2 (Ablauf).

-- 1. Posts. Anlegen nur über create_post; Bearbeiten ist nicht vorgesehen.
create table public.posts (
  id             uuid        primary key default gen_random_uuid(),
  author_id      uuid        not null references public.profiles (id) on delete cascade,
  type           text        not null default 'text' check (type in ('text')),
  body           text        not null check (char_length(body) between 1 and 1000),
  duration_hours smallint    not null check (duration_hours in (24, 72, 168)),
  created_at     timestamptz not null,
  expires_at     timestamptz not null,
  -- Fachregel 2 auch als Constraint: Ablauf = Erstellzeit + Dauer.
  constraint posts_expires_at_matches check (expires_at = created_at + duration_hours * interval '1 hour')
);

comment on table public.posts is 'Posts; der gewählte Kreis steht bewusst nicht hier, sondern in post_audiences.';

create index posts_author_created_idx on public.posts (author_id, created_at desc);
create index posts_created_idx on public.posts (created_at desc);

-- 2. Gewählter Kreis, nur für den Autor lesbar. Stünde max_circle in posts,
--    könnte jede Person, die den Post sieht, daraus ihren Kreis beim Autor ableiten.
create table public.post_audiences (
  post_id    uuid     primary key references public.posts (id) on delete cascade,
  max_circle smallint not null check (max_circle between 1 and 3)
);

comment on table public.post_audiences is 'Bis zu welchem Kreis ein Post sichtbar ist; nur für den Autor lesbar.';

-- 3. Fachregel 1: Sichtbarkeit für die eingeloggte Person (kein Parameter für
--    eine andere Person). Autor immer; sonst verbunden, beim Autor in einem Kreis
--    <= max_circle und noch nicht abgelaufen (p_now < expires_at). Fehlt die Zeile
--    in post_audiences, sieht niemand außer dem Autor den Post.
--    p_now gilt nur außerhalb der API (effective_now, Story 2).
create function public.can_see_post(p_post_id uuid, p_now timestamptz default now())
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.posts p
    where p.id = p_post_id
      and (
        p.author_id = auth.uid()
        or (
          public.effective_now(p_now) < p.expires_at
          and exists (
            select 1
            from public.post_audiences a
            join public.connections c
              on c.owner_id = p.author_id
             and c.friend_id = auth.uid()
            where a.post_id = p.id
              and c.circle_level <= a.max_circle
          )
        )
      )
  );
$$;

-- 4. Post anlegen: Autor, Zeitpunkt und Ablauf setzt die Datenbank.
create function public.create_post(
  p_body           text,
  p_max_circle     integer,
  p_duration_hours integer,
  p_now            timestamptz default now()
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me   uuid        := auth.uid();
  v_now  timestamptz := public.effective_now(p_now);
  v_body text        := btrim(coalesce(p_body, ''), E' \t\r\n');
  v_id   uuid;
begin
  if v_me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if char_length(v_body) not between 1 and 1000 then
    raise exception 'body_invalid';
  end if;
  if p_max_circle is null or p_max_circle not between 1 and 3 then
    raise exception 'circle_invalid';
  end if;
  if p_duration_hours is null or p_duration_hours not in (24, 72, 168) then
    raise exception 'duration_invalid';
  end if;

  insert into public.posts (author_id, type, body, duration_hours, created_at, expires_at)
  values (v_me, 'text', v_body, p_duration_hours, v_now, v_now + p_duration_hours * interval '1 hour')
  returning id into v_id;

  insert into public.post_audiences (post_id, max_circle) values (v_id, p_max_circle);

  return v_id;
end;
$$;

revoke execute on function public.can_see_post(uuid, timestamptz) from public, anon;
revoke execute on function public.create_post(text, integer, integer, timestamptz) from public, anon;
grant execute on function public.can_see_post(uuid, timestamptz) to authenticated;
grant execute on function public.create_post(text, integer, integer, timestamptz) to authenticated;

-- 5. RLS und Rechte.
alter table public.posts enable row level security;
alter table public.post_audiences enable row level security;

create policy "posts: sichtbare lesen"
  on public.posts for select
  to authenticated
  using (public.can_see_post(id));

create policy "posts: eigene löschen"
  on public.posts for delete
  to authenticated
  using (author_id = (select auth.uid()));

create policy "post_audiences: nur Autor liest"
  on public.post_audiences for select
  to authenticated
  using (
    exists (
      select 1 from public.posts p
      where p.id = post_audiences.post_id and p.author_id = (select auth.uid())
    )
  );

-- Kein INSERT/UPDATE (nur create_post), kein direktes DELETE auf post_audiences
-- (wird über den Fremdschlüssel mit dem Post gelöscht).
revoke all on public.posts from anon, authenticated;
revoke all on public.post_audiences from anon, authenticated;
grant select, delete on public.posts to authenticated;
grant select on public.post_audiences to authenticated;
