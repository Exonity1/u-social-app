// Reine UI-Logik für Story 2 (Verbinden per QR-Code), ohne Supabase-Zugriff.
// Spezifikation: docs/specs/02-qr-verbindung.md

export const QR_PREFIX = 'usocial:connect:';
export const QR_ROTATION_INTERVAL_MS = 25_000;

// Genau 64 Hex-Zeichen in Kleinbuchstaben, ohne Leerzeichen am Rand.
const QR_PAYLOAD_PATTERN = /^usocial:connect:([0-9a-f]{64})$/;

export const NOT_A_USOCIAL_CODE = 'Das ist kein U-social-Code';
export const CONNECTED_MESSAGE = 'Ihr seid jetzt verbunden';

const CONNECT_ERROR_TEXTS = {
  token_invalid: 'Ungültiger Code',
  token_expired: 'Code abgelaufen',
  token_used: 'Code wurde schon verwendet',
  token_own: 'Das ist dein eigener Code',
  already_connected: 'Ihr seid schon verbunden',
} as const;

const CONNECT_ERROR_FALLBACK = 'Verbinden hat nicht geklappt. Prüf deine Internetverbindung und versuch es noch einmal.';

export function buildQrPayload(token: string): string {
  return `${QR_PREFIX}${token}`;
}

// Liefert das Token oder null, wenn der Inhalt kein U-social-Code ist.
// Dann wird nichts an die Datenbank geschickt.
export function parseQrPayload(raw: string): string | null {
  const match = QR_PAYLOAD_PATTERN.exec(raw);
  return match ? match[1] : null;
}

// TT.MM.JJJJ in der Zeitzone des Geräts, so wie die Person den Tag erlebt hat.
export function formatConnectedSince(isoDate: string): string {
  const date = new Date(isoDate);
  const day = String(date.getDate()).padStart(2, '0');
  const month = String(date.getMonth() + 1).padStart(2, '0');
  return `${day}.${month}.${date.getFullYear()}`;
}

// Die Datenbank meldet Ablehnungen mit festen Schlüsseln, z. B. "token_used".
export function translateQrConnectError(errorMessage: string | null | undefined): string {
  if (errorMessage) {
    for (const [key, text] of Object.entries(CONNECT_ERROR_TEXTS)) {
      if (errorMessage.includes(key)) return text;
    }
  }
  return CONNECT_ERROR_FALLBACK;
}
