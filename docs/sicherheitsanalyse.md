# Sicherheitsanalyse: U social

*Autor: Björn Bernhardt*

## 1. Ziel und Umfang

U social ist als soziales Netzwerk ohne öffentliche Reichweite gedacht („healthy
by design“): Man teilt Inhalte nur mit Menschen, die man im echten Leben
getroffen hat, und steuert über drei Kreise, wer wie persönliche Posts sieht.
Genau daraus ergeben sich die wichtigsten Schutzziele: Die eigene
Kreis-Einsortierung muss strikt geheim bleiben (sonst entsteht sozialer Druck),
private Profilbilder und Posts dürfen nur für berechtigte Verbundene sichtbar
sein, und es darf für Dritte nicht nachvollziehbar sein, wer mit wem verbunden ist oder
wer welchen Post wann gelesen hat. Diese Analyse dokumentiert die
schützenswerten Daten, realistische Angreifer, die umgesetzten Schutzmaßnahmen,
gefundenen Lücken, durchgeführten Prüfungen und bewusst akzeptierten
Restrisiken zum Abgabestand vom 06.12.2026.

**Betrachtete Teile:**

| Teil | Technik |
| --- | --- |
| App | Expo / React Native (Android), Supabase-Client mit anon key |
| Backend | Supabase Cloud: Postgres 17 mit RLS, RPC-Funktionen, Storage-Bucket `profile-images`, Auth (E-Mail + Passwort) |
| Entwicklung | lokales Supabase (Docker), Handy per USB/WLAN, GitHub mit CI und GitHub-Integration für Migrationen |

## 2. Schützenswerte Daten

| Daten | Wo | Wer darf sie sehen |
| --- | --- | --- |
| Profil (Name, Bio, Pronomen, Bildpfade) | `profiles` | man selbst und Verbundene; `is_admin` niemand per API |
| Profilbild, Lieblingsfoto | Bucket `profile-images` | man selbst und Verbundene |
| Verbindungen und **Kreis-Einsortierung** | `connections` | nur die eigene Blickrichtung |
| Kreisnamen | `circle_names` | nur man selbst |
| Posts | `posts` | Autor immer; Verbundene im gewählten Kreis bis zum Ablauf |
| **Gewählter Kreis eines Posts** | `post_audiences` | nur der Autor |
| QR-Tokens | `qr_tokens` (nur SHA-256-Hash) | niemand direkt |
| Letzter Feed-Besuch | `user_state` | nur man selbst |

## 3. Angreifer

Für U social sind vor allem folgende realistische Angreiferprofile relevant:

- **Neugierige verbundene Person:** Kennt die eigene Verbindung, möchte aber
  herausfinden, in welchem Kreis sie beim Gegenüber steht, für welchen Kreis
  ein Post bestimmt war oder wann jemand zuletzt online war.
- **Nicht verbundene oder entfernte Person:** Versucht, Profile, private
  Profilbilder oder Posts von Nutzern zu lesen, mit denen keine (oder keine
  aktive) Verbindung besteht.
- **Technisch versierter Nutzer an der App vorbei:** Umgeht die Expo-App und
  spricht die Supabase-API (PostgREST / RPC / Storage) direkt mit dem
  öffentlichen `anon`-Key und dem eigenen JWT an, um z. B. Parameter wie
  `p_now` zu manipulieren, direkt in Tabellen zu schreiben oder fremde Zeilen
  zu ändern.
- **Angreifer ohne Login:** Versucht ohne Konto oder Sitzung über den
  öffentlichen `anon`-Key Daten auszulesen oder Datenbankfunktionen
  aufzurufen.
- **Trittbrettfahrer beim Verbinden:** Fotografiert einen angezeigten QR-Code
  ab oder leitet ihn weiter, um sich ohne echtes Treffen zu verbinden.

## 4. Bedrohungen und Maßnahmen im Produkt

