-- Story 5: Chronologischer Feed (docs/specs/05-feed.md)

-- 1. Letzter Besuch. Eigene Tabelle statt Spalte in profiles, weil Verbundene
--    profiles lesen dürfen. Nur für die Person selbst lesbar, gesetzt nur über
--    open_feed. Es gibt bewusst keine Lesespuren je Post.
create table public.user_state (
  user_id      uuid        primary key references public.profiles (id) on delete cascade,
  feed_seen_at timestamptz
);

comment on table public.user_state is 'Persönlicher Zustand (letzter Feed-Besuch); nur für die Person selbst lesbar.';

alter table public.user_state enable row level security;

create policy "user_state: eigene Zeile lesen"
  on public.user_state for select
  to authenticated
  using (user_id = (select auth.uid()));

revoke all on public.user_state from anon, authenticated;
grant select on public.user_state to authenticated;

-- 2. Feed: sichtbare, nicht abgelaufene Posts (eigene eingeschlossen), neueste zuerst.
--    security definer, weil die RLS-Policy auf posts can_see_post(id) immer mit der
--    echten Zeit aufruft; so gilt p_now auch für die Sichtbarkeit. Die Prüfung
--    läuft trotzdem für die eingeloggte Person (can_see_post nutzt auth.uid()).
--    Der Ablauf wird mit der Serverzeit gefiltert; p_now nur außerhalb der API.
create function public.get_feed(p_now timestamptz default now())
returns setof public.posts
language sql
stable
security definer
set search_path = ''
as $$
  select p.*
  from public.posts p
  where public.can_see_post(p.id, p_now)
    and p.expires_at > public.effective_now(p_now)
  order by p.created_at desc, p.id;
$$;

-- 3. Besuch: liefert den bisherigen Zeitpunkt (null beim ersten Besuch) und
--    setzt in einem Schritt den neuen. p_now nur außerhalb der API.
create function public.open_feed(p_now timestamptz default now())
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me       uuid        := auth.uid();
  v_now      timestamptz := public.effective_now(p_now);
  v_previous timestamptz;
begin
  if v_me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  select feed_seen_at into v_previous
  from public.user_state
  where user_id = v_me
  for update;

  insert into public.user_state (user_id, feed_seen_at)
  values (v_me, v_now)
  on conflict (user_id) do update set feed_seen_at = excluded.feed_seen_at;

  return v_previous;
end;
$$;

revoke execute on function public.get_feed(timestamptz) from public, anon;
revoke execute on function public.open_feed(timestamptz) from public, anon;
grant execute on function public.get_feed(timestamptz) to authenticated;
grant execute on function public.open_feed(timestamptz) to authenticated;
