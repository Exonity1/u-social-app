import { Image } from 'expo-image';
import { useFocusEffect } from 'expo-router';
import { useCallback, useState } from 'react';
import { ActivityIndicator, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { Button, Field, Notice } from '@/components/ui';
import { colors } from '@/constants/colors';
import {
  applyPronounPreset,
  getAvatarInitial,
  MAX_BIO_LENGTH,
  MAX_PRONOUNS_LENGTH,
  PRONOUN_PRESETS,
  type ProfileFormInput,
  type ProfileImageKind,
  validateProfileForm,
} from '@/lib/profile';
import {
  getSignedImageUrl,
  type ImageChange,
  loadOwnProfile,
  pickProfileImage,
  type Profile,
  ProfileSaveError,
  saveOwnProfile,
} from '@/lib/profile-api';
import { useSession } from '@/lib/session';
import { supabase } from '@/lib/supabase';
import { MAX_DISPLAY_NAME_LENGTH } from '@/lib/validation';

type ImageUrls = Record<ProfileImageKind, string | null>;
const NO_CHANGES: Record<ProfileImageKind, ImageChange> = { avatar: { action: 'keep' }, favorite: { action: 'keep' } };

function toForm(profile: Profile): ProfileFormInput {
  return { displayName: profile.display_name, bio: profile.bio ?? '', pronouns: profile.pronouns ?? '' };
}

function saveErrorMessage(error: unknown): string {
  if (error instanceof ProfileSaveError) {
    const what = error.kind === 'avatar' ? 'Profilbild' : 'Lieblingsfoto';
    if (error.step === 'upload') return `Das ${what} konnte nicht hochgeladen werden. Dein Profil ist unverändert.`;
    if (error.step === 'remove') return `Das ${what} konnte nicht entfernt werden. Dein Profil ist unverändert.`;
  }
  return 'Dein Profil konnte nicht gespeichert werden. Versuch es gleich noch einmal.';
}

export default function ProfileScreen() {
  const { session } = useSession();
  const [profile, setProfile] = useState<Profile | null>(null);
  const [urls, setUrls] = useState<ImageUrls>({ avatar: null, favorite: null });
  const [editing, setEditing] = useState(false);
  const [form, setForm] = useState<ProfileFormInput>({ displayName: '', bio: '', pronouns: '' });
  const [changes, setChanges] = useState(NO_CHANGES);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  // URLs, deren Bild nicht geladen werden konnte: dann Platzhalter statt leerer Fläche.
  const [failedUris, setFailedUris] = useState<string[]>([]);
  const markFailed = (uri: string) => setFailedUris((previous) => [...previous, uri]);

  const showProfile = useCallback(async (loaded: Profile) => {
    setProfile(loaded);
    const [avatar, favorite] = await Promise.all([
      getSignedImageUrl(loaded.avatar_path),
      getSignedImageUrl(loaded.favorite_photo_path),
    ]);
    setUrls({ avatar, favorite });
  }, []);

  useFocusEffect(
    useCallback(() => {
      if (!session || editing) return;
      loadOwnProfile(session.user.id)
        .then((loaded) => {
          setError(null);
          return showProfile(loaded);
        })
        .catch(() => setError('Dein Profil konnte nicht geladen werden.'));
    }, [session, editing, showProfile]),
  );

  if (!profile) {
    return (
      <SafeAreaView style={styles.safeArea}>
        <View style={styles.center}>
          {error ? (
            <>
              <Notice tone="error">{error}</Notice>
              {/* Ausloggen muss auch gehen, wenn das Profil nicht lädt. */}
              <Button title="Ausloggen" variant="quiet" onPress={() => supabase.auth.signOut()} />
            </>
          ) : (
            <ActivityIndicator color={colors.textMuted} />
          )}
        </View>
      </SafeAreaView>
    );
  }

  function startEditing(current: Profile) {
    setForm(toForm(current));
    setChanges(NO_CHANGES);
    setError(null);
    setEditing(true);
  }

  async function chooseImage(kind: ProfileImageKind) {
    setError(null);
    const result = await pickProfileImage(kind);
    if (result.status === 'denied') {
      setError('Ohne Zugriff auf deine Fotos kannst du keine Bilder wählen. Du kannst ihn in den Einstellungen erlauben.');
    } else if (result.status === 'picked') {
      setChanges((previous) => ({ ...previous, [kind]: { action: 'replace', image: result.image } }));
    }
  }

  function cancelEditing() {
    setError(null);
    setEditing(false);
  }

  // Ein Bild ist vorhanden, wenn es neu gewählt wurde oder ein Pfad gespeichert ist –
  // auch wenn es sich nicht laden lässt. So bleibt ein defektes Bild entfernbar.
  function hasImage(kind: ProfileImageKind, current: Profile): boolean {
    const change = changes[kind];
    if (change.action === 'replace') return true;
    if (change.action === 'remove') return false;
    return (kind === 'avatar' ? current.avatar_path : current.favorite_photo_path) !== null;
  }

  function removeImage(kind: ProfileImageKind) {
    setChanges((previous) => ({ ...previous, [kind]: { action: 'remove' } }));
  }

  async function save(current: Profile) {
    const validationError = validateProfileForm(form);
    setError(validationError);
    if (validationError) return;

    setBusy(true);
    try {
      await showProfile(await saveOwnProfile(current, form, changes));
      setEditing(false);
    } catch (saveError) {
      setError(saveErrorMessage(saveError));
    } finally {
      setBusy(false);
    }
  }

  // Bildquelle im Bearbeiten-Modus: neu gewähltes Bild, entfernt oder bisheriges.
  function previewUri(kind: ProfileImageKind): string | null {
    const change = changes[kind];
    if (change.action === 'replace') return change.image.uri;
    if (change.action === 'remove') return null;
    return urls[kind];
  }

  const usable = (uri: string | null) => (uri && !failedUris.includes(uri) ? uri : null);
  const avatarUri = usable(editing ? previewUri('avatar') : urls.avatar);
  const favoriteUri = usable(editing ? previewUri('favorite') : urls.favorite);
  const name = editing ? form.displayName : profile.display_name;

  return (
    <SafeAreaView style={styles.safeArea}>
      <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
        <View style={styles.header}>
          {avatarUri ? (
            <Image
              source={{ uri: avatarUri }}
              style={styles.avatar}
              contentFit="cover"
              accessibilityLabel="Profilbild"
              onError={() => markFailed(avatarUri)}
            />
          ) : (
            <View style={[styles.avatar, styles.avatarPlaceholder]} accessibilityLabel="Kein Profilbild">
              <Text style={styles.avatarInitial}>{getAvatarInitial(name)}</Text>
            </View>
          )}
          {editing && (
            <View style={styles.row}>
              <Button title="Profilbild wählen" variant="quiet" onPress={() => chooseImage('avatar')} />
              {hasImage('avatar', profile) && (
                <Button title="Entfernen" variant="quiet" onPress={() => removeImage('avatar')} />
              )}
            </View>
          )}
        </View>

        {editing ? (
          <View style={styles.form}>
            <Field
              label={`Anzeigename (max. ${MAX_DISPLAY_NAME_LENGTH})`}
              value={form.displayName}
              onChangeText={(displayName) => setForm((f) => ({ ...f, displayName }))}
            />
            <Field
              label={`Pronomen (max. ${MAX_PRONOUNS_LENGTH})`}
              value={form.pronouns}
              onChangeText={(pronouns) => setForm((f) => ({ ...f, pronouns }))}
              autoCapitalize="none"
            />
            <View style={styles.row}>
              {PRONOUN_PRESETS.map((preset) => (
                <Pressable
                  key={preset}
                  accessibilityRole="button"
                  onPress={() => setForm((f) => ({ ...f, pronouns: applyPronounPreset(f.pronouns, preset) }))}
                  style={({ pressed }) => [styles.chip, pressed && { opacity: 0.7 }]}>
                  <Text style={styles.chipText}>{preset}</Text>
                </Pressable>
              ))}
            </View>
            <Field
              label={`Bio (max. ${MAX_BIO_LENGTH})`}
              value={form.bio}
              onChangeText={(bio) => setForm((f) => ({ ...f, bio }))}
              multiline
              style={styles.bioInput}
            />
          </View>
        ) : (
          <View style={styles.info}>
            <Text style={styles.name}>{profile.display_name}</Text>
            {profile.pronouns && <Text style={styles.pronouns}>{profile.pronouns}</Text>}
            {profile.bio && <Text style={styles.bio}>{profile.bio}</Text>}
          </View>
        )}

        {(favoriteUri || editing) && (
          <View style={styles.favorite}>
            {favoriteUri && (
              <Image
                source={{ uri: favoriteUri }}
                style={styles.favoriteImage}
                // Laut Spec wird das Lieblingsfoto nicht zugeschnitten: ganz einpassen statt füllen.
                contentFit="contain"
                accessibilityLabel="Lieblingsfoto"
                onError={() => markFailed(favoriteUri)}
              />
            )}
            {editing && (
              <View style={styles.row}>
                <Button title="Lieblingsfoto wählen" variant="quiet" onPress={() => chooseImage('favorite')} />
                {hasImage('favorite', profile) && (
                  <Button title="Entfernen" variant="quiet" onPress={() => removeImage('favorite')} />
                )}
              </View>
            )}
          </View>
        )}

        {error && <Notice tone="error">{error}</Notice>}

        {editing ? (
          <View style={styles.actions}>
            <Button title="Speichern" onPress={() => save(profile)} busy={busy} />
            <Button title="Abbrechen" variant="quiet" onPress={cancelEditing} disabled={busy} />
          </View>
        ) : (
          <>
            <Button title="Profil bearbeiten" variant="quiet" onPress={() => startEditing(profile)} />
            {/* Seit Story 4 hier statt im Tab „Start“. */}
            <Button title="Ausloggen" variant="quiet" onPress={() => supabase.auth.signOut()} />
          </>
        )}
      </ScrollView>
    </SafeAreaView>
  );
}

const AVATAR_SIZE = 112;

const styles = StyleSheet.create({
  safeArea: { flex: 1, backgroundColor: colors.background },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center', padding: 24 },
  content: { padding: 24, gap: 20 },
  header: { alignItems: 'center', gap: 8 },
  avatar: { width: AVATAR_SIZE, height: AVATAR_SIZE, borderRadius: AVATAR_SIZE / 2 },
  avatarPlaceholder: {
    backgroundColor: colors.surfaceRaised,
    borderColor: colors.border,
    borderWidth: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  avatarInitial: { color: colors.accent, fontSize: 44, fontWeight: '700' },
  row: { flexDirection: 'row', flexWrap: 'wrap', gap: 8, justifyContent: 'center' },
  info: { alignItems: 'center', gap: 6 },
  name: { color: colors.text, fontSize: 26, fontWeight: '700', textAlign: 'center' },
  pronouns: { color: colors.textMuted, fontSize: 15 },
  bio: { color: colors.text, fontSize: 16, lineHeight: 23, textAlign: 'center', marginTop: 6 },
  form: { gap: 14 },
  chip: {
    borderColor: colors.border,
    borderWidth: 1,
    borderRadius: 999,
    paddingHorizontal: 14,
    paddingVertical: 8,
    backgroundColor: colors.surface,
  },
  chipText: { color: colors.text, fontSize: 14, fontWeight: '600' },
  bioInput: { minHeight: 96, textAlignVertical: 'top' },
  favorite: { gap: 8 },
  favoriteImage: { width: '100%', aspectRatio: 4 / 3, borderRadius: 16, backgroundColor: colors.surface },
  actions: { gap: 4 },
});
