-- Story 9: Freund entfernen (docs/specs/09-freund-entfernen.md)

-- Löscht die Verbindung in beiden Richtungen, nur für die eingeloggte Person.
-- Leise: Es wird nur gelöscht, nirgends etwas geschrieben, das die andere Person
-- lesen könnte. Nicht verbunden -> nichts passiert, kein Fehler.
-- Dieselbe Paar-Sperre wie connect_via_qr (Story 2): kein Deadlock, wenn beide
-- gleichzeitig entfernen, und Entfernen und QR-Scan desselben Paars laufen
-- nacheinander. Direktes DELETE auf connections bleibt verboten.
create function public.remove_connection(p_friend_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if p_friend_id is null or p_friend_id = v_me then
    return;
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended(least(v_me, p_friend_id)::text || greatest(v_me, p_friend_id)::text, 0)
  );

  delete from public.connections
  where (owner_id = v_me and friend_id = p_friend_id)
     or (owner_id = p_friend_id and friend_id = v_me);
end;
$$;

revoke execute on function public.remove_connection(uuid) from public, anon;
grant execute on function public.remove_connection(uuid) to authenticated;
