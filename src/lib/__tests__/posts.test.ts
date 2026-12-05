// Jest-Tests für Story 4: Text-Post mit Sichtbarkeit und Ablauf (UI-Logik).
// Quelle: docs/specs/04-text-post.md
import { describe, expect, it } from '@jest/globals';

import {
  DEFAULT_POST_CIRCLE,
  DEFAULT_POST_DURATION,
  formatAudienceLabel,
  formatDurationLabel,
  formatExpiresIn,
  formatTimeAgo,
  MAX_POST_BODY_LENGTH,
  POST_DURATIONS,
  translatePostError,
  validatePostBody,
} from '@/lib/posts';

describe('Konstanten laut Spezifikation', () => {
  it('legt Textgrenze, erlaubte Dauern und Standardwerte fest', () => {
    expect(MAX_POST_BODY_LENGTH).toBe(1000);
    expect(POST_DURATIONS).toEqual([24, 72, 168]);
    expect(DEFAULT_POST_CIRCLE).toBe(3);
    expect(DEFAULT_POST_DURATION).toBe(24);
  });
});

describe('validatePostBody', () => {
  it('akzeptiert gültigen Text inkl. genau 1000 Zeichen nach dem Trimmen', () => {
    expect(validatePostBody('Hallo Freunde')).toBeNull();
    expect(validatePostBody(`  ${'x'.repeat(MAX_POST_BODY_LENGTH)}  `)).toBeNull();
  });

  it('lehnt leeren Text, nur Leerzeichen und 1001 Zeichen ab', () => {
    expect(validatePostBody('')).not.toBeNull();
    expect(validatePostBody('   ')).not.toBeNull();
    expect(validatePostBody('x'.repeat(MAX_POST_BODY_LENGTH + 1))).not.toBeNull();
  });
});

describe('formatAudienceLabel', () => {
  it('formatiert die drei Kreis-Optionen mit Standardnamen', () => {
    expect(formatAudienceLabel(1, {})).toBe('Nur Close Friends');
    expect(formatAudienceLabel(2, {})).toBe('Close Friends und Friends');
    expect(formatAudienceLabel(3, {})).toBe('Alle Kreise');
  });

  it('verwendet eigene Kreisnamen für die Optionen', () => {
    const custom = { 1: 'Familie', 2: 'WG' };
    expect(formatAudienceLabel(1, custom)).toBe('Nur Familie');
    expect(formatAudienceLabel(2, custom)).toBe('Familie und WG');
    expect(formatAudienceLabel(3, custom)).toBe('Alle Kreise');
  });
});

describe('formatDurationLabel', () => {
  it('formatiert die drei erlaubten Dauern laut Spezifikation', () => {
    expect(formatDurationLabel(24)).toBe('24 Stunden');
    expect(formatDurationLabel(72)).toBe('3 Tagen');
    expect(formatDurationLabel(168)).toBe('7 Tagen');
  });
});

describe('formatTimeAgo', () => {
  const base = new Date('2026-12-05T12:00:00Z');
  const ago = (ms: number) => new Date(base.getTime() - ms).toISOString();

  it.each([
    [0, 'gerade eben'],
    [59_000, 'gerade eben'],
    [60_000, 'vor 1 Min.'],
    [59 * 60_000 + 59_000, 'vor 59 Min.'],
    [60 * 60_000, 'vor 1 Std.'],
    [23 * 3_600_000 + 59 * 60_000, 'vor 23 Std.'],
    [24 * 3_600_000, 'vor 1 Tag'],
    [47 * 3_600_000 + 59 * 60_000, 'vor 1 Tag'],
    [48 * 3_600_000, 'vor 2 Tagen'],
    [7 * 24 * 3_600_000, 'vor 7 Tagen'],
  ])('formatiert Differenz %i ms als "%s"', (diffMs, expected) => {
    expect(formatTimeAgo(ago(diffMs), base)).toBe(expected);
  });
});

describe('formatExpiresIn', () => {
  const base = new Date('2026-12-05T12:00:00Z');
  const inFuture = (ms: number) => new Date(base.getTime() + ms).toISOString();

  it.each([
    [-10_000, 'verblasst in weniger als 1 Min.'],
    [0, 'verblasst in weniger als 1 Min.'],
    [59_000, 'verblasst in weniger als 1 Min.'],
    [60_000, 'verblasst in 1 Min.'],
    [59 * 60_000 + 59_000, 'verblasst in 59 Min.'],
    [60 * 60_000, 'verblasst in 1 Std.'],
    [23 * 3_600_000 + 59 * 60_000, 'verblasst in 23 Std.'],
    [24 * 3_600_000, 'verblasst in 1 Tag'],
    [47 * 3_600_000 + 59 * 60_000, 'verblasst in 1 Tag'],
    [48 * 3_600_000, 'verblasst in 2 Tagen'],
    [7 * 24 * 3_600_000, 'verblasst in 7 Tagen'],
  ])('formatiert Restzeit %i ms als "%s"', (diffMs, expected) => {
    expect(formatExpiresIn(inFuture(diffMs), base)).toBe(expected);
  });
});

describe('translatePostError', () => {
  it('übersetzt die drei Fehlerschlüssel in unterschiedliche deutsche Meldungen', () => {
    const bodyMsg = translatePostError('body_invalid');
    const circleMsg = translatePostError('ERROR: circle_invalid');
    const durationMsg = translatePostError('duration_invalid');

    expect(bodyMsg.length).toBeGreaterThan(0);
    expect(circleMsg.length).toBeGreaterThan(0);
    expect(durationMsg.length).toBeGreaterThan(0);
    expect(new Set([bodyMsg, circleMsg, durationMsg]).size).toBe(3);
  });

  it('liefert für unbekannte oder leere Fehler eine allgemeine Fehlermeldung', () => {
    const fallback = translatePostError('Failed to fetch');
    expect(fallback.length).toBeGreaterThan(0);
    expect(translatePostError(null)).toBe(fallback);
  });
});
