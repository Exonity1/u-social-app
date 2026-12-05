import { CameraView, useCameraPermissions, type BarcodeScanningResult } from 'expo-camera';
import { router, useIsFocused } from 'expo-router';
import { useRef, useState } from 'react';
import { ActivityIndicator, Linking, StyleSheet, Text, View } from 'react-native';

import { Button, Notice } from '@/components/ui';
import { colors } from '@/constants/colors';
import { ConnectError, connectViaQr } from '@/lib/friends-api';
import { NOT_A_USOCIAL_CODE, parseQrPayload, translateQrConnectError } from '@/lib/qr';

export default function ScanScreen() {
  const [permission, requestPermission] = useCameraPermissions();
  // Bleibt der Scanner beim Tabwechsel im Stack gemountet, soll die Kamera trotzdem aus sein.
  const isFocused = useIsFocused();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // Die Kamera meldet denselben Code viele Male pro Sekunde: nur den ersten verarbeiten.
  const locked = useRef(false);

  async function handleScan({ data }: BarcodeScanningResult) {
    if (locked.current) return;
    locked.current = true;

    const token = parseQrPayload(data);
    if (!token) {
      // Kein U-social-Code: nichts an die Datenbank schicken.
      setError(NOT_A_USOCIAL_CODE);
      return;
    }

    setBusy(true);
    try {
      await connectViaQr(token);
      router.navigate({ pathname: '/friends', params: { connected: '1' } });
    } catch (connectError) {
      setError(connectError instanceof ConnectError ? connectError.message : translateQrConnectError(null));
      setBusy(false);
    }
  }

  function scanAgain() {
    setError(null);
    locked.current = false;
  }

  if (!permission) {
    return (
      <View style={styles.center}>
        <ActivityIndicator color={colors.textMuted} />
      </View>
    );
  }

  if (!permission.granted) {
    return (
      <View style={styles.center}>
        <Text style={styles.text}>
          Ohne Kamerazugriff kannst du keine Codes scannen. „Mein Code“ funktioniert trotzdem – dann scannt die andere
          Person deinen Code.
        </Text>
        {permission.canAskAgain ? (
          <Button title="Kamera erlauben" onPress={requestPermission} />
        ) : (
          <Button title="Einstellungen öffnen" variant="quiet" onPress={() => Linking.openSettings()} />
        )}
      </View>
    );
  }

  return (
    <View style={styles.screen}>
      {isFocused && (
        <CameraView
          style={StyleSheet.absoluteFill}
          facing="back"
          barcodeScannerSettings={{ barcodeTypes: ['qr'] }}
          onBarcodeScanned={busy || error ? undefined : handleScan}
        />
      )}
      <View style={styles.overlay}>
        {busy && <ActivityIndicator color={colors.text} />}
        {error ? (
          <View style={styles.panel}>
            <Notice tone="error">{error}</Notice>
            <Button title="Nochmal scannen" onPress={scanAgain} />
          </View>
        ) : (
          !busy && (
            <View style={styles.panel}>
              <Text style={styles.text}>Halte die Kamera auf den Code der anderen Person.</Text>
            </View>
          )
        )}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: '#000000' },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center', padding: 24, gap: 16 },
  overlay: { position: 'absolute', left: 24, right: 24, bottom: 32, gap: 12, alignItems: 'stretch' },
  panel: { backgroundColor: colors.surface, borderRadius: 16, padding: 16, gap: 12 },
  text: { color: colors.text, fontSize: 15, lineHeight: 22, textAlign: 'center' },
});
