import { Stack } from 'expo-router';

import { colors } from '@/constants/colors';

// Eigener Stack im Tab „Freunde“, damit Code, Scanner und Freundesprofil
// eine Zurück-Navigation haben und die Tableiste sichtbar bleibt.
export default function FriendsLayout() {
  return (
    <Stack
      screenOptions={{
        headerStyle: { backgroundColor: colors.background },
        headerTintColor: colors.text,
        headerShadowVisible: false,
        contentStyle: { backgroundColor: colors.background },
      }}>
      <Stack.Screen name="index" options={{ headerShown: false }} />
      <Stack.Screen name="code" options={{ title: 'Mein Code' }} />
      <Stack.Screen name="scan" options={{ title: 'Code scannen' }} />
      <Stack.Screen name="circles" options={{ title: 'Kreise umbenennen' }} />
      <Stack.Screen name="[id]" options={{ title: '' }} />
    </Stack>
  );
}
