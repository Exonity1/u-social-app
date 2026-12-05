import { Image } from 'expo-image';
import { useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';

import { colors } from '@/constants/colors';
import { getAvatarInitial } from '@/lib/profile';

// Profilbild oder Platzhalter mit Initiale – auch wenn das Bild nicht lädt.
export function Avatar({ uri, name, size }: { uri: string | null; name: string; size: number }) {
  const [failedUri, setFailedUri] = useState<string | null>(null);
  const shape = { width: size, height: size, borderRadius: size / 2 };

  if (uri && uri !== failedUri) {
    return (
      <Image
        source={{ uri }}
        style={shape}
        contentFit="cover"
        accessibilityLabel={`Profilbild von ${name}`}
        onError={() => setFailedUri(uri)}
      />
    );
  }
  return (
    <View style={[shape, styles.placeholder]} accessibilityLabel={`Kein Profilbild von ${name}`}>
      <Text style={[styles.initial, { fontSize: size * 0.4 }]}>{getAvatarInitial(name)}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  placeholder: {
    backgroundColor: colors.surfaceRaised,
    borderColor: colors.border,
    borderWidth: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  initial: { color: colors.accent, fontWeight: '700' },
});
