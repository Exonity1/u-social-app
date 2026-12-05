# Story 2: Verbinden per QR-Code

**Bezug:** Backlog-Eintrag 2 in `docs/backlog.md` · Kernfunktion aus
`docs/steckbrief.md`: „Verbinden beim echten Treffen“, Fachregel 3
(QR-Verbindung) aus dem Kriterien-Check · betroffene Komponenten laut
`docs/architektur.md`: Expo-App (Tab „Freunde“, Code anzeigen, Kamera),
Postgres (`connections`, `qr_tokens`, RPC-Funktionen, RLS), Supabase Storage
(Leseregel für Verbundene)

## Story (Nutzerperspektive)

Als Nutzerin möchte ich mich mit jemandem verbinden, indem eine Person den
rotierenden QR-Code der anderen scannt, damit nur Menschen verbunden sind,
die sich wirklich getroffen haben.

## Ein- und Ausgaben

- Neuer Tab „Freunde“ (zwischen „Start“ und „Profil“) mit
  - Button „Mein Code“: zeigt den eigenen QR-Code bildschirmfüllend
  - Button „Code scannen“: öffnet die Kamera
  - Liste der verbundenen Personen: Profilbild bzw. Platzhalter, Anzeigename,
    „Kennt ihr euch seit <Datum>“ (Format `TT.MM.JJJJ`, z. B. `05.12.2026`);
    die neueste Verbindung steht oben; keine Gesamtzahl
  - Antippen eines Eintrags öffnet das Profil der Person auf einer eigenen
    Seite mit Zurück-Navigation (nur lesen): Profilbild, Anzeigename,
    Pronomen, Bio, Lieblingsfoto, „Kennt ihr euch seit“
  - Der Kreis wird in dieser Story nirgends angezeigt; alle Verbindungen
    werden gleich behandelt (Kreise verwalten: Story 3)
- QR-Code:
  - Inhalt: `usocial:connect:<token>`; `<token>` sind 32 zufällige Bytes als
    genau 64 Hex-Zeichen in Kleinbuchstaben (`0–9`, `a–f`), erzeugt in der
    Datenbank
  - Die Datenbank speichert nur den SHA-256-Hash des Tokens, nie das Token selbst
  - Ein Token ist ab der Erzeugung **30 Sekunden** gültig und **einmal**
    verwendbar; die App holt alle 25 Sekunden ein neues
- Datenbank (Funktionen per RPC, Zeit über `p_now timestamptz default now()`):
  - `create_qr_token(p_now)` -> Token als Text; löscht dabei abgelaufene Tokens
    derselben Person
  - `connect_via_qr(p_token, p_now)` -> ID der neu verbundenen Person; legt
    beide Verbindungszeilen an und markiert das Token als benutzt
  - Ablehnungen meldet `connect_via_qr` als Fehler mit festem Schlüssel in der
    Meldung: `token_invalid` (unbekannt), `token_expired` (abgelaufen),
    `token_used` (schon verwendet), `token_own` (eigener Code),
    `already_connected` (schon verbunden). Die App übersetzt die Schlüssel in
    die deutschen Texte aus den Akzeptanzkriterien und Randfällen; die
    pgTAP-Tests prüfen den Schlüssel, nicht den Text
  - `connections(owner_id, friend_id, circle_level, connected_at)`: gerichtet,
    zwei Zeilen pro Freundschaft, `circle_level` 1–3, neue Verbindungen in
    Kreis 3 („Bekannte“)
  - `qr_tokens(token_hash, user_id, created_at, expires_at, used_at, used_by)`
  - Leserecht auf `profiles` nur noch spaltenweise (`id`, `display_name`,
    `bio`, `pronouns`, `avatar_path`, `favorite_photo_path`, `created_at`),
    damit Verbundene `is_admin` nicht sehen. Auch die eigene Person liest
    `is_admin` nicht mehr direkt; das wird erst in Story 11 über eine eigene
    Funktion gebraucht
- Neue Abhängigkeiten: `expo-camera` (Scannen), `react-native-svg` und
  `react-native-qrcode-svg` (Code anzeigen), installiert mit `npx expo install`;
  Versionen vor der Implementierung gegen `node_modules` prüfen

## Akzeptanzkriterien

1. Code anzeigen: Gegeben Björn ist eingeloggt – Wenn er „Mein Code“ öffnet –
   Dann sieht er einen QR-Code, der sich alle 25 Sekunden erneuert.
2. Verbinden (pgTAP): Gegeben Björn hat um 12:00:00 ein Token erzeugt – Wenn
   Saskia es um 12:00:10 einlöst – Dann gibt es zwei Zeilen in `connections`
   (Björn -> Saskia und Saskia -> Björn), beide in Kreis 3 und mit
   `connected_at` = 12:00:10, und das Token ist als benutzt markiert.
3. Gültigkeit (pgTAP): Ein Token, das um 12:00:00 erzeugt wurde, wird um
   12:00:29.999 noch angenommen und um 12:00:30 abgelehnt („Code abgelaufen“).
