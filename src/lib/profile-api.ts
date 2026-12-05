// Supabase-Zugriffe für Story 1 (Profil laden, Bilder wählen, speichern).
// Die Regeln selbst prüft die Datenbank (Trigger, Check-Constraints, Storage-Policies).

import { ImageManipulator, SaveFormat } from 'expo-image-manipulator';
import * as ImagePicker from 'expo-image-picker';

import {
  base64ToBytes,
  buildProfileImagePath,
  calculateResizeDimensions,
  normalizeProfileInput,
  PROFILE_IMAGE_BUCKET,
  PROFILE_SIGNED_URL_TTL_SECONDS,
  type ProfileFormInput,
  type ProfileImageKind,
} from '@/lib/profile';
import { supabase } from '@/lib/supabase';

export type Profile = {
  id: string;
  display_name: string;
  bio: string | null;
  pronouns: string | null;
  avatar_path: string | null;
  favorite_photo_path: string | null;
};

const PROFILE_COLUMNS = 'id, display_name, bio, pronouns, avatar_path, favorite_photo_path';

export type PickedImage = { uri: string; width: number; height: number };
export type PickResult =
  | { status: 'picked'; image: PickedImage }
  | { status: 'cancelled' }
  | { status: 'denied' };

export type ImageChange =
  | { action: 'keep' }
  | { action: 'replace'; image: PickedImage }
  | { action: 'remove' };

export class ProfileSaveError extends Error {
  constructor(
    readonly step: 'upload' | 'remove' | 'save',
    readonly kind?: ProfileImageKind,
  ) {
    super(`Profil speichern fehlgeschlagen (${step}${kind ? `, ${kind}` : ''})`);
  }
}

export async function loadOwnProfile(userId: string): Promise<Profile> {
  const { data, error } = await supabase.from('profiles').select(PROFILE_COLUMNS).eq('id', userId).single();
  if (error) throw error;
  return data;
}

export async function getSignedImageUrl(path: string | null): Promise<string | null> {
  if (!path) return null;
  const { data, error } = await supabase.storage
    .from(PROFILE_IMAGE_BUCKET)
    .createSignedUrl(path, PROFILE_SIGNED_URL_TTL_SECONDS);
  return error ? null : data.signedUrl;
}

export async function pickProfileImage(kind: ProfileImageKind): Promise<PickResult> {
  const permission = await ImagePicker.requestMediaLibraryPermissionsAsync();
  if (!permission.granted) return { status: 'denied' };

  const result = await ImagePicker.launchImageLibraryAsync({
    mediaTypes: ['images'],
    // Profilbild quadratisch zuschneiden, Lieblingsfoto nicht.
    allowsEditing: kind === 'avatar',
    aspect: kind === 'avatar' ? [1, 1] : undefined,
    quality: 1,
  });
  if (result.canceled) return { status: 'cancelled' };

  const [asset] = result.assets;
  return { status: 'picked', image: { uri: asset.uri, width: asset.width, height: asset.height } };
}

// Verkleinert auf höchstens 1600 px an der längsten Kante und liefert das JPEG als Bytes.
async function toCompressedJpeg(image: PickedImage): Promise<Uint8Array> {
  const context = ImageManipulator.manipulate(image.uri);
  const size = calculateResizeDimensions(image.width, image.height);
  if (size) context.resize(size);
  const rendered = await context.renderAsync();
  const saved = await rendered.saveAsync({ compress: 0.8, format: SaveFormat.JPEG, base64: true });
  if (!saved.base64) throw new Error('Bild konnte nicht umgewandelt werden.');
  return base64ToBytes(saved.base64);
}

async function uploadImage(userId: string, kind: ProfileImageKind, image: PickedImage): Promise<string> {
  let body: Uint8Array;
  try {
    body = await toCompressedJpeg(image);
  } catch {
    throw new ProfileSaveError('upload', kind);
  }
  const path = buildProfileImagePath(userId, kind);
  const { error } = await supabase.storage
    .from(PROFILE_IMAGE_BUCKET)
    .upload(path, body, { contentType: 'image/jpeg', upsert: true });
  if (error) throw new ProfileSaveError('upload', kind);
  return path;
}

// Reihenfolge: erst alle Uploads, dann Löschungen, zuletzt die Profilzeile.
// Scheitert ein Schritt, bricht das Speichern ab und die Profilzeile bleibt
// unverändert. Uploads zuerst, damit kein Bild schon gelöscht ist, wenn ein
// Upload danach scheitert. Ganz atomar geht es nicht: Storage und Datenbank
// lassen sich nicht in einer Transaktion ändern (bewusst akzeptiertes Restrisiko).
export async function saveOwnProfile(
  current: Profile,
  form: ProfileFormInput,
  changes: Record<ProfileImageKind, ImageChange>,
): Promise<Profile> {
  const paths: Record<ProfileImageKind, string | null> = {
    avatar: current.avatar_path,
    favorite: current.favorite_photo_path,
  };

  const kinds = ['avatar', 'favorite'] as const;
  for (const kind of kinds) {
    const change = changes[kind];
    if (change.action === 'replace') paths[kind] = await uploadImage(current.id, kind, change.image);
  }
  for (const kind of kinds) {
    const path = paths[kind];
    if (changes[kind].action === 'remove' && path) {
      const { error } = await supabase.storage.from(PROFILE_IMAGE_BUCKET).remove([path]);
      if (error) throw new ProfileSaveError('remove', kind);
      paths[kind] = null;
    }
  }

  const { data, error } = await supabase
    .from('profiles')
    .update({ ...normalizeProfileInput(form), avatar_path: paths.avatar, favorite_photo_path: paths.favorite })
    .eq('id', current.id)
    .select(PROFILE_COLUMNS)
    .single();
  if (error) throw new ProfileSaveError('save');
  return data;
}
