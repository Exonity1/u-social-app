// Reine UI-Logik für Story 1 (Profil bearbeiten).
// Gerüst für Test-first: Implementierung folgt nach dem roten Test-Commit.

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

export function validateProfileForm(_input: ProfileFormInput): string | null {
  throw new Error('Not implemented');
}

export function normalizeProfileInput(_input: ProfileFormInput): NormalizedProfileInput {
  throw new Error('Not implemented');
}

export function applyPronounPreset(_current: string, _preset: string): string {
  throw new Error('Not implemented');
}

export function getAvatarInitial(_displayName: string): string {
  throw new Error('Not implemented');
}

export function buildProfileImagePath(_userId: string, _kind: ProfileImageKind): string {
  throw new Error('Not implemented');
}

export function calculateResizeDimensions(
  _width: number,
  _height: number,
  _maxEdge = PROFILE_IMAGE_MAX_EDGE,
): { width: number; height: number } | null {
  throw new Error('Not implemented');
}
