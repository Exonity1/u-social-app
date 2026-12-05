// Supabase-Zugriffe für Story 2 (QR-Code erzeugen und einlösen, Freundesliste, Freundesprofil).
// Die Regeln selbst prüft die Datenbank (connect_via_qr, RLS auf connections, profiles und Storage).

import { PROFILE_IMAGE_BUCKET, PROFILE_SIGNED_URL_TTL_SECONDS } from '@/lib/profile';
import type { Profile } from '@/lib/profile-api';
import { translateQrConnectError } from '@/lib/qr';
import { supabase } from '@/lib/supabase';

export type Friend = {
  id: string;
  displayName: string;
  avatarUrl: string | null;
  connectedAt: string;
};

export type FriendProfile = Profile & { connectedAt: string };

type FriendRow = {
  connected_at: string;
  friend: { id: string; display_name: string; avatar_path: string | null } | null;
};

// Fehler mit einem Text, den die App direkt anzeigen kann.
export class ConnectError extends Error {}

// Die Zeit setzt immer der Server; p_now ist nur für die pgTAP-Tests da.
export async function createQrToken(): Promise<string> {
  const { data, error } = await supabase.rpc('create_qr_token');
  if (error || typeof data !== 'string') throw new Error('QR-Code konnte nicht erzeugt werden.');
  return data;
}

// Liefert die ID der neu verbundenen Person.
export async function connectViaQr(token: string): Promise<string> {
  const { data, error } = await supabase.rpc('connect_via_qr', { p_token: token });
  if (error || typeof data !== 'string') throw new ConnectError(translateQrConnectError(error?.message));
  return data;
}

async function signedUrls(paths: string[]): Promise<Map<string, string>> {
  const urls = new Map<string, string>();
  if (paths.length === 0) return urls;
  const { data } = await supabase.storage
    .from(PROFILE_IMAGE_BUCKET)
    .createSignedUrls(paths, PROFILE_SIGNED_URL_TTL_SECONDS);
  for (const entry of data ?? []) {
    if (entry.path && entry.signedUrl && !entry.error) urls.set(entry.path, entry.signedUrl);
  }
  return urls;
}

// Eigene Verbindungen, die neueste zuerst. Der Kreis wird in Story 2 nicht geladen.
export async function listFriends(userId: string): Promise<Friend[]> {
  const { data, error } = await supabase
    .from('connections')
    .select('connected_at, friend:profiles!connections_friend_id_fkey(id, display_name, avatar_path)')
    .eq('owner_id', userId)
    .order('connected_at', { ascending: false })
    .returns<FriendRow[]>();
  if (error) throw error;

  const rows = data.filter((row): row is FriendRow & { friend: NonNullable<FriendRow['friend']> } => !!row.friend);
  const urls = await signedUrls(rows.flatMap((row) => (row.friend.avatar_path ? [row.friend.avatar_path] : [])));

  return rows.map((row) => ({
    id: row.friend.id,
    displayName: row.friend.display_name,
    avatarUrl: row.friend.avatar_path ? (urls.get(row.friend.avatar_path) ?? null) : null,
    connectedAt: row.connected_at,
  }));
}

// null, wenn die Person nicht (mehr) verbunden ist: RLS liefert dann keine Zeile.
export async function loadFriendProfile(userId: string, friendId: string): Promise<FriendProfile | null> {
  const [connection, profile] = await Promise.all([
    supabase
      .from('connections')
      .select('connected_at')
      .eq('owner_id', userId)
      .eq('friend_id', friendId)
      .maybeSingle(),
    supabase
      .from('profiles')
      .select('id, display_name, bio, pronouns, avatar_path, favorite_photo_path')
      .eq('id', friendId)
      .maybeSingle(),
  ]);
  if (connection.error) throw connection.error;
  if (profile.error) throw profile.error;
  if (!connection.data || !profile.data) return null;
  return { ...profile.data, connectedAt: connection.data.connected_at };
}
