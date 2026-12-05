# Story 4: Text-Post mit Sichtbarkeit und Ablauf

**Bezug:** Backlog-Eintrag 4 in `docs/backlog.md` · Kernfunktion aus
`docs/steckbrief.md`: „Verblassende Posts für ausgewählte Kreise“ ·
Fachregel 1 (Sichtbarkeit) und Fachregel 2 (Ablauf) aus dem Kriterien-Check ·
betroffene Komponenten laut `docs/architektur.md`: Expo-App (Tab „Start“,
Post schreiben), Postgres (`posts`, `can_see_post()`, RPC `create_post`, RLS)

## Story (Nutzerperspektive)

Als Nutzerin möchte ich einen Text-Post schreiben, der bis zu einem
gewählten Kreis sichtbar ist und nach 24 h, 72 h oder 7 Tagen verblasst,
damit ich ohne Druck teilen kann.

## Ein- und Ausgaben

- Post schreiben (neue Seite, erreichbar über „Neuer Post“ im Tab „Start“):
  - Textfeld, getrimmt 1–1000 Zeichen; die Regel prüft die Datenbank
    (`create_post`), die App zeigt vorab einen Zähler und dieselbe Grenze
  - „Sichtbar für“ mit drei Optionen in den eigenen Kreisnamen, z. B.
    „Nur Close Friends“, „Close Friends und Friends“, „Alle Kreise“
    (= `max_circle` 1, 2, 3); Standard: „Alle Kreise“
  - „Verblasst nach“ mit drei Optionen „24 Stunden“, „3 Tagen“, „7 Tagen“
    (= 24, 72, 168 h); Standard: 24 Stunden
  - Button „Posten“; danach zurück zum Start, der neue Post steht oben
- Datenbank:
  - Tabelle `posts(id, author_id, type, body, duration_hours, created_at,
    expires_at)`; `type` vorerst nur `'text'` (weitere Typen ab Story 6)
  - Der gewählte Kreis steht **nicht** in `posts`, sondern in einer eigenen
    Tabelle `post_audiences(post_id, max_circle)`, die nur der Autor lesen
    kann. Sonst könnte jede Person, die den Post sieht, `max_circle` lesen und
    daraus ableiten, in welchem Kreis sie beim Autor steht (siehe
    Missbrauchsfälle)
  - Anlegen nur über die RPC-Funktion `create_post(p_body, p_max_circle,
    p_duration_hours, p_now default now())` -> ID des neuen Posts. Sie setzt
    `author_id = auth.uid()`, `created_at = p_now`, `expires_at = created_at +
    duration_hours` und legt beide Zeilen in einem Schritt an. `p_now` gilt wie
    in Story 2 nur außerhalb der API (`effective_now`)
  - Ablehnungen als Fehlerschlüssel: `body_invalid` (leer oder zu lang nach
    dem Trimmen), `circle_invalid` (nicht 1–3), `duration_invalid` (nicht
    24/72/168); die App übersetzt sie
  - Fachregel `can_see_post(p_post_id, p_now default now())` -> boolean für
    die eingeloggte Person (`auth.uid()`, kein Parameter für eine andere
    Person): wahr, wenn sie der Autor ist, oder wenn sie mit dem Autor
    verbunden ist, beim Autor in einem Kreis `<= max_circle` steht und
    `p_now < expires_at`. `p_now` gilt nur außerhalb der API
  - Lesen von `posts` per RLS über `can_see_post(id)`
- Anzeige im Tab „Start“ (ersetzt den bisherigen Platzhalter): nicht
  abgelaufene Posts von Verbundenen und eigene, neueste oben, je Post
  Profilbild bzw. Platzhalter, Anzeigename, Text und Erstellzeit („vor 3
  Std.“, Stufen siehe unten). Der Autor sieht bei eigenen Posts zusätzlich
  „Sichtbar für …“ und „verblasst in …“; andere sehen nie, für welchen Kreis ein Post bestimmt ist.
  Abgelaufene eigene Posts zeigt erst das Archiv (Story 15). Den richtigen
  Feed (Trennlinie, Endhinweis, Verblassen) baut Story 5 darauf auf
- Zeitangaben (abgerundet auf ganze Einheiten):
  - „vor …“ (seit `created_at`): unter 1 Min. -> „gerade eben“; unter 60 Min.
    -> „vor X Min.“; unter 24 Std. -> „vor X Std.“; ab 24 Std. -> „vor 1 Tag“
    bzw. „vor X Tagen“
  - „verblasst in …“ (bis `expires_at`): unter 1 Min. (auch 0 oder schon
    vorbei) -> „verblasst in weniger als 1 Min.“; unter 60 Min. -> „verblasst
    in X Min.“; unter 24 Std. -> „verblasst in X Std.“; ab 24 Std. ->
    „verblasst in 1 Tag“ bzw. „verblasst in X Tagen“
  - Beispiele: 59 s -> „gerade eben“; 60 s -> „vor 1 Min.“; 23 h 59 min ->
    „vor 23 Std.“; 24 h -> „vor 1 Tag“; 47 h 59 min -> „vor 1 Tag“; 48 h ->
    „vor 2 Tagen“
- Der Button „Ausloggen“ zieht vom Tab „Start“ in den Tab „Profil“ (unten)
- Eigenen Post löschen: „Löschen“ an eigenen Posts, danach die Rückfrage
  „Bist du dir sicher? Der Post wird für alle entfernt.“ mit „Löschen“ und
  „Abbrechen“. Datenbank: `delete` auf `posts` nur für den Autor (RLS);
  `post_audiences` wird über den Fremdschlüssel mitgelöscht

