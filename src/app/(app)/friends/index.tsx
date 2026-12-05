import { router, useFocusEffect, useLocalSearchParams, useNavigation } from 'expo-router';
import { useCallback, useState } from 'react';
import { ActivityIndicator, FlatList, Pressable, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { Avatar } from '@/components/avatar';
import { Button, Notice } from '@/components/ui';
import { colors } from '@/constants/colors';
import { type CircleNames, getCircleName } from '@/lib/circles';
import { loadCircleNames } from '@/lib/circles-api';
import { type Friend, listFriends } from '@/lib/friends-api';
import { CONNECTED_MESSAGE, formatConnectedSince } from '@/lib/qr';
import { useSession } from '@/lib/session';

export default function FriendsScreen() {
  const { session } = useSession();
  // Der Scanner kehrt nach einer neuen Verbindung mit ?connected=1 hierher zurück.
  const { connected } = useLocalSearchParams<{ connected?: string }>();
  const navigation = useNavigation();
  const [friends, setFriends] = useState<Friend[] | null>(null);
  const [circleNames, setCircleNames] = useState<CircleNames>({});
  const [error, setError] = useState<string | null>(null);

  // Bei jedem Fokus neu laden: So erscheint eine neue Verbindung auch bei der
  // Person, die ihren Code gezeigt hat, sobald sie den Code schließt.
  useFocusEffect(
    useCallback(() => {
      if (!session) return;
      let active = true;
      Promise.all([listFriends(session.user.id), loadCircleNames(session.user.id)])
        .then(([loaded, names]) => {
          if (!active) return;
          setError(null);
          setFriends(loaded);
          setCircleNames(names);
        })
        .catch(() => active && setError('Deine Freunde konnten nicht geladen werden.'));
      // Die Erfolgsmeldung nur direkt nach dem Scannen zeigen. navigation.setParams
      // trifft genau diesen Screen (router.setParams träfe den neu fokussierten).
      return () => {
        active = false;
        navigation.setParams({ connected: undefined } as never);
      };
    }, [session, navigation]),
  );

  return (
    <SafeAreaView style={styles.safeArea} edges={['top']}>
      <FlatList
        data={friends ?? []}
        keyExtractor={(friend) => friend.id}
        contentContainerStyle={styles.content}
        ListHeaderComponent={
          <View style={styles.header}>
            <Text style={styles.title}>Freunde</Text>
            <View style={styles.actions}>
              <View style={styles.action}>
                <Button title="Mein Code" onPress={() => router.push('/friends/code')} />
              </View>
              <View style={styles.action}>
                <Button title="Code scannen" onPress={() => router.push('/friends/scan')} />
              </View>
            </View>
            <Button title="Kreise umbenennen" variant="quiet" onPress={() => router.push('/friends/circles')} />
            {connected === '1' && <Notice tone="info">{CONNECTED_MESSAGE}</Notice>}
            {error && <Notice tone="error">{error}</Notice>}
          </View>
        }
        ListEmptyComponent={
          friends === null ? (
            <ActivityIndicator color={colors.textMuted} animating={!error} />
          ) : (
            <Text style={styles.empty}>
              Noch niemand hier. Wenn ihr euch trefft: Eine Person öffnet „Mein Code“, die andere scannt ihn mit
              „Code scannen“.
            </Text>
          )
        }
        renderItem={({ item }) => (
          <Pressable
            accessibilityRole="button"
            onPress={() => router.push({ pathname: '/friends/[id]', params: { id: item.id } })}
            style={({ pressed }) => [styles.row, pressed && { opacity: 0.7 }]}>
            <Avatar uri={item.avatarUrl} name={item.displayName} size={48} />
            <View style={styles.rowText}>
              <Text style={styles.name} numberOfLines={1}>
                {item.displayName}
              </Text>
              <Text style={styles.since}>
                Kennt ihr euch seit {formatConnectedSince(item.connectedAt)} ·{' '}
                {getCircleName(item.circleLevel, circleNames)}
              </Text>
            </View>
          </Pressable>
        )}
      />
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safeArea: { flex: 1, backgroundColor: colors.background },
  content: { padding: 24, gap: 12 },
  header: { gap: 16, marginBottom: 8 },
  title: { color: colors.text, fontSize: 32, fontWeight: '700', letterSpacing: -0.5 },
  actions: { flexDirection: 'row', gap: 12 },
  action: { flex: 1 },
  empty: { color: colors.textMuted, fontSize: 15, lineHeight: 22 },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 14,
    padding: 12,
    borderRadius: 14,
    backgroundColor: colors.surface,
  },
  rowText: { flex: 1, gap: 2 },
  name: { color: colors.text, fontSize: 17, fontWeight: '600' },
  since: { color: colors.textMuted, fontSize: 14 },
});
