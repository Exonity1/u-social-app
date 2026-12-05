// Reine UI-Logik für Story 3 (Kreise verwalten), ohne Supabase-Zugriff.
// Gerüst für Test-first: Implementierung folgt nach dem roten Test-Commit.
// Spezifikation: docs/specs/03-kreise-verwalten.md

export const CIRCLE_LEVELS = [1, 2, 3] as const;
export type CircleLevel = (typeof CIRCLE_LEVELS)[number];

export const MAX_CIRCLE_NAME_LENGTH = 30;

export const DEFAULT_CIRCLE_NAMES: Record<CircleLevel, string> = {
  1: 'Close Friends',
  2: 'Friends',
  3: 'Bekannte',
};

export function getCircleName(_level: CircleLevel, _customNames: Partial<Record<CircleLevel, string>>): string {
  throw new Error('Not implemented');
}

export function validateCircleName(_raw: string): string | null {
  throw new Error('Not implemented');
}

export function normalizeCircleName(_raw: string): string | null {
  throw new Error('Not implemented');
}

export function sortFriendsByContact<T extends { last_contact_at: string; connected_at: string }>(
  _friends: readonly T[],
): T[] {
  throw new Error('Not implemented');
}
