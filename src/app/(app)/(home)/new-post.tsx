import { router, useFocusEffect } from 'expo-router';
import { useCallback, useRef, useState } from 'react';
import { ScrollView, StyleSheet, Text } from 'react-native';

import { ChoiceGroup } from '@/components/choice-group';
import { Button, Field, Notice } from '@/components/ui';
import { colors } from '@/constants/colors';
import { CIRCLE_LEVELS, type CircleLevel, type CircleNames } from '@/lib/circles';
import { loadCircleNames } from '@/lib/circles-api';
import {
  DEFAULT_POST_CIRCLE,
  DEFAULT_POST_DURATION,
  formatAudienceLabel,
  formatDurationLabel,
  MAX_POST_BODY_LENGTH,
  POST_DURATIONS,
  type PostDuration,
  countPostChars,
  trimPostBody,
  validatePostBody,
} from '@/lib/posts';
import { createPost, PostError } from '@/lib/posts-api';
import { useSession } from '@/lib/session';

export default function NewPostScreen() {
  const { session } = useSession();
  const [body, setBody] = useState('');
  const [maxCircle, setMaxCircle] = useState<CircleLevel>(DEFAULT_POST_CIRCLE);
  const [duration, setDuration] = useState<PostDuration>(DEFAULT_POST_DURATION);
  const [circleNames, setCircleNames] = useState<CircleNames>({});
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  // Sperrt sofort, nicht erst nach dem nächsten Render: Ein Doppeltipp im selben
  // Moment darf nicht zwei Posts anlegen.
  const submitting = useRef(false);

  // Kreisnamen nur für die Beschriftung; fehlen sie, gelten die Standardnamen.
  useFocusEffect(
    useCallback(() => {
      if (!session) return;
      let active = true;
      loadCircleNames(session.user.id)
        .then((names) => active && setCircleNames(names))
        .catch(() => undefined);
      return () => {
        active = false;
      };
    }, [session]),
  );

  async function submit() {
    if (submitting.current) return;
    const validationError = validatePostBody(body);
    setError(validationError);
    if (validationError) return;

    submitting.current = true;
    setBusy(true);
    try {
      await createPost(trimPostBody(body), maxCircle, duration);
      router.back();
    } catch (postError) {
      // Der Text bleibt im Feld stehen.
      setError(postError instanceof PostError ? postError.message : 'Dein Post konnte nicht gespeichert werden.');
      submitting.current = false;
      setBusy(false);
    }
  }

  const length = countPostChars(body);

  return (
    <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
      <Field
        label="Was möchtest du teilen?"
        value={body}
        onChangeText={setBody}
        editable={!busy}
        multiline
        style={styles.body}
      />
      <Text style={[styles.counter, length > MAX_POST_BODY_LENGTH && { color: colors.danger }]}>
        {length}/{MAX_POST_BODY_LENGTH}
      </Text>
      <ChoiceGroup
        label="Sichtbar für"
        options={CIRCLE_LEVELS.map((level) => ({ value: level, label: formatAudienceLabel(level, circleNames) }))}
        value={maxCircle}
        onChange={setMaxCircle}
        disabled={busy}
      />
      <ChoiceGroup
        label="Verblasst nach"
        options={POST_DURATIONS.map((hours) => ({ value: hours, label: formatDurationLabel(hours) }))}
        value={duration}
        onChange={setDuration}
        disabled={busy}
      />
      {error && <Notice tone="error">{error}</Notice>}
      <Button title="Posten" onPress={submit} busy={busy} />
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  content: { padding: 24, gap: 16 },
  body: { minHeight: 140, textAlignVertical: 'top' },
  counter: { color: colors.textMuted, fontSize: 13, textAlign: 'right', marginTop: -8 },
});