4. Einmalig (pgTAP): Gegeben Saskia hat Björns Token eingelöst – Wenn Clara
   dasselbe Token einlöst – Dann wird es abgelehnt („Code wurde schon
   verwendet“), und es entsteht keine Verbindung.
5. Nicht mit sich selbst (pgTAP): Löst Björn sein eigenes Token ein, wird es
   abgelehnt („Das ist dein eigener Code“), es entsteht keine Verbindung, und
   das Token bleibt unbenutzt.
6. Keine doppelte Verbindung (pgTAP): Gegeben Björn und Saskia sind verbunden –
   Wenn Saskia ein neues Token von Björn einlöst – Dann wird es abgelehnt
   („Ihr seid schon verbunden“), es entsteht keine weitere Zeile, und der
   bisherige `connected_at` bleibt unverändert.
7. Geheime Einsortierung (pgTAP): Gegeben Björn und Saskia sind verbunden –
   Dann kann Saskia ihre eigene Verbindungszeile lesen, aber nicht Björns Zeile
   (also nicht, in welchem Kreis sie bei Björn steht).
8. Profile von Verbundenen (pgTAP): Verbundene können gegenseitig
   Anzeigename, Bio, Pronomen und Bildpfade lesen und die beiden Bilder im
   Bucket `profile-images` laden; nicht verbundene Personen sehen nichts davon.
9. Freundesliste: Nach dem Scannen sieht die scannende Person sofort
   „Ihr seid jetzt verbunden“ und die neue Person oben in ihrer Liste; die
   Person, die den Code gezeigt hat, sieht sie, sobald sie den Code schließt.

## Randfälle

- Token genau 30 Sekunden alt -> abgelaufen (Grenze: gültig nur, solange
  `p_now < expires_at`)
- Zwei Personen scannen denselben Code fast gleichzeitig -> nur die erste
  Einlösung gelingt, die zweite erhält „Code wurde schon verwendet“
- Unbekanntes Token -> „Ungültiger Code“
- Gescannter QR-Code ist kein U-social-Code (kein Präfix `usocial:connect:`
  oder dahinter nicht genau 64 Hex-Zeichen in Kleinbuchstaben, z. B. mit
  Großbuchstaben, zu kurz, zu lang oder mit Leerzeichen) -> „Das ist kein U-social-Code“,
  es wird nichts an die Datenbank geschickt
- Kamera-Berechtigung verweigert -> Hinweis, dass Scannen dann nicht möglich ist;
  „Mein Code“ funktioniert weiter
- Keine Verbindung zum Server beim Erzeugen oder Einlösen -> Fehlermeldung,
  nichts wird angelegt
- Noch keine Verbindungen -> Liste zeigt einen kurzen Hinweis, wie man sich verbindet
- „Mein Code“ wird geschlossen und wieder geöffnet -> sofort ein neues Token

## Missbrauchsfälle

- Als Angreifer rate ich Tokens -> 32 Zufallsbytes sind praktisch nicht zu
  erraten; gespeichert ist nur der Hash
- Als Angreifer verschicke ich einen Screenshot des Codes -> nach 30 Sekunden
  abgelaufen, danach einmal verbraucht
- Als Angreifer lege ich per API selbst Zeilen in `connections` an oder ändere
  sie -> verweigert, nur `connect_via_qr` darf anlegen (pgTAP)
- Als Angreifer lese ich `qr_tokens` -> nichts lesbar (pgTAP)
- Als Angreifer rufe ich `create_qr_token` oder `connect_via_qr` ohne Login
  auf -> verweigert (pgTAP)
- Als Angreifer lese ich `is_admin` einer verbundenen Person -> nicht lesbar;
  Verbundene sehen nur die Profilfelder aus Kriterium 8 (pgTAP)

## Abgrenzung

- Blockieren und „keine Verbindung bei Blockierung“: Story 9 (Fachregel 3 wird
  dort vervollständigt)
- Freund entfernen: Story 9
- Kreise ändern und Kreisnamen: Story 3
- Sortierung der Freundesliste nach letztem Kontakt: Story 3
- Live-Benachrichtigung an die Person, die den Code zeigt: nicht vorgesehen
- Erneutes Scannen bestehender Freunde als „Wiedersehen“: nicht vorgesehen

## Offene Fragen

*(keine – Abhängigkeiten und spaltenweises Leserecht am 05.12.2026 entschieden)*

## Freigabe

Freigegeben von Björn Bernhardt am 05.12.2026.

Änderungen nach der Freigabe: Datum, was, warum.

- 05.12.2026: `p_now` wird nur beachtet, wenn der Aufruf nicht über die API kommt (Tests, SQL-Konsole). Über PostgREST gilt immer die Serverzeit. Warum: Sonst könnte ein Client mit einer alten Zeit einen abgelaufenen Code einlösen, was dem Missbrauchsfall „Screenshot“ widerspricht. Neuer pgTAP-Test dafür: API-Aufruf (`request.method` gesetzt) mit alter `p_now` wird mit `token_expired` abgelehnt.
