import { router, useFocusEffect } from 'expo-router';
import { useCallback, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';

import { Button, Field, Notice } from '@/components/ui';
import { colors } from '@/constants/colors';
import {
  CIRCLE_LEVELS,
  type CircleLevel,
  type CircleNames,
  DEFAULT_CIRCLE_NAMES,
  MAX_CIRCLE_NAME_LENGTH,
  validateCircleName,
} from '@/lib/circles';
import { loadCircleNames, saveCircleNames } from '@/lib/circles-api';
import { useSession } from '@/lib/session';

const LABELS: Record<CircleLevel, string> = {
  1: 'Innerster Kreis',
  2: 'Mittlerer Kreis',
  3: 'Äußerster Kreis',
};

type Form = Record<CircleLevel, string>;

const toForm = (names: CircleNames): Form => ({ 1: names[1] ?? '', 2: names[2] ?? '', 3: names[3] ?? '' });

export default function CircleNamesScreen() {
  const { session } = useSession();
  const [current, setCurrent] = useState<CircleNames | null>(null);
  const [form, setForm] = useState<Form>(toForm({}));
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  useFocusEffect(
    useCallback(() => {
      if (!session) return;
      let active = true;
      loadCircleNames(session.user.id)
        .then((names) => {
          if (!active) return;
          setError(null);
          setCurrent(names);
          setForm(toForm(names));
        })
        .catch(() => active && setError('Deine Kreisnamen konnten nicht geladen werden.'));
      return () => {
        active = false;
      };
    }, [session]),
  );

  async function save(userId: string) {
    const validationError = CIRCLE_LEVELS.map((level) => validateCircleName(form[level])).find(Boolean) ?? null;
    setError(validationError);
    if (validationError) return;

    setBusy(true);
    try {
      await saveCircleNames(userId, form);
      router.back();
    } catch {
      setError('Deine Kreisnamen konnten nicht gespeichert werden. Versuch es gleich noch einmal.');
      setBusy(false);
    }
  }

  if (!session || !current) {
    return (
      <View style={styles.center}>
        {error ? <Notice tone="error">{error}</Notice> : <ActivityIndicator color={colors.textMuted} />}
      </View>
    );
  }

  return (
    <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
      {CIRCLE_LEVELS.map((level) => (
        <Field
          key={level}
          label={`${LABELS[level]} (max. ${MAX_CIRCLE_NAME_LENGTH})`}
          value={form[level]}
          placeholder={DEFAULT_CIRCLE_NAMES[level]}
          onChangeText={(text) => setForm((previous) => ({ ...previous, [level]: text }))}
        />
      ))}
      <Text style={styles.hint}>Leer lassen = Standardname. Nur du siehst deine Kreisnamen.</Text>
      {error && <Notice tone="error">{error}</Notice>}
      <Button title="Speichern" onPress={() => save(session.user.id)} busy={busy} />
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  center: { flex: 1, alignItems: 'center', justifyContent: 'center', padding: 24 },
  content: { padding: 24, gap: 16 },
  hint: { color: colors.textMuted, fontSize: 14, lineHeight: 20 },
});
