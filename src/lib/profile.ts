// Reine UI-Logik für Story 1 (Profil bearbeiten), ohne Supabase-Zugriff.
// Spezifikation: docs/specs/01-profil-bearbeiten.md

import { MAX_DISPLAY_NAME_LENGTH } from '@/lib/validation';

export const MAX_BIO_LENGTH = 300;
export const MAX_PRONOUNS_LENGTH = 30;
export const PROFILE_IMAGE_MAX_EDGE = 1600;
export const PROFILE_IMAGE_BUCKET = 'profile-images';
export const PROFILE_SIGNED_URL_TTL_SECONDS = 3600;

export const PRONOUN_PRESETS = ['er/ihm', 'sie/ihr', 'they/them'] as const;

export type ProfileImageKind = 'avatar' | 'favorite';

export type ProfileFormInput = {
  displayName: string;
  bio: string;
  pronouns: string;
};

export type NormalizedProfileInput = {
  display_name: string;
  bio: string | null;
  pronouns: string | null;
};

// Zählt Zeichen wie Postgres (char_length): Emojis zählen als ein Zeichen.
function characterCount(value: string): number {
  return Array.from(value).length;
}

export function normalizeProfileInput(input: ProfileFormInput): NormalizedProfileInput {
  const bio = input.bio.trim();
  const pronouns = input.pronouns.trim();
  return {
    display_name: input.displayName.trim(),
    bio: bio === '' ? null : bio,
    pronouns: pronouns === '' ? null : pronouns,
  };
}

// Grenzen gelten nach dem Trimmen – wie in der Datenbank.
export function validateProfileForm(input: ProfileFormInput): string | null {
  const { display_name, bio, pronouns } = normalizeProfileInput(input);
  if (display_name === '') return 'Wie sollen deine Freunde dich sehen? Gib einen Anzeigenamen ein.';
  if (characterCount(display_name) > MAX_DISPLAY_NAME_LENGTH) {
    return `Der Anzeigename darf höchstens ${MAX_DISPLAY_NAME_LENGTH} Zeichen lang sein.`;
  }
  if (bio !== null && characterCount(bio) > MAX_BIO_LENGTH) {
    return `Die Bio darf höchstens ${MAX_BIO_LENGTH} Zeichen lang sein.`;
  }
  if (pronouns !== null && characterCount(pronouns) > MAX_PRONOUNS_LENGTH) {
    return `Die Pronomen dürfen höchstens ${MAX_PRONOUNS_LENGTH} Zeichen lang sein.`;
  }
  return null;
}

// Die Schnellauswahl ersetzt den Feldinhalt, statt etwas anzuhängen.
export function applyPronounPreset(_current: string, preset: string): string {
  return preset;
}

export function getAvatarInitial(displayName: string): string {
  const [first] = Array.from(displayName.trim());
  return first === undefined ? '?' : first.toLocaleUpperCase('de-DE');
}

// Wandelt Base64 in Bytes um. Der Upload nutzt das statt fetch() auf die lokale
// Datei, weil fetch() unter Android dafür keinen brauchbaren Inhalt liefert
// (hochgeladen wurden nur 14 Byte).
export function base64ToBytes(base64: string): Uint8Array {
  const binary = atob(base64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

export function buildProfileImagePath(userId: string, kind: ProfileImageKind): string {
  return `${userId}/${kind}.jpg`;
}

// Neue Maße, wenn die längste Kante größer als maxEdge ist; sonst null (nicht skalieren).
export function calculateResizeDimensions(
  width: number,
  height: number,
  maxEdge = PROFILE_IMAGE_MAX_EDGE,
): { width: number; height: number } | null {
  const longestEdge = Math.max(width, height);
  if (longestEdge <= maxEdge) return null;
  const scale = maxEdge / longestEdge;
  return { width: Math.round(width * scale), height: Math.round(height * scale) };
}