| # | Bedrohung | Maßnahme im Produkt | Beleg |
| --- | --- | --- | --- |
| B1 | Fremde Daten lesen oder ändern | RLS auf allen Tabellen, `revoke all` + gezielte (teils spaltenweise) Grants | pgTAP in jeder Story, z. B. `profiles.test.sql`, `circles.test.sql` |
| B2 | Eigene Einsortierung bei anderen herausfinden | gerichtete `connections` (nur eigene Zeile lesbar); Kreis eines Posts in `post_audiences` nur für den Autor; `can_see_post` nur für `auth.uid()` ohne Betrachter-Parameter | `qr_connect.test.sql` (Test 21), `posts.test.sql` (u. a. `hasnt_column`, Test 30) |
| B3 | `is_admin` lesen oder setzen | spaltenweises Lese- und Schreibrecht auf `profiles` | `profiles.test.sql`, `qr_connect.test.sql` (Test 24) |
| B4 | Ohne Treffen verbinden (Raten, Screenshot, Weiterleiten) | 32 Zufallsbytes, nur SHA-256-Hash gespeichert, 30 s gültig, einmalig; `FOR UPDATE` | `qr_connect.test.sql` |
| B5 | Sich per API mit fremder Person verbinden (`friend_id` umschreiben) | nur `connect_via_qr` legt an; nur `circle_level` änderbar | `circles.test.sql` Tests 11–14, `qr_connect.test.sql` Test 30/31 |
| B6 | Zeit manipulieren (abgelaufene Codes/Posts sehen, ewige Posts) | `effective_now`: über die API gilt immer die Serverzeit | `qr_connect.test.sql` (34/35), `posts.test.sql` (38/39), `feed.test.sql` (25–27) |
| B7 | Post mit falschem Autor, Zeitpunkt oder Ablauf anlegen | nur `create_post`; Ablauf zusätzlich als Check-Constraint | `posts.test.sql` |
| B8 | Schadhafte Dateien hochladen oder auf fremde Dateien zeigen | Bucket nur `image/jpeg`, max. 5 MB; Storage-Policies auf genau zwei Dateinamen; Check-Constraints auf Bildpfade | `profile_edit.test.sql`; SVG-Upload manuell abgelehnt (Story 1) |
| B9 | Gleichzeitige Aufrufe (doppelte Einlösung, Deadlock) | `FOR UPDATE`, Paar-Sperre (`pg_advisory_xact_lock`) in `connect_via_qr` und `remove_connection` | Code-Review; mit pgTAP nicht parallel testbar |
| B10 | Nach dem Entfernen weiter Zugriff | Sichtbarkeit setzt Verbindung voraus; `remove_connection` löscht beide Richtungen | `remove_connection.test.sql` |
| B11 | Lesespuren („wer hat meinen Post gesehen“) | keine Tabelle für Lesebestätigungen; `user_state` nur für einen selbst | `feed.test.sql` (Test 5, 18) |
| B12 | Unnötige Rechte der App | Mikrofon gesperrt (`blockedPermissions`), Kamera als einzige Geräteberechtigung | `app.json` |
| B13 | Zu offene Datenbankfunktionen | `revoke execute` für `anon` bei allen eigenen RPCs; `rls_auto_enable` (Supabase-Automatik) entzogen | Migration `20261206140000_revoke_rls_auto_enable.sql`, Security Advisor |
| B14 | Geheimnisse im Repository | `.env*.local` in `.gitignore`, nur `.env.example` versioniert; anon key bewusst öffentlich, service_role-Key nie in der App | `git ls-files` |

Alle Fach- und Zugriffsregeln liegen bewusst in Postgres (RLS, Constraints und
`security definer`-Funktionen) statt nur in der App. Weil der `anon`-Key in
jeder Client-App öffentlich sichtbar ist, kann jeder Nutzer die App umgehen und
PostgREST oder Storage direkt ansprechen – Schutzmaßnahmen im UI allein wären
damit wirkungslos. Die App prüft Grenzwerte nur zusätzlich vorab für eine
bessere Bedienbarkeit.

## 5. Gefundene und behobene Lücken

| Lücke | Gefunden durch | Wann | Behoben |
| --- | --- | --- | --- |
| Bildpfade konnten auf Dateien fremder Nutzer zeigen | Test-Review (Story 1) | 04.12. | Check-Constraints, `c72aa23` |
| `p_now` vom Client: abgelaufene QR-Codes einlösbar | Implementierung (Story 2) | 05.12. | `effective_now`, Test per Mutant geprüft (`ed0f00e`) |
| Deadlock bei gegenseitigem Scannen | Zweitmodell-Review (Story 2) | 05.12. | Paar-Sperre (`dacc6e4`) |
| `owner_id` in `circle_names` umschreibbar | Test-Review (Story 3) | 05.12. | nur `name` änderbar, Test ergänzt |
| `max_circle` in `posts` hätte die Einsortierung verraten | Spec-Entwurf (Story 4) | 05.12. | `post_audiences` |
| `rls_auto_enable()` ohne Login aufrufbar | Supabase Security Advisor | 06.12. | Migration `20261206140000` |
| Mikrofon-Berechtigung ohne Nutzen | APK-Prebuild | 06.12. | `blockedPermissions` |

Auffällig an dieser Liste ist, dass keine einzige dieser sieben Lücken durch
normale Funktionstests gefunden wurde: Sie fielen im Spec-Entwurf, beim
Test-Review vor dem roten Commit, im Zweitmodell-Review, im Supabase Security
Advisor oder erst beim APK-Prebuild auf. Funktionstests prüfen vor allem, ob
der gewünschte Ablauf klappt; Sicherheits- und Parallelitätslücken entstehen
dagegen oft an fehlenden Annahmen (z. B. `p_now` über die API, `UPDATE` auf
`owner_id`, parallele Transaktionen oder fremde Automatik-Funktionen in der
Cloud). Erst die Kombination aus eigenem Hinterfragen, Zweitmodell-Review und
automatischen Prüfwerkzeugen hat diese Lücken sichtbar gemacht.

