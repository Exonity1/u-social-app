// Jest-Tests für Story 3: Kreise verwalten (UI-Logik).
// Quelle: docs/specs/03-kreise-verwalten.md
import { describe, expect, it } from '@jest/globals';

import {
  CIRCLE_LEVELS,
  DEFAULT_CIRCLE_NAMES,
  getCircleName,
  MAX_CIRCLE_NAME_LENGTH,
  normalizeCircleName,
  sortFriendsByContact,
  validateCircleName,
} from '@/lib/circles';

describe('Konstanten laut Spezifikation', () => {
  it('legt die drei Kreisstufen, Standardnamen und maximale Namenslänge fest', () => {
    expect(CIRCLE_LEVELS).toEqual([1, 2, 3]);
    expect(DEFAULT_CIRCLE_NAMES).toEqual({
      1: 'Close Friends',
      2: 'Friends',
      3: 'Bekannte',
    });
    expect(MAX_CIRCLE_NAME_LENGTH).toBe(30);
  });
});

describe('getCircleName', () => {
  it('verwendet den eigenen Kreisnamen, wenn einer gesetzt ist', () => {
    expect(getCircleName(1, { 1: 'Familie' })).toBe('Familie');
  });

  it('fällt auf den Standardnamen zurück, wenn kein eigener Name existiert', () => {
    expect(getCircleName(1, {})).toBe('Close Friends');
    expect(getCircleName(2, { 1: 'Familie' })).toBe('Friends');
    expect(getCircleName(3, {})).toBe('Bekannte');
  });
});

describe('validateCircleName', () => {
  it('erlaubt leere oder nur aus Leerzeichen bestehende Eingaben (Zurücksetzen auf Standard)', () => {
    expect(validateCircleName('')).toBeNull();
    expect(validateCircleName('   ')).toBeNull();
  });

  it('erlaubt genau 30 Zeichen nach dem Trimmen und lehnt 31 Zeichen ab', () => {
    const thirty = 'k'.repeat(MAX_CIRCLE_NAME_LENGTH);
    expect(validateCircleName(`  ${thirty}  `)).toBeNull();
    expect(validateCircleName('k'.repeat(MAX_CIRCLE_NAME_LENGTH + 1))).not.toBeNull();
  });
});

describe('normalizeCircleName', () => {
  it('entfernt Leerzeichen am Rand eines eigenen Namens', () => {
    expect(normalizeCircleName('  Familie  ')).toBe('Familie');
  });

  it('wandelt leere oder nur aus Leerzeichen bestehende Eingaben in null um (Standard wiederherstellen)', () => {
    expect(normalizeCircleName('')).toBeNull();
    expect(normalizeCircleName('   ')).toBeNull();
  });
});

describe('sortFriendsByContact', () => {
  it('sortiert nach last_contact_at absteigend und bei Gleichstand nach connected_at absteigend', () => {
    const input = [
      { id: 'alt', last_contact_at: '2026-12-01T10:00:00Z', connected_at: '2026-12-01T10:00:00Z' },
      { id: 'gleich-aelter', last_contact_at: '2026-12-05T12:00:00Z', connected_at: '2026-12-02T10:00:00Z' },
      { id: 'gleich-neuer', last_contact_at: '2026-12-05T12:00:00Z', connected_at: '2026-12-04T10:00:00Z' },
      { id: 'neuester', last_contact_at: '2026-12-05T15:00:00Z', connected_at: '2026-11-20T10:00:00Z' },
    ];
    const sorted = sortFriendsByContact(input);
    expect(sorted.map((f) => f.id)).toEqual(['neuester', 'gleich-neuer', 'gleich-aelter', 'alt']);
    // Eingabe bleibt unverändert
    expect(input.map((f) => f.id)).toEqual(['alt', 'gleich-aelter', 'gleich-neuer', 'neuester']);
  });
});
