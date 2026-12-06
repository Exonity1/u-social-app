import { Image } from 'expo-image';
import { router, useFocusEffect, useLocalSearchParams } from 'expo-router';
import { useCallback, useRef, useState } from 'react';
import { ActivityIndicator, Alert, Platform, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';

import { Avatar } from '@/components/avatar';
import { Button, Notice } from '@/components/ui';
import { colors } from '@/constants/colors';
import { CIRCLE_LEVELS, type CircleLevel, type CircleNames, getCircleName } from '@/lib/circles';
import { loadCircleNames, setFriendCircle } from '@/lib/circles-api';
import { type FriendProfile, loadFriendProfile, removeFriend } from '@/lib/friends-api';
import { getSignedImageUrl } from '@/lib/profile-api';
import { formatConnectedSince } from '@/lib/qr';
import { useSession } from '@/lib/session';

type State =
  | { status: 'loading' }
  | { status: 'error'; message: string }
  | {
      status: 'loaded';
      profile: FriendProfile;
      avatarUrl: string | null;
      favoriteUrl: string | null;
      circleNames: CircleNames;
    };

// Profil einer verbundenen Person (nur lesen) und die eigene Einsortierung in einen Kreis.
export default function FriendProfileScreen() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const { session } = useSession();
  const [state, setState] = useState<State>({ status: 'loading' });
  // Wie in Avatar: die fehlgeschlagene URL merken, damit eine neue Signed URL wieder versucht wird.
  const [failedFavoriteUrl, setFailedFavoriteUrl] = useState<string | null>(null);
  const [circleError, setCircleError] = useState<string | null>(null);
  // Während ein Kreis gespeichert wird, sind die Knöpfe gesperrt: So können sich
  // zwei Anfragen nicht überholen und die Anzeige nicht auf einen Zwischenstand springen.
  const [savingCircle, setSavingCircle] = useState(false);
  // Freund entfernen (Story 9): Ref sperrt sofort, auch bei Doppeltipp vor dem nächsten Render.
  const [removing, setRemoving] = useState(false);
  const removingRef = useRef(false);
  // Ob der Screen gerade sichtbar ist (für die Navigation nach dem Entfernen).
  const focusedRef = useRef(false);
  // Eine Rückfrage ist gerade offen.
  const confirmingRef = useRef(false);
  const [removeError, setRemoveError] = useState<string | null>(null);

  useFocusEffect(
    useCallback(() => {
      if (!session || !id) return;
      // Verlässt man den Screen, darf eine noch laufende Anfrage den Zustand nicht mehr setzen.
      let active = true;
      focusedRef.current = true;
      loadFriendProfile(session.user.id, id)
        .then(async (profile) => {
          if (!active) return;
          if (!profile) {
            setState({ status: 'error', message: 'Dieses Profil kannst du nicht sehen.' });
            return;
          }
          const [avatarUrl, favoriteUrl, circleNames] = await Promise.all([
            getSignedImageUrl(profile.avatar_path),
            getSignedImageUrl(profile.favorite_photo_path),
            loadCircleNames(session.user.id),
          ]);
          if (!active) return;
          setCircleError(null);
          setRemoveError(null);
          setState({ status: 'loaded', profile, avatarUrl, favoriteUrl, circleNames });
        })
        .catch(() => active && setState({ status: 'error', message: 'Das Profil konnte nicht geladen werden.' }));
      return () => {
        active = false;
        focusedRef.current = false;
      };
    }, [session, id]),
  );

  if (state.status !== 'loaded') {
    return (
      <View style={styles.center}>
        {state.status === 'error' ? (
          <Notice tone="error">{state.message}</Notice>
        ) : (
          <ActivityIndicator color={colors.textMuted} />
        )}
      </View>
    );
  }

  const { profile, avatarUrl, favoriteUrl, circleNames } = state;

  const setCircleLevel = (circleLevel: CircleLevel) =>
    setState((previous) =>
      previous.status === 'loaded' ? { ...previous, profile: { ...previous.profile, circleLevel } } : previous,
    );

  // Sofort anzeigen und speichern; schlägt das Speichern fehl, springt die Auswahl zurück.
  async function chooseCircle(userId: string, level: CircleLevel) {
    const previousLevel = profile.circleLevel;
    // Während des Entfernens keinen Kreis mehr ändern.
    if (level === previousLevel || savingCircle || removingRef.current) return;
    setCircleError(null);
    setSavingCircle(true);
    setCircleLevel(level);
    try {
      await setFriendCircle(userId, profile.id, level);
    } catch {
      setCircleLevel(previousLevel);
      setCircleError('Der Kreis konnte nicht gespeichert werden. Versuch es gleich noch einmal.');
    } finally {
      setSavingCircle(false);
    }
  }

  async function remove() {
    if (removingRef.current) return;
    removingRef.current = true;
    setRemoving(true);
    setRemoveError(null);
    try {
      await removeFriend(profile.id);
      // Hat man den Screen inzwischen verlassen, nicht noch einmal zurücknavigieren.
      if (!focusedRef.current) return;
      // Zurück zur Liste; sie lädt beim Fokus neu und zeigt die Person nicht mehr.
      // Ohne Verlauf (z. B. Browser-Reload direkt auf dem Profil) zur Liste wechseln.
      if (router.canGoBack()) router.back();
      else router.replace('/friends');
    } catch {
      setRemoveError('Das hat nicht geklappt. Ihr seid weiterhin verbunden. Versuch es gleich noch einmal.');
      removingRef.current = false;
      setRemoving(false);
    }
  }

  function confirmRemove() {
    // Doppeltipp vor dem nächsten Render öffnet keine zweite Rückfrage.
    if (removingRef.current || confirmingRef.current) return;
    const name = profile.display_name;
    const title = `${name} entfernen?`;
    const message = `Ihr seht danach gegenseitig keine Posts und Profile mehr. ${name} wird nicht benachrichtigt.`;
    // Alert.alert zeigt im Browser nichts an; dort die Rückfrage des Browsers (Lehre aus Story 4).
    if (Platform.OS === 'web') {
      if (window.confirm(`${title} ${message}`)) remove();
      return;
    }
    confirmingRef.current = true;
    const closed = () => {
      confirmingRef.current = false;
    };
    Alert.alert(
      title,
      message,
      [
        { text: 'Abbrechen', style: 'cancel', onPress: closed },
        {
          text: 'Entfernen',
          style: 'destructive',
          onPress: () => {
            closed();
            remove();
          },
        },
      ],
      { cancelable: true, onDismiss: closed },
    );
  }

  return (
    <ScrollView contentContainerStyle={styles.content}>
      <View style={styles.info}>
        <Avatar uri={avatarUrl} name={profile.display_name} size={112} />
        <Text style={styles.name}>{profile.display_name}</Text>
        {profile.pronouns && <Text style={styles.muted}>{profile.pronouns}</Text>}
        {profile.bio && <Text style={styles.bio}>{profile.bio}</Text>}
        <Text style={styles.muted}>Kennt ihr euch seit {formatConnectedSince(profile.connectedAt)}</Text>
      </View>
      {favoriteUrl && favoriteUrl !== failedFavoriteUrl && (
        <Image
          source={{ uri: favoriteUrl }}
          style={styles.favorite}
          contentFit="contain"
          accessibilityLabel={`Lieblingsfoto von ${profile.display_name}`}
          onError={() => setFailedFavoriteUrl(favoriteUrl)}
        />
      )}
      {session && (
        <View style={styles.circle}>
          <Text style={styles.circleTitle}>Dein Kreis</Text>
          <View style={styles.segments} accessibilityRole="radiogroup">
            {CIRCLE_LEVELS.map((level) => {
              const selected = profile.circleLevel === level;
              return (
                <Pressable
                  key={level}
                  accessibilityRole="radio"
                  accessibilityState={{ checked: selected, disabled: savingCircle || removing }}
                  disabled={savingCircle || removing}
                  onPress={() => chooseCircle(session.user.id, level)}
                  style={({ pressed }) => [
                    styles.segment,
                    selected && styles.segmentSelected,
                    pressed && { opacity: 0.8 },
                  ]}>
                  <Text style={[styles.segmentText, selected && styles.segmentTextSelected]} numberOfLines={2}>
                    {getCircleName(level, circleNames)}
                  </Text>
                </Pressable>
              );
            })}
          </View>
          {circleError && <Notice tone="error">{circleError}</Notice>}
          <Text style={styles.muted}>Nur du siehst, in welchem Kreis jemand bei dir ist.</Text>
        </View>
      )}
      <View style={styles.remove}>
        {removeError && <Notice tone="error">{removeError}</Notice>}
        <Button title="Freund entfernen" variant="quiet" busy={removing} onPress={confirmRemove} />
      </View>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  remove: { gap: 8, marginTop: 12 },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center', padding: 24 },
  content: { padding: 24, gap: 20 },
  info: { alignItems: 'center', gap: 6 },
  name: { color: colors.text, fontSize: 26, fontWeight: '700', textAlign: 'center', marginTop: 8 },
  muted: { color: colors.textMuted, fontSize: 15 },
  bio: { color: colors.text, fontSize: 16, lineHeight: 23, textAlign: 'center', marginVertical: 6 },
  favorite: { width: '100%', aspectRatio: 4 / 3, borderRadius: 16, backgroundColor: colors.surface },
  circle: { gap: 10 },
  circleTitle: { color: colors.textMuted, fontSize: 13, fontWeight: '600', letterSpacing: 0.4 },
  segments: { flexDirection: 'row', gap: 8 },
  segment: {
    flex: 1,
    minHeight: 48,
    paddingHorizontal: 8,
    paddingVertical: 10,
    borderRadius: 12,
    borderWidth: 1,
    borderColor: colors.border,
    backgroundColor: colors.surface,
    alignItems: 'center',
    justifyContent: 'center',
  },
  segmentSelected: { backgroundColor: colors.accent, borderColor: colors.accent },
  segmentText: { color: colors.text, fontSize: 14, fontWeight: '600', textAlign: 'center' },
  segmentTextSelected: { color: colors.accentText },
});
