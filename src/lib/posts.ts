// Reine UI-Logik für Story 4 (Text-Post mit Sichtbarkeit und Ablauf), ohne Supabase-Zugriff.
// Die Regeln selbst prüft die Datenbank (create_post, can_see_post); die App nutzt
// dieselben Grenzen nur, damit man nicht erst beim Absenden scheitert.
// Spezifikation: docs/specs/04-text-post.md

import { type CircleLevel, type CircleNames, getCircleName } from '@/lib/circles';

export const MAX_POST_BODY_LENGTH = 1000;
export const POST_DURATIONS = [24, 72, 168] as const;
export type PostDuration = (typeof POST_DURATIONS)[number];

export const DEFAULT_POST_CIRCLE: CircleLevel = 3;
export const DEFAULT_POST_DURATION: PostDuration = 24;

const MINUTE_MS = 60_000;
const HOUR_MS = 60 * MINUTE_MS;
const DAY_MS = 24 * HOUR_MS;

// Wie btrim(..., E' \t\r\n') in create_post.
export function trimPostBody(raw: string): string {
  return raw.replace(/^[ \t\r\n]+|[ \t\r\n]+$/g, '');
}

// Zählt Unicode-Zeichen wie char_length in Postgres; .length würde ein Emoji
// oft doppelt zählen und früher blockieren als die Datenbank.
export function countPostChars(raw: string): number {
  return [...trimPostBody(raw)].length;
}

// null = gültig.
export function validatePostBody(raw: string): string | null {
  const length = countPostChars(raw);
  if (length === 0) return 'Schreib zuerst etwas.';
  if (length > MAX_POST_BODY_LENGTH) return `Ein Post darf höchstens ${MAX_POST_BODY_LENGTH} Zeichen lang sein.`;
  return null;
}

// „Sichtbar für …“ in den eigenen Kreisnamen; max_circle schließt alle inneren Kreise ein.
export function formatAudienceLabel(maxCircle: CircleLevel, customNames: CircleNames): string {
  if (maxCircle === 1) return `Nur ${getCircleName(1, customNames)}`;
  if (maxCircle === 2) return `${getCircleName(1, customNames)} und ${getCircleName(2, customNames)}`;
  return 'Alle Kreise';
}

// Ergänzt „Verblasst nach …“.
export function formatDurationLabel(hours: PostDuration): string {
  if (hours === 24) return '24 Stunden';
  return `${hours / 24} Tagen`;
}

// Abgerundete Zeitspanne als „X Min.“, „X Std.“, „1 Tag“ oder „X Tagen“; null unter einer Minute.
function formatSpan(ms: number): string | null {
  if (ms < MINUTE_MS) return null;
  if (ms < HOUR_MS) return `${Math.floor(ms / MINUTE_MS)} Min.`;
  if (ms < DAY_MS) return `${Math.floor(ms / HOUR_MS)} Std.`;
  const days = Math.floor(ms / DAY_MS);
  return days === 1 ? '1 Tag' : `${days} Tagen`;
}

export function formatTimeAgo(createdAt: string, now: Date): string {
  const span = formatSpan(now.getTime() - new Date(createdAt).getTime());
  return span ? `vor ${span}` : 'gerade eben';
}

export function formatExpiresIn(expiresAt: string, now: Date): string {
  const span = formatSpan(new Date(expiresAt).getTime() - now.getTime());
  return `verblasst in ${span ?? 'weniger als 1 Min.'}`;
}

const POST_ERROR_TEXTS = {
  body_invalid: `Der Text muss 1 bis ${MAX_POST_BODY_LENGTH} Zeichen lang sein.`,
  circle_invalid: 'Bitte wähle, für wen der Post sichtbar ist.',
  duration_invalid: 'Bitte wähle, wann der Post verblasst.',
} as const;

const POST_ERROR_FALLBACK = 'Das hat nicht geklappt. Prüf deine Internetverbindung und versuch es noch einmal.';

export function translatePostError(errorMessage: string | null | undefined): string {
  if (errorMessage) {
    for (const [key, text] of Object.entries(POST_ERROR_TEXTS)) {
      if (errorMessage.includes(key)) return text;
    }
  }
  return POST_ERROR_FALLBACK;
}
