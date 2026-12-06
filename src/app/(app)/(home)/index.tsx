import { router, useFocusEffect } from 'expo-router';
import { useCallback, useRef, useState } from 'react';
import { ActivityIndicator, Alert, FlatList, Platform, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { Avatar } from '@/components/avatar';
import { Button, Notice } from '@/components/ui';
import { colors } from '@/constants/colors';
import { type CircleNames } from '@/lib/circles';
import { loadCircleNames } from '@/lib/circles-api';
import {
  calculatePostOpacity,
  FEED_CAUGHT_UP_LABEL,
  FEED_DIVIDER_LABEL,
  findNewDividerAfterIndex,
} from '@/lib/feed';
import { formatAudienceLabel, formatExpiresIn, formatTimeAgo } from '@/lib/posts';
import { deletePost, listVisiblePosts, openFeed, type Post } from '@/lib/posts-api';
import { useSession } from '@/lib/session';

// Chronologischer, endlicher Feed (Story 5): neueste oben, Trennlinie
// „Neu seit deinem letzten Besuch“, Verblassen in der letzten Stunde, Endhinweis.
export default function HomeScreen() {
  const { session } = useSession();
  const [posts, setPosts] = useState<Post[] | null>(null);
  const [circleNames, setCircleNames] = useState<CircleNames>({});
  // Bezugszeit für „vor …“ und „verblasst in …“, beim Laden gesetzt.
  const [loadedAt, setLoadedAt] = useState(() => new Date());
  const [error, setError] = useState<string | null>(null);
  const [deletingId, setDeletingId] = useState<string | null>(null);
  // Zeitpunkt des vorherigen Besuchs; bleibt gleich, solange der Tab offen ist.
  const [lastSeenAt, setLastSeenAt] = useState<string | null>(null);
  const [visitFailed, setVisitFailed] = useState(false);
  // „Erneut versuchen“ läuft höchstens einmal gleichzeitig; die Ref sperrt sofort,
  // auch bei einem Doppeltipp vor dem nächsten Render.
  const [retrying, setRetrying] = useState(false);
  const retryingRef = useRef(false);

  // Lädt Feed und Kreisnamen; mit withVisit zählt der Aufruf als Besuch (open_feed).
  // Beides läuft parallel und wird in einem Rutsch übernommen, damit die
  // Trennlinie nicht kurz auf der alten Liste springt. Fehler werden getrennt
  // behandelt: Scheitert nur open_feed, kommt der Feed ohne Trennlinie.
  const refresh = useCallback((userId: string, withVisit: boolean, isActive: () => boolean = () => true) => {
    const visit = withVisit
      ? openFeed().then(
          (previous) => ({ ok: true, previous }),
          () => ({ ok: false, previous: null }),
        )
      : Promise.resolve(null);
    const feed = Promise.all([listVisiblePosts(userId), loadCircleNames(userId)]).then(
      ([loaded, names]) => ({ ok: true as const, loaded, names }),
      () => ({ ok: false as const }),
    );

    return Promise.all([visit, feed]).then(([visitResult, feedResult]) => {
      if (!isActive()) return;
      if (visitResult) {
        setVisitFailed(!visitResult.ok);
        setLastSeenAt(visitResult.previous);
      }
      if (feedResult.ok) {
        setError(null);
        setPosts(feedResult.loaded);
        setCircleNames(feedResult.names);
        setLoadedAt(new Date());
      } else {
        setError('Die Posts konnten nicht geladen werden.');
      }
    });
  }, []);

  // Jedes Öffnen des Tabs ist ein Besuch.
  useFocusEffect(
    useCallback(() => {
      if (!session) return;
      let active = true;
      refresh(session.user.id, true, () => active);
      return () => {
        active = false;
      };
    }, [session, refresh]),
  );

  // Holt den Besuch nur nach, wenn er gescheitert ist; sonst würde open_feed den
  // gemerkten Zeitpunkt überschreiben und die Trennlinie wäre falsch.
  async function retry(userId: string) {
    if (retryingRef.current) return;
    retryingRef.current = true;
    setRetrying(true);
    try {
      await refresh(userId, visitFailed);
    } finally {
      retryingRef.current = false;
      setRetrying(false);
    }
  }

  async function removePost(userId: string, post: Post) {
    setDeletingId(post.id);
    try {
      await deletePost(post.id);
      // Sofort aus der Liste nehmen: Scheitert das Nachladen, bleibt der gelöschte Post nicht stehen.
      setPosts((previous) => previous?.filter((p) => p.id !== post.id) ?? null);
      // Kein neuer Besuch: Die Trennlinie bleibt, wo sie war.
      await refresh(userId, false);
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

  const dividerIndex =
    posts && session
      ? findNewDividerAfterIndex(
          posts.map((post) => ({ authorId: post.authorId, createdAt: post.createdAt })),
          session.user.id,
          lastSeenAt,
        )
      : null;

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
            {visitFailed && !error && (
              <Notice tone="error">Neue Posts können gerade nicht markiert werden.</Notice>
            )}
            {(error || visitFailed) && session && (
              <Button title="Erneut versuchen" variant="quiet" busy={retrying} onPress={() => retry(session.user.id)} />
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
        ListFooterComponent={posts !== null ? <Text style={styles.caughtUp}>{FEED_CAUGHT_UP_LABEL}</Text> : undefined}
        renderItem={({ item, index }) => {
          const own = item.authorId === session?.user.id;
          return (
            <>
              <View style={[styles.card, { opacity: calculatePostOpacity(item.expiresAt, loadedAt) }]}>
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
              {index === dividerIndex && (
                <View style={styles.divider} accessibilityRole="text" accessibilityLabel={`${FEED_DIVIDER_LABEL}, darüber`}>
                  <View style={styles.dividerLine} />
                  {/* Pfeile nach oben: Die neuen Posts stehen ÜBER der Linie. */}
                  <Text style={styles.dividerText}>↑ {FEED_DIVIDER_LABEL} ↑</Text>
                  <View style={styles.dividerLine} />
                </View>
              )}
            </>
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
  // Oben derselbe Abstand wie die gap der Liste (12), unten sorgt die gap selbst dafür.
  divider: { flexDirection: 'row', alignItems: 'center', gap: 10, marginTop: 12 },
  dividerLine: { flex: 1, height: 1, backgroundColor: colors.accent },
  dividerText: { color: colors.accent, fontSize: 13, fontWeight: '600' },
  caughtUp: { color: colors.textMuted, fontSize: 14, textAlign: 'center', marginTop: 16, marginBottom: 8 },
});
