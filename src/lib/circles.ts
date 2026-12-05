// Reine UI-Logik für Story 3 (Kreise verwalten), ohne Supabase-Zugriff.
// Spezifikation: docs/specs/03-kreise-verwalten.md

export const CIRCLE_LEVELS = [1, 2, 3] as const;
export type CircleLevel = (typeof CIRCLE_LEVELS)[number];

export const MAX_CIRCLE_NAME_LENGTH = 30;

export const DEFAULT_CIRCLE_NAMES: Record<CircleLevel, string> = {
  1: 'Close Friends',
  2: 'Friends',
  3: 'Bekannte',
};

export type CircleNames = Partial<Record<CircleLevel, string>>;

// Wie in der Datenbank: nur Leerzeichen, Tabs und Zeilenumbrüche am Rand.
function trimCircleName(raw: string): string {
  return raw.replace(/^[ \t\r\n]+|[ \t\r\n]+$/g, '');
}

export function isCircleLevel(value: number): value is CircleLevel {
  return (CIRCLE_LEVELS as readonly number[]).includes(value);
}

export function getCircleName(level: CircleLevel, customNames: CircleNames): string {
  return customNames[level] ?? DEFAULT_CIRCLE_NAMES[level];
}

// null = gültig. Leer ist gültig und bedeutet „zurück zum Standardnamen“.
export function validateCircleName(raw: string): string | null {
  if (trimCircleName(raw).length > MAX_CIRCLE_NAME_LENGTH) {
    return `Ein Kreisname darf höchstens ${MAX_CIRCLE_NAME_LENGTH} Zeichen lang sein.`;
  }
  return null;
}

// Getrimmter Name oder null für „eigenen Namen löschen, Standard verwenden“.
export function normalizeCircleName(raw: string): string | null {
  const trimmed = trimCircleName(raw);
  return trimmed === '' ? null : trimmed;
}

// Neuester Kontakt oben, bei Gleichstand die neuere Verbindung. Gibt eine Kopie zurück.
export function sortFriendsByContact<T extends { last_contact_at: string; connected_at: string }>(
  friends: readonly T[],
): T[] {
  const time = (iso: string) => new Date(iso).getTime();
  return [...friends].sort(
    (a, b) =>
      time(b.last_contact_at) - time(a.last_contact_at) || time(b.connected_at) - time(a.connected_at),
  );
}