## Akzeptanzkriterien

1. Ablauf (pgTAP): Ein Post mit 24, 72 oder 168 Stunden wird angelegt;
   `expires_at` = `created_at` + Dauer.
2. Ungültige Dauer (pgTAP): 0, 12, 48 und 169 Stunden werden mit
   `duration_invalid` abgelehnt; es entsteht kein Post.
3. Grenze (pgTAP): Ein Post von 12:00 mit 24 h ist für Verbundene um
   12:00 + 23:59:59.999 noch sichtbar und um 12:00 + 24:00:00 nicht mehr.
4. Sichtbarkeit nach Kreis (pgTAP): Björn hat Saskia in Kreis 1 und Clara in
   Kreis 3. Ein Post „bis Kreis 1“ sieht Saskia, Clara nicht; ein Post „bis
   Kreis 3“ sehen beide.
5. Keine Verbindung (pgTAP): Eine nicht verbundene Person sieht keinen Post
   von Björn, auch nicht „bis Kreis 3“.
6. Autor (pgTAP): Björn sieht seine eigenen Posts immer, auch abgelaufene.
7. Kreis nachträglich geändert (pgTAP): Verschiebt Björn Saskia von Kreis 1 in
   Kreis 3, sieht Saskia Björns Post „bis Kreis 1“ sofort nicht mehr; zurück
   in Kreis 1 sieht sie ihn wieder.
8. Richtung (pgTAP): Maßgeblich ist der Kreis, in dem die Betrachterin **beim
   Autor** steht, nicht umgekehrt (Saskia hat Björn in Kreis 1, Björn Saskia
   in Kreis 3 -> Björns Post „bis Kreis 1“ sieht Saskia nicht).
9. Text (pgTAP): Text wird getrimmt; leer, nur Leerzeichen und mehr als 1000
   Zeichen werden mit `body_invalid` abgelehnt.
10. Löschen (pgTAP): Björn löscht seinen Post; danach gibt es weder den Post
    noch seine Zeile in `post_audiences`. Saskia kann Björns Post nicht
    löschen (keine Wirkung).
11. Anzeige (Jest): Kreis- und Dauer-Optionen, Fehlertexte und „vor …“/
    „verblasst in …“ werden korrekt formatiert; die App prüft die Textlänge
    mit derselben Grenze wie die Datenbank.
12. Posten, Anzeige und Löschen (manuell): Nach „Posten“ steht der Post oben
    im Start; Verbundene sehen ihn gemäß Kreis; nach „Löschen“ und Bestätigen
    ist er bei allen verschwunden, nach „Abbrechen“ bleibt er.

## Randfälle

- Text mit genau 1000 Zeichen nach dem Trimmen -> angenommen; 1001 -> abgelehnt
- Post genau zum Ablaufzeitpunkt -> nicht mehr sichtbar (`p_now < expires_at`)
- Noch keine Posts -> kurzer Hinweis im Start
- Kein Netz beim Posten -> Fehlermeldung, der Text bleibt im Feld stehen
- Doppeltes Antippen von „Posten“ -> nur ein Post (Button während des
  Speicherns gesperrt)
- Kein Netz beim Löschen -> Fehlermeldung, der Post bleibt stehen
- Post wurde inzwischen gelöscht, während ihn jemand anderes noch in der
  Liste hat -> verschwindet beim nächsten Laden, kein Fehler

## Missbrauchsfälle

- Als Angreifer lese ich `max_circle` eines fremden Posts, um meinen Kreis
  beim Autor herauszufinden -> nicht lesbar, `post_audiences` liefert für
  Nicht-Autoren nichts (pgTAP)
- Als Angreifer lege ich per API direkt einen Post in `posts` oder
  `post_audiences` an (z. B. mit fremder `author_id`, eigenem `created_at`
  oder `expires_at` weit in der Zukunft) -> verweigert, nur `create_post`
  darf anlegen (pgTAP)
- Als Angreifer rufe ich `create_post` mit `p_now` in der Zukunft auf, damit
  mein Post länger sichtbar bleibt -> über die API gilt die Serverzeit (pgTAP)
- Als Angreifer rufe ich `can_see_post` mit alter `p_now` auf, um abgelaufene
  Posts zu sehen -> über die API gilt die Serverzeit (pgTAP)
- Als Angreifer ändere oder lösche ich einen fremden Post -> keine Wirkung
  bzw. verweigert (pgTAP)
- Als Angreifer ändere ich `expires_at` oder `created_at` meines eigenen
  Posts -> verweigert (pgTAP)
- Ohne Login -> keine Posts lesbar, `create_post` nicht aufrufbar (pgTAP)

## Abgrenzung

- Feed mit Trennlinie „Neu seit deinem letzten Besuch“, „Du bist auf dem
  neuesten Stand“ und Verblassen in der letzten Stunde: Story 5
- Bild-, Video-, Audio- und Treffen-Posts: Story 6, 12–14
- Kommentare: Story 8
- Blockierte Personen sehen keine Posts: Story 9 (erweitert `can_see_post`)
- Ausblenden nach Meldungen (`hidden_at`): Story 10
- Privates Archiv mit abgelaufenen Posts: Story 15
- Posts bearbeiten: nicht vorgesehen
- Konto löschen: nicht in dieser Story

## Offene Fragen

*(keine – Anzeige im Start, Textlänge 1000, Löschen mit Rückfrage und
eigene Tabelle für den Kreis am 05.12.2026 entschieden)*

## Freigabe

Freigegeben von Björn Bernhardt am 05.12.2026.

Änderungen nach der Freigabe: Datum, was, warum.

- ...
