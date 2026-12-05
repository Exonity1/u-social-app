import { useFocusEffect } from 'expo-router';
import { useCallback, useState } from 'react';
import { ActivityIndicator, StyleSheet, Text, useWindowDimensions, View } from 'react-native';
import QRCode from 'react-native-qrcode-svg';

import { Button, Notice } from '@/components/ui';
import { colors } from '@/constants/colors';
import { createQrToken } from '@/lib/friends-api';
import { buildQrPayload, QR_ROTATION_INTERVAL_MS } from '@/lib/qr';

export default function MyCodeScreen() {
  const { width } = useWindowDimensions();
  const [token, setToken] = useState<string | null>(null);
  const [failed, setFailed] = useState(false);

  const refresh = useCallback(
    () =>
      createQrToken()
        .then((next) => {
          setFailed(false);
          setToken(next);
        })
        .catch(() => {
          // Ein altes Token wäre bald abgelaufen: lieber keinen Code zeigen.
          setFailed(true);
          setToken(null);
        }),
    [],
  );

  // Beim Öffnen sofort ein neues Token holen, danach alle 25 Sekunden.
  // Beim Verlassen stoppt die Erneuerung; erneutes Öffnen holt wieder sofort eins.
  useFocusEffect(
    useCallback(() => {
      refresh();
      const timer = setInterval(refresh, QR_ROTATION_INTERVAL_MS);
      return () => {
        clearInterval(timer);
        // Beim Zurückkehren keinen alten, evtl. abgelaufenen Code aufblitzen lassen.
        setToken(null);
      };
    }, [refresh]),
  );

  // QR-Codes brauchen hellen Hintergrund und Rand, sonst scannen manche Kameras schlecht.
  const size = Math.min(width - 96, 320);

  return (
    <View style={styles.screen}>
      <View style={[styles.card, { width: size + 32, height: size + 32 }]}>
        {token ? (
          <QRCode value={buildQrPayload(token)} size={size} color="#000000" backgroundColor="#FFFFFF" ecl="M" />
        ) : (
          !failed && <ActivityIndicator color={colors.accentText} />
        )}
      </View>
      {failed ? (
        <>
          <Notice tone="error">Dein Code konnte nicht erzeugt werden. Prüf deine Internetverbindung.</Notice>
          <Button title="Erneut versuchen" variant="quiet" onPress={refresh} />
        </>
      ) : (
        <Text style={styles.hint}>
          Lass die andere Person diesen Code scannen. Er erneuert sich alle 25 Sekunden und gilt nur einmal.
        </Text>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, alignItems: 'center', justifyContent: 'center', padding: 24, gap: 24 },
  card: { backgroundColor: '#FFFFFF', borderRadius: 20, alignItems: 'center', justifyContent: 'center' },
  hint: { color: colors.textMuted, fontSize: 15, lineHeight: 22, textAlign: 'center' },
});