## 6. Prüfungen

| Prüfung | Ergebnis (06.12.2026) |
| --- | --- |
| `npm audit --omit=dev` vor dem Fix | 8 (1 kritisch, 1 hoch, 5 mittel, 1 niedrig) – alle in Build- und Entwicklungswerkzeugen (Expo CLI, Metro), keine im App-Code |
| `npm audit fix` (ohne `--force`) | 3 mittel übrig (`minimatch` in `@expo/fingerprint`); gesamt 22 mittel (Jest, ESLint) |
| `npm audit fix --force` | bewusst nicht: würde Expo auf 52 zurückstufen |
| `license-checker --production` | 587 Pakete, alle freizügig (MIT, ISC, BSD, Apache-2.0 u. a.); MPL-2.0 (2, dateibezogen), CC-BY-4.0 (1), BSD-3-Clause OR GPL-2.0 (1, BSD gewählt) |
| Supabase Security Advisor | 1 Fund behoben (`rls_auto_enable`); übrige Warnungen bewusst akzeptiert (siehe Restrisiken) |
| Secrets | nur `.env.example` versioniert |

## 7. Akzeptierte Restrisiken

| Restrisiko | Warum akzeptiert |
| --- | --- |
| Eingeloggte dürfen die eigenen `security definer`-Funktionen aufrufen (Advisor-Warnung) | gewollte Schnittstelle; jede Funktion arbeitet nur für `auth.uid()` und ist mit Missbrauchsfällen getestet |
| `qr_tokens` hat RLS ohne Policy (Advisor-Info) | gewollt: niemand liest die Tabelle direkt |
| Bereits ausgestellte Signed URLs gelten bis zu 1 h weiter | Ablaufzeit begrenzt den Schaden; neue Abrufe sind sofort gesperrt |
| Fremder Scan des eigenen QR-Codes in einer Gruppe (kein Blockieren) | Person erscheint sofort in der Liste und lässt sich entfernen; Blockieren erst mit DMs sinnvoll (Story 18) |
| Verbleibende mittlere `npm audit`-Meldungen | nur Build-/Testwerkzeuge; Behebung über reguläres Expo-Update |
| Geräteuhr beeinflusst „vor …“ und Verblassen | rein optisch; Sichtbarkeit entscheidet die Serverzeit |
| Lokales Supabase und Studio im WLAN ohne Passwort erreichbar | nur in der Entwicklung, nur im Heimnetz; Produktion läuft in der Supabase Cloud |
| anon key steckt in der App | dafür gedacht; Schutz kommt aus RLS |

Am ehesten anzugehen sind aus meiner Sicht zwei Punkte: erstens die
Laufzeit der Signed URLs für Profilbilder (aktuell 1 Stunde), weil sie das
einzige echte Zeitfenster nach dem Entfernen einer Person bildet, und zweitens
das lokale Entwicklungs-Setup (Supabase und Studio im Heim-WLAN), das man in
fremden Netzen strikt auf `localhost` begrenzen sollte. Die übrigen
Restrisiken (z. B. die bewussten `security definer`-RPCs oder die rein optische
Geräteuhr beim Verblassen) sind technisch begründet und gut eingegrenzt.

## 8. Offene Punkte

Für den weiteren Ausbau nach dem MVP stehen folgende Sicherheitsthemen als
Nächstes an:

- **Blockieren und Melden (Story 18 und Story 10):** Sobald Direktnachrichten
  oder Kommentare hinzukommen, reicht „Freund entfernen“ nicht mehr allein –
  dann braucht es Blockieren (inkl. Sperre gegen erneutes QR-Verbinden) und
  einen Melde-Ablauf mit automatischem Ausblenden.
- **Konto löschen (DSGVO / Selbstbestimmung):** Nutzer sollen ihr Konto
  inklusive Profil, Posts und Storage-Bildern selbstständig vollständig löschen
  können.
- **Passwort- und Auth-Härtung in Supabase Auth:** Mindestlänge, Schutz gegen
  bekannte geleakte Passwörter und Rate-Limits für Login/Registrierung im
  Cloud-Projekt prüfen und dokumentieren.
- **Kürzere Laufzeit für Signed URLs:** Verkürzung von 1 Stunde auf z. B.
  5–10 Minuten, damit entfernte Verbindungen auch bei bereits geladenen
  Bild-URLs noch schneller wirksam werden.
- **Abhängigkeiten laufend aktuell halten:** Dependabot im Repository
  aktivieren, damit die verbleibenden mittleren `npm audit`-Hinweise mit dem
  nächsten Expo-SDK-Update automatisch geschlossen werden.
