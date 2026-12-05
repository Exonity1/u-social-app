import { router, useFocusEffect } from 'expo-router';
import { useCallback, useState } from 'react';
import { ActivityIndicator, Alert, FlatList, Platform, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { Avatar } from '@/components/avatar';
import { Button, Notice } from '@/components/ui';
import { colors } from '@/constants/colors';
import { type CircleNames } from '@/lib/circles';
import { loadCircleNames } from '@/lib/circles-api';
import { formatAudienceLabel, formatExpiresIn, formatTimeAgo } from '@/lib/posts';
import { deletePost, listVisiblePosts, type Post } from '@/lib/posts-api';
import { useSession } from '@/lib/session';

// Vorläufige Liste der sichtbaren Posts; den richtigen Feed (Trennlinie,
// Endhinweis, Verblassen) baut Story 5 darauf auf.
export default function HomeScreen() {
  const { session } = useSession();
  const [posts, setPosts] = useState<Post[] | null>(null);
  const [circleNames, setCircleNames] = useState<CircleNames>({});
  // Bezugszeit für „vor …“ und „verblasst in …“, beim Laden gesetzt.
  const [loadedAt, setLoadedAt] = useState(() => new Date());
  const [error, setError] = useState<string | null>(null);
  const [deletingId, setDeletingId] = useState<string | null>(null);

  const load = useCallback(
    (userId: string, isActive: () => boolean = () => true) =>
      Promise.all([listVisiblePosts(userId), loadCircleNames(userId)])
        .then(([loaded, names]) => {
          if (!isActive()) return;
          setError(null);
          setPosts(loaded);
          setCircleNames(names);
          setLoadedAt(new Date());
        })
        .catch(() => isActive() && setError('Die Posts konnten nicht geladen werden.')),
    [],
  );

  // Bei jedem Fokus neu laden, z. B. nach „Posten“ oder wenn Verbundene gepostet haben.
  useFocusEffect(
    useCallback(() => {
      if (!session) return;
      let active = true;
      load(session.user.id, () => active);
      return () => {
        active = false;
      };
    }, [session, load]),
  );

  async function removePost(userId: string, post: Post) {
    setDeletingId(post.id);
    try {
      await deletePost(post.id);
      // Sofort aus der Liste nehmen: Scheitert das Nachladen, bleibt der gelöschte Post nicht stehen.
      setPosts((previous) => previous?.filter((p) => p.id !== post.id) ?? null);
      await load(userId);
    } catch {
      setError('Der Post konnte nicht gelöscht werden. Versuch es gleich noch einmal.');
    } finally {
      setDeletingId(null);
    }
  }

  function confirmDelete(userId: string, post: Post) {
    const title = 'Bist du dir sicher?';
    const message = 'Der Post wird für alle entfernt.';
    // Alert.alert zeigt im Browser nichts an; dort die Rückfrage des Browsers.
    if (Platform.OS === 'web') {
      if (window.confirm(`${title} ${message}`)) removePost(userId, post);
      return;
    }
    Alert.alert(title, message, [
      { text: 'Abbrechen', style: 'cancel' },
      { text: 'Löschen', style: 'destructive', onPress: () => removePost(userId, post) },
    ]);
  }

  return (
    <SafeAreaView style={styles.safeArea} edges={['top']}>
      <FlatList
        data={posts ?? []}
        keyExtractor={(post) => post.id}
        contentContainerStyle={styles.content}
        ListHeaderComponent={
          <View style={styles.header}>
            <Text style={styles.title}>Start</Text>
            <Button title="Neuer Post" onPress={() => router.push('/new-post')} />
            {error && <Notice tone="error">{error}</Notice>}
            {error && posts === null && session && (
              <Button title="Erneut versuchen" variant="quiet" onPress={() => load(session.user.id)} />
            )}
          </View>
        }
        ListEmptyComponent={
          posts === null ? (
            <ActivityIndicator color={colors.textMuted} animating={!error} />
          ) : (
            <Text style={styles.empty}>
              Noch keine Posts. Teile etwas mit deinen Kreisen – oder verbinde dich im Tab „Freunde“ mit Menschen, die
              du triffst.
            </Text>
          )
        }
        renderItem={({ item }) => {
          const own = item.authorId === session?.user.id;
          return (
            <View style={styles.card}>
              <View style={styles.cardHeader}>
                <Avatar uri={item.authorAvatarUrl} name={item.authorName} size={40} />
                <View style={styles.cardMeta}>
                  <Text style={styles.name} numberOfLines={1}>
                    {item.authorName}
                  </Text>
                  <Text style={styles.muted}>{formatTimeAgo(item.createdAt, loadedAt)}</Text>
                </View>
              </View>
              <Text style={styles.body}>{item.body}</Text>
              {own && session && (
                <View style={styles.ownRow}>
                  <Text style={[styles.muted, styles.ownInfo]}>
                    {item.maxCircle ? `Sichtbar für: ${formatAudienceLabel(item.maxCircle, circleNames)} · ` : ''}
                    {formatExpiresIn(item.expiresAt, loadedAt)}
                  </Text>
                  <Button
                    title="Löschen"
                    variant="quiet"
                    busy={deletingId === item.id}
                    // Immer nur ein Löschvorgang gleichzeitig.
                    disabled={deletingId !== null}
                    onPress={() => confirmDelete(session.user.id, item)}
                  />
                </View>
              )}
            </View>
          );
        }}
      />
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safeArea: { flex: 1, backgroundColor: colors.background },
  content: { padding: 24, gap: 12 },
  header: { gap: 16, marginBottom: 8 },
  title: { color: colors.text, fontSize: 32, fontWeight: '700', letterSpacing: -0.5 },
  empty: { color: colors.textMuted, fontSize: 15, lineHeight: 22 },
  card: { backgroundColor: colors.surface, borderRadius: 16, padding: 16, gap: 12 },
  cardHeader: { flexDirection: 'row', alignItems: 'center', gap: 12 },
  cardMeta: { flex: 1, gap: 2 },
  name: { color: colors.text, fontSize: 16, fontWeight: '600' },
  muted: { color: colors.textMuted, fontSize: 13 },
  body: { color: colors.text, fontSize: 16, lineHeight: 23 },
  ownRow: { flexDirection: 'row', alignItems: 'center', gap: 8 },
  ownInfo: { flex: 1 },
});
