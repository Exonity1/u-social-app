// Reine UI-Logik für Story 2 (Verbinden per QR-Code), ohne Supabase-Zugriff.
// Gerüst für Test-first: Implementierung folgt nach dem roten Test-Commit.
// Spezifikation: docs/specs/02-qr-verbindung.md

export const QR_PREFIX = 'usocial:connect:';
export const QR_ROTATION_INTERVAL_MS = 25_000;

export function buildQrPayload(_token: string): string {
  throw new Error('Not implemented');
}

export function parseQrPayload(_raw: string): string | null {
  throw new Error('Not implemented');
}

export function formatConnectedSince(_isoDate: string): string {
  throw new Error('Not implemented');
}

export function translateQrConnectError(_errorMessage: string | null | undefined): string {
  throw new Error('Not implemented');
}
