# Architektur: U social

## Skizze

Die App ist bewusst dünn: Es gibt kein eigenes Backend. Die Fachregeln liegen
als SQL-Funktionen, RLS-Policies und Trigger in Postgres (Supabase) und werden
als Migrations im Repository versioniert. So gelten sie für jeden Zugriff –
auch an der App vorbei – und werden genau dort getestet, wo sie laufen.

```mermaid
flowchart TD
    App["Expo-App (React Native, TypeScript)<br/>Screens, UI-Logik"] -->|supabase-js| Auth[Supabase Auth<br/>E-Mail + Passwort]
    App -->|Tabellen & RPC| API[PostgREST]
    App -->|Upload, Signed URLs| Storage[Supabase Storage]
    App -->|DMs live| RT[Realtime]
    API --> DB[(Postgres)]
    RT --> DB
    DB --- Rules["Fachregeln<br/>SQL-Funktionen, RLS-Policies, Trigger"]
    Storage -->|Storage-Policies nutzen Regeln| Rules
    Cron[pg_cron] -->|Aufräumen| DB
    Tests["pgTAP-Tests<br/>(supabase test db in der CI)"] -.prüfen.-> Rules
    Jest["Jest-Tests"] -.prüfen.-> App
```

Die Skizze zeigt den Zielzustand. Im MVP umgesetzt sind App, Auth, PostgREST,
Storage (nur Profilbilder), Postgres mit Fachregeln sowie beide Testebenen;
Realtime (Direktnachrichten, Story 7) und `pg_cron` sind geplant.

## Datenmodell

```mermaid
erDiagram
    profiles ||--|| user_state : hat
    profiles ||--o{ circle_names : benennt
    profiles ||--o{ connections : "owner"
    profiles ||--o{ qr_tokens : erzeugt
    profiles ||--o{ blocks : blockiert
    profiles ||--o{ posts : schreibt
    posts ||--|| post_audiences : "nur für Autor"
    posts ||--o| meetups : "bei Typ meetup"
    posts ||--o{ meetup_responses : erhält
    posts ||--o{ comments : erhält
    profiles ||--o{ conversations : führt
    conversations ||--o{ messages : enthält
    profiles ||--o{ reports : meldet
    profiles ||--o{ moderation_actions : betrifft
```

Auch das Datenmodell zeigt den Zielzustand. Welche Tabellen im MVP umgesetzt
sind, steht in der Spalte „Status“ (✅ = als Migration in `supabase/migrations`).

| Tabelle | Status | Wichtige Spalten | Anmerkung |
| --- | --- | --- | --- |
| `profiles` | ✅ MVP | id (= auth.users.id), display_name, bio, pronouns, avatar_path, favorite_photo_path, is_admin | Anzeigename nicht eindeutig; `is_admin` für Nutzer nicht änderbar |
| `user_state` | ✅ MVP | user_id, feed_seen_at | getrennt vom Profil, weil Freunde das Profil lesen dürfen; nur für die Person selbst lesbar, gesetzt nur über `open_feed` (liefert den alten Zeitpunkt und setzt den neuen); keine Lesespuren für Autoren |
| `circle_names` | ✅ MVP | owner_id, circle_level (1–3), name | nur eigene Namen; fehlt eine Zeile, gilt der Standardname Close Friends / Friends / Bekannte |
| `connections` | ✅ MVP | owner_id, friend_id, circle_level, connected_at, last_contact_at | gerichtet, zwei Zeilen pro Freundschaft; nur `owner_id = auth.uid()` lesbar, nur `circle_level` änderbar; `last_contact_at` setzt die Datenbank (Sortierung der Freundesliste) |
| `qr_tokens` | ✅ MVP | token_hash, user_id, created_at, expires_at, used_at, used_by | nur SHA-256-Hash; 30 s gültig, einmal verwendbar, App erneuert alle 25 s; für Nutzer nicht lesbar |
| `blocks` | gestrichen (Story 18, unter der MVP-Linie) | blocker_id, blocked_id | löscht bestehende Verbindungen |
| `posts` | ✅ MVP (nur Typ `text`) | id, author_id, type, body, media_path, duration_hours, created_at, expires_at, hidden_at | Typen: text, image, video, audio, meetup; Anlegen nur über `create_post`; `media_path` und `hidden_at` kommen mit Story 6 bzw. 10 |
| `post_audiences` | ✅ MVP | post_id, max_circle | nur für den Autor lesbar, damit Betrachter nicht auf ihren Kreis schließen können; `can_see_post()` liest sie intern |
| `meetups` | geplant (Story 12) | post_id, location_name, starts_at | Zusatzdaten für Treffen-Posts |
| `meetup_responses` | geplant (Story 12) | post_id, user_id, response | Zusagen für alle sichtbar, Absagen nur für den Autor |
| `comments` | geplant (Story 8) | id, post_id, author_id, body, created_at, hidden_at | sichtbar für alle, die den Post sehen |
| `conversations` | geplant (Story 7) | id, user_a, user_b | eine pro Paar |
| `messages` | geplant (Story 7) | id, conversation_id, sender_id, body, media_path, reply_to_post_id | `reply_to_post_id` für „als DM antworten“ |
| `reports` | geplant (Story 10) | reporter_id, target_type, target_id, reason, snapshot, status | eindeutig je Melder und Ziel; Snapshot sichert Beweise |
| `moderation_actions` | geplant (Story 11) | admin_id, user_id, action, report_id, created_at | warn / delete_content / delete_account |

