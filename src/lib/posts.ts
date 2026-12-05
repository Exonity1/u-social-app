// Reine UI-Logik für Story 4 (Text-Post mit Sichtbarkeit und Ablauf), ohne Supabase-Zugriff.
// Gerüst für Test-first: Implementierung folgt nach dem roten Test-Commit.
// Spezifikation: docs/specs/04-text-post.md

import type { CircleLevel, CircleNames } from '@/lib/circles';

export const MAX_POST_BODY_LENGTH = 1000;
export const POST_DURATIONS = [24, 72, 168] as const;
export type PostDuration = (typeof POST_DURATIONS)[number];

export const DEFAULT_POST_CIRCLE: CircleLevel = 3;
export const DEFAULT_POST_DURATION: PostDuration = 24;

export function validatePostBody(_raw: string): string | null {
  throw new Error('Not implemented');
}

export function formatAudienceLabel(_maxCircle: CircleLevel, _customNames: CircleNames): string {
  throw new Error('Not implemented');
}

export function formatDurationLabel(_hours: PostDuration): string {
  throw new Error('Not implemented');
}

export function formatTimeAgo(_createdAt: string, _now: Date): string {
  throw new Error('Not implemented');
}

export function formatExpiresIn(_expiresAt: string, _now: Date): string {
  throw new Error('Not implemented');
}

export function translatePostError(_errorMessage: string | null | undefined): string {
  throw new Error('Not implemented');
}
