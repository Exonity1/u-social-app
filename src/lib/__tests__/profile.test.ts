// Jest-Tests für Story 1: Profil bearbeiten (UI-Logik).
// Quelle: docs/specs/01-profil-bearbeiten.md
import { describe, expect, it } from '@jest/globals';

import {
  applyPronounPreset,
  base64ToBytes,
  buildProfileImagePath,
  calculateResizeDimensions,
  getAvatarInitial,
  MAX_BIO_LENGTH,
  MAX_PRONOUNS_LENGTH,
  normalizeProfileInput,
  PROFILE_IMAGE_BUCKET,
  PROFILE_IMAGE_MAX_EDGE,
  PROFILE_SIGNED_URL_TTL_SECONDS,
  PRONOUN_PRESETS,
  validateProfileForm,
} from '@/lib/profile';
import { MAX_DISPLAY_NAME_LENGTH } from '@/lib/validation';

const validForm = {
  displayName: 'Björn',
  bio: 'Mag 3D-Druck',
  pronouns: 'er/ihm',
};

describe('Konstanten laut Spezifikation', () => {
  it('legt Bucket, Signed-URL-Gültigkeit, Kantenlänge und Pronomen-Vorschläge fest', () => {
    expect(PROFILE_IMAGE_BUCKET).toBe('profile-images');
    expect(PROFILE_SIGNED_URL_TTL_SECONDS).toBe(3600);
    expect(PROFILE_IMAGE_MAX_EDGE).toBe(1600);
    expect(PRONOUN_PRESETS).toEqual(['er/ihm', 'sie/ihr', 'they/them']);
  });
});

describe('validateProfileForm', () => {
  it('akzeptiert gültige Eingaben inkl. leerer Bio und Pronomen', () => {
    expect(validateProfileForm(validForm)).toBeNull();
    expect(validateProfileForm({ displayName: 'Björn', bio: '', pronouns: '' })).toBeNull();
  });

  it('lehnt leeren oder nur aus Leerzeichen bestehenden Anzeigenamen ab', () => {
    expect(validateProfileForm({ ...validForm, displayName: '' })).not.toBeNull();
    expect(validateProfileForm({ ...validForm, displayName: '   ' })).not.toBeNull();
  });

  it('erlaubt genau 50 Zeichen Anzeigename nach dem Trimmen, lehnt 51 ab', () => {
    const fifty = 'x'.repeat(MAX_DISPLAY_NAME_LENGTH);
    expect(validateProfileForm({ ...validForm, displayName: `  ${fifty}  ` })).toBeNull();
    expect(validateProfileForm({ ...validForm, displayName: 'x'.repeat(MAX_DISPLAY_NAME_LENGTH + 1) })).not.toBeNull();
  });

  it('erlaubt genau 300 Zeichen Bio nach dem Trimmen, lehnt 301 ab', () => {
    const threeHundred = 'b'.repeat(MAX_BIO_LENGTH);
    expect(validateProfileForm({ ...validForm, bio: `   ${threeHundred}   ` })).toBeNull();
    expect(validateProfileForm({ ...validForm, bio: 'b'.repeat(MAX_BIO_LENGTH + 1) })).not.toBeNull();
  });

  it('erlaubt genau 30 Zeichen Pronomen nach dem Trimmen, lehnt 31 ab', () => {
    const thirty = 'p'.repeat(MAX_PRONOUNS_LENGTH);
    expect(validateProfileForm({ ...validForm, pronouns: `  ${thirty}  ` })).toBeNull();
    expect(validateProfileForm({ ...validForm, pronouns: 'p'.repeat(MAX_PRONOUNS_LENGTH + 1) })).not.toBeNull();
  });
});

describe('normalizeProfileInput', () => {
  it('entfernt Leerzeichen am Rand bei Anzeigename, Bio und Pronomen', () => {
    expect(
      normalizeProfileInput({
        displayName: '  Björn  ',
        bio: '  Hallo Welt  ',
        pronouns: '  er/ihm  ',
      }),
    ).toEqual({
      display_name: 'Björn',
      bio: 'Hallo Welt',
      pronouns: 'er/ihm',
    });
  });

  it('wandelt leere oder nur aus Leerzeichen bestehende Bio und Pronomen in null um', () => {
    expect(
      normalizeProfileInput({
        displayName: 'Björn',
        bio: '   ',
        pronouns: '',
      }),
    ).toEqual({
      display_name: 'Björn',
      bio: null,
      pronouns: null,
    });
  });
});

describe('applyPronounPreset', () => {
  it('ersetzt den bisherigen Wert durch den gewählten Vorschlag statt zu ergänzen', () => {
    expect(applyPronounPreset('he/him', 'sie/ihr')).toBe('sie/ihr');
    expect(applyPronounPreset('', 'they/them')).toBe('they/them');
  });
});

describe('getAvatarInitial', () => {
  it('liefert den ersten Buchstaben des getrimmten Anzeigenamens in Großbuchstaben', () => {
    expect(getAvatarInitial('Björn')).toBe('B');
    expect(getAvatarInitial('  saskia  ')).toBe('S');
  });

  it('liefert bei leerem Namen einen sicheren Platzhalter', () => {
    expect(getAvatarInitial('')).toBe('?');
    expect(getAvatarInitial('   ')).toBe('?');
  });
});

describe('buildProfileImagePath', () => {
  it('erzeugt die Storage-Pfade <user_id>/avatar.jpg und <user_id>/favorite.jpg', () => {
    const userId = '11111111-1111-1111-1111-111111111111';
    expect(buildProfileImagePath(userId, 'avatar')).toBe(`${userId}/avatar.jpg`);
    expect(buildProfileImagePath(userId, 'favorite')).toBe(`${userId}/favorite.jpg`);
  });
});

describe('calculateResizeDimensions', () => {
  it('verkleinert Quer- und Hochformat proportional auf höchstens 1600 px an der längsten Kante', () => {
    expect(calculateResizeDimensions(3200, 1600)).toEqual({ width: 1600, height: 800 });
    expect(calculateResizeDimensions(1000, 2000)).toEqual({ width: 800, height: 1600 });
    expect(calculateResizeDimensions(2000, 2000)).toEqual({ width: 1600, height: 1600 });
  });

  it('skaliert Bilder bis einschließlich 1600 px nicht neu', () => {
    expect(calculateResizeDimensions(1600, 1200)).toBeNull();
    expect(calculateResizeDimensions(800, 600)).toBeNull();
  });
});

describe('base64ToBytes', () => {
  it('dekodiert ASCII-Base64 in die erwarteten Bytes', () => {
    expect(base64ToBytes('SGVsbG8=')).toEqual(new Uint8Array([72, 101, 108, 108, 111]));
  });

  it('liefert für einen leeren String ein leeres Uint8Array', () => {
    expect(base64ToBytes('')).toEqual(new Uint8Array([]));
  });

  it('dekodiert Bytes über 127 korrekt (z. B. JPEG-Header)', () => {
    expect(base64ToBytes('/9j/')).toEqual(new Uint8Array([255, 216, 255]));
  });
});
