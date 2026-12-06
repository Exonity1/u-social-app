-- Sicherheitsanalyse (chore/sicherheit): Fund aus dem Supabase Security Advisor.
--
-- Im Cloud-Projekt existiert eine Funktion public.rls_auto_enable() (security
-- definer), die nicht aus unseren Migrationen stammt, sondern von Supabase für
-- das automatische Aktivieren von RLS auf neuen Tabellen angelegt wurde. Sie war
-- per API (/rest/v1/rpc/rls_auto_enable) auch ohne Login aufrufbar.
-- Prinzip der minimalen Rechte: Niemand außer dem Eigentümer soll sie direkt
-- aufrufen. Event-Trigger prüfen beim Auslösen kein EXECUTE-Recht, die
-- Automatik selbst funktioniert also weiter.
-- Lokal und in der CI gibt es die Funktion nicht, deshalb nur bedingt.
-- Gehört die Funktion in der Cloud nicht der Migrationsrolle, darf der
-- Entzug den Deploy nicht abbrechen: dann nur ein Hinweis, und der Fund bleibt
-- im Security Advisor sichtbar (siehe Sicherheitsanalyse).
do $$
begin
  if to_regprocedure('public.rls_auto_enable()') is not null then
    begin
      revoke execute on function public.rls_auto_enable() from public, anon, authenticated;
    exception
      when insufficient_privilege then
        raise notice 'rls_auto_enable: keine Rechte zum Entziehen (Eigentümer ist nicht die Migrationsrolle)';
    end;
  end if;
end;
$$;