Storage-Buckets: `profile-images` (Profilbild und Lieblingsfoto, für Verbundene lesbar; ✅ MVP), `media` (Pfad
`author_id/post_id/datei`, Lesen nur bei `can_see_post`; geplant, Story 6), `evidence` (nur Admins; geplant,
Story 10).

Fachregeln als Datenbankobjekte: `can_see_post()`, Prüfung der Ablaufdauer auf
`posts`, `connect_via_qr()` als RPC (alle ✅ MVP), Trigger auf `reports` für das
automatische Ausblenden (geplant, Story 10). Zeitabhängige Funktionen bekommen
einen Parameter `p_now` (Standard `now()`), damit Grenzfälle exakt testbar sind.

## Technologie-Stack

| Bereich | Wahl |
| --- | --- |
| Sprache | TypeScript (App), SQL / PL/pgSQL (Fachregeln) |
| Framework | Expo (React Native) mit Expo Router |
| Datenbank | Supabase (Postgres, Auth, Storage; Realtime geplant): lokal per Docker zum Entwickeln, ein Cloud-Projekt in Frankfurt mit dem Stand von `main` |
| Tests | pgTAP über `supabase test db` in der CI (optional lokal per Docker), Jest für UI-Logik |
| Linter | ESLint |
| CI | GitHub Actions |
| Build | EAS Build (APK) – geplant (Story 17); im MVP läuft die App über Expo Go |

## Entscheidungsprotokoll

