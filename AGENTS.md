# AGENTS.md – U social

Werkzeugübergreifendes Minimum für jeden Agenten. Ausführliche Regeln,
Architektur und Definition of Done: `.github/copilot-instructions.md`.
Fachlich: `docs/steckbrief.md`, Architektur: `docs/architektur.md`,
Reihenfolge: `docs/backlog.md`.

## Einrichten

```bash
npm install
npm run db:start      # lokales Supabase (Docker), wendet Migrationen an, schreibt .env.local
```

## Prüfen – nach jeder Änderung

```bash
npm run check         # Lint, Typecheck, Jest
npm run db:test       # pgTAP-Tests der Fachregeln (lokales Supabase muss laufen)
```

Eine Aufgabe ist erst fertig, wenn beide Befehle grün sind. Zeige die Ausgabe.

## Wo was liegt

- `src/app/` Screens (Expo Router), `src/components/` UI, `src/lib/` Supabase-Client und UI-Logik
- `src/lib/__tests__/` Jest-Tests
- `supabase/migrations/` Schema und Fachregeln (SQL), `supabase/tests/` pgTAP-Tests
- `docs/specs/<Nr>-<kurzname>.md` Spezifikation je Story (Vorlage `docs/specs/_vorlage.md`)

## Story umsetzen

1. Zuerst die freigegebene Spec-Datei lesen. Bei Widerspruch oder Lücke: nachfragen, nicht raten.
2. Beim Implementieren Testdateien nicht verändern – die Tests sind der Maßstab.

## Nicht ohne Rückfrage

- neue Abhängigkeiten hinzufügen
- Tests löschen, abschwächen oder überspringen (`it.skip`, `@ts-ignore`,
  `eslint-disable`, auskommentierte pgTAP-Tests)
- Prüf- oder CI-Konfiguration ändern (`eslint.config.js`, `tsconfig.json`,
  `.github/workflows/`)
- eine bereits gemergte Migration ändern oder `supabase db push` ausführen
- eine freigegebene Spec-Datei ändern

## Niemals – auch nicht mit Rückfrage

- committen, pushen, mergen oder rebasen – das macht ausschließlich Björn Bernhardt
- den `service_role`-Key verwenden

---

## Expo-Hinweise (aus dem Expo-Template)

This is an Expo/React Native mobile application. Prioritize mobile-first patterns, performance, and cross-platform compatibility.

## Expo has changed — do not trust your training data

Expo ships breaking changes every SDK release. APIs you remember are likely renamed, moved, or removed. Before writing any code that touches an Expo, EAS, or React Native API:

1. Read the major version of the `expo` package in `package.json`.
2. Fetch the matching versioned docs: `https://docs.expo.dev/versions/v<major>.0.0/`
3. For anything else, fetch https://docs.expo.dev/llms.txt — an index of all Expo docs with corrections to common LLM misconceptions. Follow its links to the specific page you need; never answer from memory.

## Commands

Use `bunx` instead of `npx` if the project uses bun (`bun.lock` present).

```bash
npx expo install <package>  # ALWAYS use instead of npm/yarn/pnpm/bun add — resolves SDK-compatible versions
npx expo start              # start the dev server
npx expo lint               # lint
npx tsc --noEmit            # typecheck
npx expo-doctor             # diagnose dependency and config issues
npx expo install --fix      # fix incompatible package versions
```

Run lint and typecheck before declaring any task done.

## Navigation & Routing

- Use **Expo Router** for all navigation. Routes live in `src/app/` — every file there is a screen, `_layout.tsx` files define navigators. Keep non-route code (components, hooks, utils) outside `src/app/`.
- Import `Link`, `router`, and `useLocalSearchParams` from `expo-router`.
- Docs: https://docs.expo.dev/router/introduction.md

## Building with EAS

Use EAS to build, sign, and submit the app in the cloud (`eas build`, `eas submit`) and to ship over-the-air updates (`eas update`) — no local Xcode or Android Studio required. Run EAS CLI as `bunx eas-cli <command>` in Bun projects, or `npx eas-cli@latest <command>` otherwise; substitute that for bare `eas` in docs examples.
Docs: https://docs.expo.dev/eas/index.md

## Rules

- If `ios/` and `android/` directories do not exist, they are generated (Continuous Native Generation). Never create or edit them by hand — configure native behavior in `app.json` and config plugins.
- Expo Go only includes its bundled native modules. After adding a library with native code, the app needs a development build: `npx expo run:ios|android` locally, or `eas build --profile development`.
- Prefer recommended Expo modules over third-party libraries, and check your available skills before adding dependencies. Docs: https://docs.expo.dev/versions/latest/index.md
