// Supabase-Zugriffe für Story 3 (Kreisnamen laden und speichern, Kreis einer Person ändern).
// Die Regeln selbst prüft die Datenbank (RLS, spaltenweise Rechte, Trim-Trigger, Check-Constraints).

import { CIRCLE_LEVELS, type CircleLevel, type CircleNames, isCircleLevel, normalizeCircleName } from '@/lib/circles';
import { supabase } from '@/lib/supabase';

export async function loadCircleNames(userId: string): Promise<CircleNames> {
  const { data, error } = await supabase
    .from('circle_names')
    .select('circle_level, name')
    .eq('owner_id', userId);
  if (error) throw error;

  const names: CircleNames = {};
  for (const row of data) {
    if (isCircleLevel(row.circle_level)) names[row.circle_level] = row.name;
  }
  return names;
}

// Je Kreis: leer -> eigene Zeile löschen, sonst anlegen oder nur den Namen ändern.
// Kein Upsert: Das bräuchte Update-Rechte auf owner_id und circle_level,
// die bewusst niemand hat. Der Vergleich läuft gegen den aktuellen Stand in der
// Datenbank: Scheitert ein Speichern nach der Hälfte, klappt der nächste Versuch.
export async function saveCircleNames(userId: string, input: Record<CircleLevel, string>): Promise<void> {
  const current = await loadCircleNames(userId);
  for (const level of CIRCLE_LEVELS) {
    const next = normalizeCircleName(input[level]);
    const previous = current[level] ?? null;
    if (next === previous) continue;

    const table = supabase.from('circle_names');
    const { error } =
      next === null
        ? await table.delete().eq('owner_id', userId).eq('circle_level', level)
        : previous === null
          ? await table.insert({ owner_id: userId, circle_level: level, name: next })
          : await table.update({ name: next }).eq('owner_id', userId).eq('circle_level', level);
    if (error) throw error;
  }
}

export async function setFriendCircle(userId: string, friendId: string, level: CircleLevel): Promise<void> {
  const { data, error } = await supabase
    .from('connections')
    .update({ circle_level: level })
    .eq('owner_id', userId)
    .eq('friend_id', friendId)
    .select('friend_id');
  if (error) throw error;
  // Keine Zeile getroffen: Die Verbindung gibt es nicht (mehr).
  if (data.length === 0) throw new Error('Verbindung nicht gefunden.');
}
