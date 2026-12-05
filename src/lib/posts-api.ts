// Supabase-Zugriffe für Story 4 (Post anlegen, sichtbare Posts laden, eigenen Post löschen).
// Wer was sieht, entscheidet die Datenbank (RLS über can_see_post, post_audiences nur für den Autor).

import { type CircleLevel, isCircleLevel } from '@/lib/circles';
import { signedImageUrls } from '@/lib/friends-api';
import { type PostDuration, translatePostError } from '@/lib/posts';
import { supabase } from '@/lib/supabase';

export type Post = {
  id: string;
  authorId: string;
  authorName: string;
  authorAvatarUrl: string | null;
  body: string;
  createdAt: string;
  expiresAt: string;
  // Nur bei eigenen Posts gesetzt: Die Datenbank gibt den Kreis nur dem Autor heraus.
  maxCircle: CircleLevel | null;
};

type PostRow = {
  id: string;
  author_id: string;
  body: string;
  created_at: string;
  expires_at: string;
  author: { display_name: string; avatar_path: string | null } | null;
};

// Fehler mit einem Text, den die App direkt anzeigen kann.
export class PostError extends Error {}

// Zeitpunkt und Ablauf setzt der Server; p_now ist nur für die pgTAP-Tests da.
export async function createPost(body: string, maxCircle: CircleLevel, duration: PostDuration): Promise<string> {
  const { data, error } = await supabase.rpc('create_post', {
    p_body: body,
    p_max_circle: maxCircle,
    p_duration_hours: duration,
  });
  if (error || typeof data !== 'string') throw new PostError(translatePostError(error?.message));
  return data;
}

// Nicht abgelaufene Posts, die ich sehen darf (eigene eingeschlossen), neueste oben.
// Abgelaufene eigene Posts liefert die Datenbank zwar, angezeigt werden sie erst im Archiv (Story 15).
// Bekannte Grenze: Der Ablauf-Filter hier nutzt die Geräteuhr (für fremde Posts
// entscheidet ohnehin die Serverzeit per RLS). Geht die Uhr stark vor, fehlen kurz
// vor Ablauf stehende Posts; Neubewertung in Story 5/15.
export async function listVisiblePosts(userId: string): Promise<Post[]> {
  const { data, error } = await supabase
    .from('posts')
    .select('id, author_id, body, created_at, expires_at, author:profiles!posts_author_id_fkey(display_name, avatar_path)')
    .gt('expires_at', new Date().toISOString())
    .order('created_at', { ascending: false })
    .returns<PostRow[]>();
  if (error) throw error;

  const ownIds = data.filter((row) => row.author_id === userId).map((row) => row.id);
  const [audiences, avatarUrls] = await Promise.all([
    loadOwnAudiences(ownIds),
    signedImageUrls([...new Set(data.flatMap((row) => (row.author?.avatar_path ? [row.author.avatar_path] : [])))]),
  ]);

  return data.map((row) => ({
    id: row.id,
    authorId: row.author_id,
    authorName: row.author?.display_name ?? 'Unbekannt',
    authorAvatarUrl: row.author?.avatar_path ? (avatarUrls.get(row.author.avatar_path) ?? null) : null,
    body: row.body,
    createdAt: row.created_at,
    expiresAt: row.expires_at,
    maxCircle: audiences.get(row.id) ?? null,
  }));
}

async function loadOwnAudiences(postIds: string[]): Promise<Map<string, CircleLevel>> {
  const audiences = new Map<string, CircleLevel>();
  if (postIds.length === 0) return audiences;
  const { data, error } = await supabase.from('post_audiences').select('post_id, max_circle').in('post_id', postIds);
  if (error) throw error;
  for (const row of data) {
    if (isCircleLevel(row.max_circle)) audiences.set(row.post_id, row.max_circle);
  }
  return audiences;
}

// Ist der Post schon weg (0 Zeilen), gilt das nicht als Fehler.
export async function deletePost(postId: string): Promise<void> {
  const { error } = await supabase.from('posts').delete().eq('id', postId);
  if (error) throw error;
}