| Datum | Entscheidung | Begründung | Alternative (z. B. Agenten-Vorschlag) |
| --- | --- | --- | --- |
| 08.11.2026 | Expo (React Native) statt React-Web-App | Kamera, Audio, Video und eine installierbare App sind für eine Freundes-App zentral | Ursprüngliche Idee: React + Vercel als Web-App |
| 08.11.2026 | Kein eigenes Backend, Fachregeln in Postgres (SQL-Funktionen, RLS, Trigger) | Ein Ort der Wahrheit; Regeln gelten auch für Zugriffe an der App vorbei | Eigener Node-Server mit API |
| 08.11.2026 | Fachregeln mit pgTAP gegen lokales Supabase testen | Getestet wird die echte Implementierung, nicht eine Nachbildung | **Agenten-Vorschlag verworfen:** Regeln zusätzlich als reinen TypeScript-Code mit Mock-Daten testen – hätte nur eine Kopie geprüft, die von der echten Regel abweichen kann |
| 08.11.2026 | Gerichtete Verbindungen (zwei Zeilen pro Freundschaft) | Geheime Einsortierung wird per RLS in der Datenbank erzwungen | Eine Zeile mit zwei Kreisspalten – dann wäre die fremde Einsortierung lesbar |
| 08.11.2026 | Drei feste, umbenennbare Kreise | Ein Schichtenmodell ist einfacher als frei definierbare Gruppen | Beliebig viele Gruppen (vgl. Google+ Circles) |
| 08.11.2026 | Ablaufdauer nur 24 h / 72 h / 7 Tage | 12 h würde FOMO und ständiges Nachsehen fördern | 12 h als zusätzliche Option |
| 08.11.2026 | Login per E-Mail + Passwort | Einfach, Test-Accounts leicht anlegbar | Magic Link, Social Login |
| 08.11.2026 | Anzeigename nicht eindeutig, kein @handle | Verbinden nur per QR, daher keine Suche nötig | Eindeutige Nutzernamen |
| 08.11.2026 | Freund entfernen löscht beide Richtungen | Keine „halben“ Freundschaften | Einseitiges Entfernen |
| 08.11.2026 | Privates Archiv: Medien eigener Posts bleiben erhalten | Gewünschtes Feature; Speicherverbrauch wächst dadurch bewusst | Medien nach Ablauf löschen |
| 08.11.2026 | Supabase-CLI als devDependency | Gleiche Version für Team und CI | Globale Installation |
| 08.11.2026 | Repository auf GitHub, CI über GitHub Actions | Mit dem Dozenten abgesprochen | Nordakademie-GitLab mit `.gitlab-ci.yml` |
| 08.11.2026 | Endpunkt ist eine APK, keine Store-Verteilung | Reicht für Prüfung und Tests | App Store / Play Store |
| 11.11.2026 | Projekt allein fortführen, Scope und MVP-Linie unverändert | Teampartnerin fällt für das Semester aus; voller Scope bleibt Ziel, die MVP-Linie ist das Sicherheitsnetz | **Agenten-Vorschlag verworfen:** MVP-Linie für eine Person nach oben verschieben |
| 20.11.2026 | Nur ein Supabase-Cloud-Projekt (Demo), kein eigenes Projekt für echte Nutzer | Für die Uni-Abgabe gibt es keine echten Nutzer; ein zweites Projekt kann später für Freunde angelegt werden | **Agenten-Vorschlag verworfen:** zwei Cloud-Projekte für dev und prod |
| 20.11.2026 | Selbst-Review am Folgetag mit Checkliste (`.github/pull_request_template.md`) statt Partner-Review | Ein-Personen-Team | Review-Pflicht beibehalten – nicht mehr erfüllbar |
| 20.11.2026 | `.gitattributes` erzwingt LF-Zeilenenden | Nach einem Rechnerwechsel zeigte Git 37 Dateien als geändert, die sich nur in den Zeilenenden unterschieden | `core.autocrlf` auf jedem Rechner einzeln einstellen |
| 25.11.2026 | Migrationen kommen nur über die GitHub-Integration beim Merge nach `main` in die Cloud | Die Cloud entspricht immer genau `main`; nur Code mit grüner CI erreicht die Demo | **Agenten-Vorschlag verworfen:** vor dem Merge manuell per `supabase db push` in die Cloud spielen und dort am Handy testen – die Cloud hätte ungemergte Migrationen enthalten können |
| 25.11.2026 | Gemergte Migrationen werden nie geändert, Korrekturen nur als neue Migration | Repository und Cloud-Datenbank bleiben synchron | Migration anpassen und `db reset` – in der Cloud nicht möglich |
| 25.11.2026 | Testen vor dem Merge lokal, Handy per USB über `adb reverse` | Keine Firewall-Regeln, keine wechselnden IP-Adressen, funktioniert auch am Handy-Hotspot und offline | Handy per WLAN (Firewall-Block-Regeln, Hotspot als öffentliches Netz); Supabase Pro mit Branching (ca. 25 $/Monat) |
| 25.11.2026 | Zusätzliches Review jedes Pull Requests durch ein anderes KI-Modell mit frischem Kontext | Ersetzt teilweise das fehlende Partner-Review; übernommene und verworfene Hinweise werden im PR begründet | Nur Selbst-Review |
| 04.12.2026 | Trimmen und `null`-Normalisierung für Profilfelder zusätzlich per Trigger in Postgres | Gilt auch bei Zugriffen an der App vorbei, ist per pgTAP testbar und folgt der Architekturregel „Fachregeln leben in Postgres“ | Nur in der App trimmen |
| 04.12.2026 | Bildpfade in `profiles` per Check-Constraint auf `<id>/avatar.jpg` bzw. `<id>/favorite.jpg` begrenzt | Lücke im Test-Review gefunden: ohne Constraint hätte ein Profil per API auf Dateien eines anderen Nutzers zeigen können | Freier Pfad in `profiles` |
| 04.12.2026 | Storage-Policies auf genau zwei Dateinamen (`<id>/avatar.jpg`, `<id>/favorite.jpg`) statt nur auf den eigenen Ordner | Schließt beliebige Dateien und Path-Traversal im eigenen Ordner aus; der Agent hat die Policy bei der Implementierung strenger umgesetzt als in der Spec gefordert, ich habe das bewusst übernommen | Regel nur „erster Ordner = eigene ID“ |
| 04.12.2026 | Bucket `profile-images` privat, nur `image/jpeg`, max. 5 MB, Anzeige über Signed URLs (1 h) | Die App wandelt jedes gewählte Bild vor dem Upload in JPEG um; SVG/HTML mit Skript wird vom Bucket abgelehnt (manuell belegt) | JPEG, PNG und WebP erlauben; öffentlicher Bucket |
| 04.12.2026 | Pronomen als Freitext mit drei Schnellauswahl-Buttons („er/ihm“, „sie/ihr“, „they/them“) | Einfach zu speichern und trotzdem bequem bedienbar | **Eigene Lösung über die Agenten-Vorschläge hinaus:** Agent bot nur reinen Freitext oder eine feste Auswahl an |
| 05.12.2026 | Bild-Upload über Base64 aus `expo-image-manipulator` statt `fetch()` auf die lokale Datei | `fetch()` auf die lokale URI lieferte unter Android nur 14 Byte; ohne neue Abhängigkeit gelöst | `expo-file-system` als zusätzliche Abhängigkeit |
| 05.12.2026 | QR-Token: 32 Zufallsbytes, in der Datenbank nur als SHA-256-Hash gespeichert, 30 s gültig, einmal verwendbar; die App holt alle 25 s ein neues | Ein Screenshot ist schnell wertlos, ein Datenbank-Leak verrät keine gültigen Tokens; 5 s Puffer, damit ein gerade gescannter Code nicht während des Einlösens abläuft | Statischer Code pro Person; Token im Klartext speichern |
| 05.12.2026 | Ablehnungen von `connect_via_qr` als feste Fehlerschlüssel (`token_used` usw.), die App übersetzt sie | Tests prüfen den Schlüssel statt eines Textes, Texte bleiben in der App änderbar | Deutsche Fehlertexte direkt aus der Datenbank |
| 05.12.2026 | Einlösen sperrt die Token-Zeile (`FOR UPDATE`) und zusätzlich das Personenpaar (`pg_advisory_xact_lock`) | Scannen zwei Personen denselben Code gleichzeitig, gelingt nur die erste Einlösung; scannen sich zwei Personen gleichzeitig gegenseitig, gibt es `already_connected` statt eines Deadlocks (Paar-Sperre aus dem Zweitmodell-Review übernommen). Mit pgTAP nicht parallel testbar, daher bewusst im Code gelöst | Ohne Sperre – zwei Verbindungen mit einem Token möglich; Einfügereihenfolge nach `owner_id` sortieren (Vorschlag des Reviews) – funktioniert auch, verlässt sich aber auf den Fehlerpfad `unique_violation` statt auf die normale Prüfung `already_connected` |
| 05.12.2026 | Leserecht auf `profiles` nur noch spaltenweise, `is_admin` ist auch für die eigene Person nicht lesbar | Mit Story 2 werden Profile für Verbundene lesbar; RLS filtert nur Zeilen, nicht Spalten | Eigene View für fremde Profile; `is_admin` in eigene Tabelle auslagern |
| 05.12.2026 | Kreise erst ab Story 3 sichtbar, neue Verbindungen landen in Kreis 3 („Bekannte“); Blockieren und Entfernen erst in Story 9 | Story 2 bleibt klein und chronologisch; die Tabelle `connections` hat `circle_level` schon jetzt | Kreisauswahl direkt nach dem Scan; Blockieren schon in Story 2 |
| 05.12.2026 | Die Person, die ihren Code zeigt, sieht die neue Verbindung beim Schließen des Codes (Liste lädt bei jedem Öffnen neu) | Kein Realtime nötig, keine Benachrichtigung – passt zu „healthy by design“ | Live-Benachrichtigung per Supabase Realtime |
| 05.12.2026 | `p_now` in `create_qr_token` und `connect_via_qr` gilt nur außerhalb der API (Tests, SQL-Konsole); über PostgREST (`request.method` gesetzt) gilt immer die Serverzeit | Lücke bei der Implementierung gefunden: Ein Client hätte mit einer alten Zeit einen abgelaufenen Screenshot-Code einlösen oder mit einer Zeit in der Zukunft länger gültige Codes erzeugen können. Signatur und pgTAP-Tests bleiben gleich | `p_now` ganz entfernen – dann ließen sich die Grenzfälle (12:00:29.999) nicht mehr exakt testen; `p_now` ungeprüft übernehmen (Spec-Stand bei der Freigabe) |
| 05.12.2026 | Kreis ändern per direktem `UPDATE` mit spaltenweisem Recht (`grant update (circle_level)`) und RLS auf eigene Zeilen statt einer RPC-Funktion | Die Regel steckt trotzdem vollständig in Postgres; `friend_id`, `connected_at` und `last_contact_at` bleiben gesperrt, sonst könnte man sich ohne QR-Code verbinden oder die Sortierung fälschen | RPC `set_circle(friend_id, level)` |
| 05.12.2026 | Kreisnamen in eigener Tabelle `circle_names`; keine Zeile = Standardname, Zurücksetzen = Zeile löschen; nur der Name ist änderbar | Keine Standardnamen in der Datenbank nötig; `owner_id` kann man nicht umschreiben, um anderen Namen unterzuschieben (Lücke im Test-Review gefunden). Die App speichert deshalb per Löschen/Anlegen/Ändern statt per Upsert | Drei Pflichtzeilen pro Person beim Registrieren anlegen; Upsert mit Update-Recht auf alle Spalten |
| 05.12.2026 | Sortierung „nach letztem Kontakt“ über die Spalte `last_contact_at` (Zeitstempel, kein Zähler), startet mit `connected_at`, wird ab Story 7/8 von der Datenbank gesetzt | Kriterium bleibt in Story 3, die Spalte ist schon da; die Datenbank zählt bewusst nicht, wie oft Kontakt war | Kriterium nach Story 7 verschieben; Kontakt-Zähler |
| 05.12.2026 | Test 31 aus Story 2 („kein UPDATE auf `connections`“) bewusst auf „kein UPDATE von `friend_id`“ umgestellt | Mit Story 3 ist das Ändern des eigenen Kreises erlaubt; die Änderung steht in der Spec, damit es keine stille Teständerung ist | Test unverändert lassen – wäre mit Story 3 rot |
| 05.12.2026 | Der gewählte Kreis eines Posts liegt nicht in `posts`, sondern in `post_audiences`, die nur der Autor lesen kann; Anlegen nur über `create_post`, Sichtbarkeit über `can_see_post()` | RLS filtert Zeilen, nicht Spalten: Wer einen Post sehen darf, könnte sonst `max_circle` lesen und daraus seinen Kreis beim Autor ableiten – die geheime Einsortierung wäre über einen Umweg ausgehebelt. Beim Spec-Entwurf zu Story 4 erkannt | `max_circle` als Spalte in `posts` (ursprüngliches Datenmodell); spaltenweises Leserecht – ginge nicht, weil der Autor die Spalte lesen muss, Betrachter aber nicht |
| 05.12.2026 | Posts nur über die RPC-Funktion `create_post` anlegen, kein direktes `INSERT`/`UPDATE`; die Ablaufregel steht zusätzlich als Check-Constraint (`expires_at = created_at + Dauer`) | Autor, Zeitpunkt und Ablauf setzt die Datenbank; niemand kann sich einen Post mit eigenem `created_at` oder `expires_at` weit in der Zukunft anlegen, auch nicht an der App vorbei | Direktes `INSERT` mit Trigger und spaltenweisen Rechten |
| 05.12.2026 | `can_see_post()` prüft nur für die eingeloggte Person (`auth.uid()`), ohne Parameter für eine andere Person; `p_now` wie in Story 2 nur außerhalb der API | Sonst könnte man per API abfragen, ob eine andere Person einen Post sieht, und so fremde Kreise erraten; die Lücke aus Story 2 ist von Anfang an geschlossen | `can_see_post(post_id, viewer_id, p_now)` mit frei wählbarer Betrachterin |
| 05.12.2026 | Eigene Posts löschen mit Rückfrage; `post_audiences` hat kein Löschrecht und verschwindet nur mit dem Post (Fremdschlüssel) | Passt zu „ohne Druck teilen“; ein Post ohne Kreisangabe ist für niemanden außer dem Autor sichtbar | Kein Löschen; Löschen ohne Rückfrage |
| 05.12.2026 | Posts im Tab „Start“ als vorläufige Liste, „Ausloggen“ in den Tab „Profil“ verschoben | Story 4 ist so am Handy prüfbar; Story 5 baut den richtigen Feed darauf auf | Anzeige erst mit Story 5 |
| 06.12.2026 | Feed über die RPC-Funktion `get_feed` (`security definer`, prüft selbst `can_see_post(id, p_now)` für die eingeloggte Person) statt direkter Abfrage auf `posts` | Ablauf wird mit der Serverzeit gefiltert statt mit der Geräteuhr (verschobener Review-Befund aus Story 4); mit `security invoker` hätte RLS mit der echten Zeit gefiltert und Grenzfälle mit festen Testzeitpunkten unmöglich gemacht (im Spec-Review vor der Freigabe gefunden) | Direkte Abfrage mit Filter nach Geräteuhr (Story-4-Stand); `get_feed` als `security invoker` (erster Spec-Entwurf) |
| 06.12.2026 | Letzter Besuch in eigener Tabelle `user_state` mit nur `user_id` und `feed_seen_at`, gesetzt nur über `open_feed`; ein Besuch ist jedes Öffnen des Tabs „Start“ | Keine Lesespuren: Kein Autor erfährt, wer seinen Post gesehen hat; einfache, nachvollziehbare Regel | Lesebestätigungen je Post; Besuch erst bei App-Start oder Rückkehr aus dem Hintergrund |
| 06.12.2026 | Verblassen in der letzten Stunde linear bis Deckkraft 0,4; Trennlinie mit Pfeilen nach oben | 0,4 hält den Text lesbar; die Pfeile machen klar, dass die neuen Posts über der Linie stehen (Ergebnis des Handytests) | Verblassen bis 0,35 (Vorschlag im Spec-Entwurf); Trennlinie nur mit Text |
| 06.12.2026 | MVP-Linie angepasst: über der Linie die Stories 0–5 und 9 („Freund entfernen“); Bild-Post (6), Direktnachrichten (7), Kommentare (8) und Melden (10) rutschen darunter | Nach dem tatsächlichen Stand am Abgabetag (Einzelperson, Abgabe 06.12. 23:59): lieber ein stimmiges, sauber getestetes Produkt (Verbinden, Kreise, Posts, Feed, Entfernen) als angefangene Fragmente; Zeit für Projektdokumentation und Reflexion bleibt. Folge: Fachregel 4 (Moderation) ist nicht umgesetzt | Alte Linie (nach Story 10) halten – nicht mehr erreichbar; Linie schon am 11.11. vorsorglich verschieben (damals verworfener Agenten-Vorschlag, jetzt nach dem echten Stand entschieden) |
| 06.12.2026 | Blockieren gestrichen bzw. als eigene Story 18 unter die MVP-Linie verschoben; Story 9 enthält nur noch „Freund entfernen“ | Ohne DMs und Kommentare ist der einzige Kontakt der Feed, und den trennt „Entfernen“ bereits (`can_see_post` setzt eine Verbindung voraus). Eine neue Verbindung braucht immer aktives Zeigen oder Scannen eines QR-Codes. Bewusst akzeptiertes Restrisiko: Zeigt man den eigenen Code in einer Gruppe, kann innerhalb der 30 s auch eine entfernte Person ihn scannen – sie erscheint dann sofort in der Liste und lässt sich wieder entfernen. Folge: Der Randfall „Blockierung“ in den Fachregeln 1 und 3 entfällt | **Agenten-Vorschlag verworfen:** Blockieren mit Tabelle `blocks`, eigenem Fehlerschlüssel in `connect_via_qr` und Erweiterung von `can_see_post` |
| 06.12.2026 | Freund entfernen nur über die RPC-Funktion `remove_connection`, die beide Richtungen in einem `DELETE` löscht und dieselbe Paar-Sperre wie `connect_via_qr` nimmt; kein direktes Löschrecht auf `connections` | Keine „halben“ Freundschaften, kein Deadlock bei gleichzeitigem Entfernen oder Entfernen gegen QR-Scan (Lehre aus Story 2, diesmal schon in der Spec); Test 32 aus Story 2 bleibt unverändert. Bewusst akzeptiertes Restrisiko: bereits ausgestellte Signed URLs für Profilbilder gelten bis zu 1 Stunde weiter | Direktes `DELETE` mit RLS auf eigene Zeilen (würde nur die eigene Richtung löschen) |
| 06.12.2026 | Projekt unter MIT-Lizenz mit eigenem Copyright (Björn Bernhardt); Hinweis auf das Expo-Template (MIT, 650 Industries) bleibt für das ursprüngliche Projektgerüst in `NOTICE` erhalten | Die bisherige `LICENSE` stammte unverändert aus dem Expo-Template und nannte Expo als Rechteinhaber (Hinweis des Dozenten vom 19.11.2026). MIT passt zum öffentlichen Repository und zu den Lizenzen der Abhängigkeiten (direkt: MIT, Apache-2.0; transitiv zusätzlich u. a. ISC, BSD, BlueOak, CC-BY-4.0, MPL-2.0 – alle vereinbar) und schließt die Haftung aus. Offen: Ob rein KI-generierter Code urheberrechtlich geschützt und damit wirksam lizenzierbar ist, ist rechtlich ungeklärt | Keine Open-Source-Lizenz („Alle Rechte vorbehalten“); `LICENSE` aus dem Template unverändert lassen |
| 06.12.2026 | Mikrofon-Berechtigung in der Android-App gesperrt (`blockedPermissions`), eigener Paketname `dev.exonity.usocial` | Prinzip der minimalen Rechte: Eine Bibliothek trug `RECORD_AUDIO` ein, obwohl die App kein Mikrofon nutzt (beim ersten APK-Prebuild aufgefallen) | Berechtigung stehen lassen; Standard-Paketname `com.anonymous.usocial` |
| 06.12.2026 | Ausführungsrecht auf `public.rls_auto_enable()` für `public`, `anon` und `authenticated` per Migration entzogen | Fund im Supabase Security Advisor: Die Funktion stammt nicht aus unseren Migrationen, sondern aus einer Supabase-Automatik im Cloud-Projekt, und war als `security definer` ohne Login per API aufrufbar. Die Migration ist bedingt, weil es die Funktion lokal und in der CI nicht gibt | Im Dashboard ändern – widerspricht der Regel „Schemaänderungen nur als Migration“; Fund ignorieren |
| 06.12.2026 | Übrige Advisor-Warnungen bewusst akzeptiert: eingeloggte Nutzer dürfen die eigenen `security definer`-Funktionen aufrufen (`create_qr_token`, `connect_via_qr`, `create_post`, `can_see_post`, `get_feed`, `open_feed`, `remove_connection`); `qr_tokens` hat RLS ohne Policy | Die Funktionen sind die gewollte Schnittstelle der App; jede arbeitet nur für `auth.uid()`, nutzt `effective_now` (soweit zeitabhängig) und ist mit Missbrauchsfällen per pgTAP getestet. `qr_tokens` soll für niemanden direkt lesbar sein – RLS ohne Policy plus entzogene Rechte ist genau das | Funktionen auf `security invoker` umstellen – dann bräuchten Nutzer direkte Schreibrechte auf `connections`, `posts` usw. |
