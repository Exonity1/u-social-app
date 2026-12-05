// Jest-Tests für Story 2: Verbinden per QR-Code (UI-Logik).
// Quelle: docs/specs/02-qr-verbindung.md
import { describe, expect, it } from '@jest/globals';

import {
  buildQrPayload,
  formatConnectedSince,
  parseQrPayload,
  QR_PREFIX,
  QR_ROTATION_INTERVAL_MS,
  translateQrConnectError,
} from '@/lib/qr';

const VALID_TOKEN = '0123456789abcdef'.repeat(4);

describe('Konstanten laut Spezifikation', () => {
  it('legt QR-Präfix und Erneuerungsintervall von 25 Sekunden fest', () => {
    expect(QR_PREFIX).toBe('usocial:connect:');
    expect(QR_ROTATION_INTERVAL_MS).toBe(25_000);
  });
});

describe('buildQrPayload', () => {
  it('setzt das Präfix usocial:connect: vor das Token', () => {
    expect(buildQrPayload(VALID_TOKEN)).toBe(`usocial:connect:${VALID_TOKEN}`);
  });
});

describe('parseQrPayload', () => {
  it('extrahiert ein gültiges 64-Hex-Token in Kleinbuchstaben', () => {
    expect(parseQrPayload(`usocial:connect:${VALID_TOKEN}`)).toBe(VALID_TOKEN);
  });

  it.each([
    ['leerer String', ''],
    ['fremde URL', 'https://example.com/connect'],
    ['Token ohne Präfix', VALID_TOKEN],
    ['falsches Präfix', `other:connect:${VALID_TOKEN}`],
    ['leeres Token hinter Präfix', 'usocial:connect:'],
    ['Großbuchstaben im Token', `usocial:connect:${VALID_TOKEN.toUpperCase()}`],
    ['zu kurzes Token (63 Zeichen)', `usocial:connect:${'a'.repeat(63)}`],
    ['zu langes Token (65 Zeichen)', `usocial:connect:${'a'.repeat(65)}`],
    ['ungültiges Zeichen (g)', `usocial:connect:${'g'.repeat(64)}`],
    ['Leerzeichen am Rand', ` usocial:connect:${VALID_TOKEN} `],
  ])('lehnt ungültigen QR-Inhalt ab (%s)', (_label, raw) => {
    expect(parseQrPayload(raw)).toBeNull();
  });
});

describe('formatConnectedSince', () => {
  it('formatiert ein ISO-Datum als TT.MM.JJJJ mit führenden Nullen', () => {
    expect(formatConnectedSince('2026-12-05T12:00:10Z')).toBe('05.12.2026');
    expect(formatConnectedSince('2026-01-09T08:30:00+00:00')).toBe('09.01.2026');
  });
});

describe('translateQrConnectError', () => {
  it.each([
    ['token_invalid', 'Ungültiger Code'],
    ['token_expired', 'Code abgelaufen'],
    ['token_used', 'Code wurde schon verwendet'],
    ['token_own', 'Das ist dein eigener Code'],
    ['already_connected', 'Ihr seid schon verbunden'],
  ])('übersetzt Schlüssel %s in den Text aus der Spec', (key, expected) => {
    expect(translateQrConnectError(key)).toBe(expected);
    expect(translateQrConnectError(`ERROR: ${key}`)).toBe(expected);
  });

  it('liefert für unbekannte oder leere Fehler eine allgemeine Fehlermeldung', () => {
    const fallback = translateQrConnectError('Failed to fetch');
    expect(fallback.length).toBeGreaterThan(0);
    expect(fallback).not.toBe('Ungültiger Code');
    expect(translateQrConnectError(null)).toBe(fallback);
  });
});
