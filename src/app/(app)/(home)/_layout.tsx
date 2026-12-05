import { Stack } from 'expo-router';

import { colors } from '@/constants/colors';

// Eigener Stack im Tab „Start“, damit „Neuer Post“ eine Seite mit Zurück-Navigation ist.
export default function HomeLayout() {
  return (
    <Stack
      screenOptions={{
        headerStyle: { backgroundColor: colors.background },
        headerTintColor: colors.text,
        headerShadowVisible: false,
        contentStyle: { backgroundColor: colors.background },
      }}>
      <Stack.Screen name="index" options={{ headerShown: false }} />
      <Stack.Screen name="new-post" options={{ title: 'Neuer Post' }} />
    </Stack>
  );
}
