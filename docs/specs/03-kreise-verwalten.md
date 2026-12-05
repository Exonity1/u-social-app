# Story 3: Kreise verwalten

**Bezug:** Backlog-Eintrag 3 in `docs/backlog.md` · Kernfunktion aus
`docs/steckbrief.md`: drei umbenennbare Kreise, geheime Einsortierung,
neue Freunde im äußersten Kreis · Grundlage für Fachregel 1 (Sichtbarkeit,
Story 4) · betroffene Komponenten laut `docs/architektur.md`: Expo-App (Tab
„Freunde“, Freundesprofil, Kreisnamen), Postgres (`connections`,
neue Tabelle `circle_names`, RLS, spaltenweise Rechte)

## Story (Nutzerperspektive)

Als Nutzer möchte ich Freunde in die Kreise Close Friends, Friends und
Bekannte einsortieren und die Kreise umbenennen, damit ich steuern kann,
wer was sieht.

## Ein- und Ausgaben

- Kreise: fest drei Stufen, `1` = innerster Kreis, `3` = äußerster Kreis.
  Standardnamen: 1 „Close Friends“, 2 „Friends“, 3 „Bekannte“
- Einsortieren:
  - Auf dem Freundesprofil (Story 2) erscheint neu der Bereich „Dein Kreis“
    mit drei Auswahlknöpfen nebeneinander (die eigenen Kreisnamen, innerster
    Kreis links); der aktuelle Kreis ist in der Akzentfarbe markiert.
    Antippen speichert sofort, ohne eigenen „Speichern“-Button. Darunter der
    Hinweis „Nur du siehst, in welchem Kreis jemand bei dir ist.“
  - Datenbank: `update connections set circle_level = … where owner_id = ich
    and friend_id = …`; erlaubt ist nur die Spalte `circle_level` und nur in
    eigenen Zeilen (spaltenweises `grant update`, RLS-Policy)
- Kreise umbenennen:
  - Im Tab „Freunde“ ein Button „Kreise umbenennen“ -> eigene Seite mit
    Zurück-Navigation, drei Feldern „Innerster Kreis“, „Mittlerer Kreis“,
    „Äußerster Kreis“ (Platzhalter = Standardname), Hinweis „Leer lassen =
    Standardname“ und „Speichern“
  - Name wird getrimmt, 1–30 Zeichen; ein leeres Feld setzt den Kreis auf den
    Standardnamen zurück (Zeile wird gelöscht)
  - Datenbank: Tabelle `circle_names(owner_id, circle_level 1–3, name,
    primary key (owner_id, circle_level))`; nur die eigene Person darf lesen,
    anlegen, ändern und löschen. Fehlt eine Zeile, zeigt die App den
    Standardnamen
- Letzter Kontakt:
  - Neue Spalte `last_contact_at timestamptz not null` in `connections`
    (je Zeile, also je Blickrichtung). Beim Verbinden setzt `connect_via_qr`
    sie in beiden Zeilen auf `connected_at`; bestehende Zeilen werden mit
    `connected_at` befüllt
  - Nutzer können die Spalte nicht selbst ändern (nur `circle_level` ist
    änderbar). Story 7 (DMs) und Story 8 (Kommentare) setzen sie später in
    der Datenbank auf den Zeitpunkt des neuesten Kontakts
  - Bis dahin entspricht die Sortierung „neueste Verbindung oben“
- Freundesliste:
  - Sortierung nach `last_contact_at` absteigend, bei Gleichstand nach
    `connected_at` absteigend; keine Gesamtzahl, kein Filter
  - Jeder Eintrag zeigt hinter „Kennt ihr euch seit TT.MM.JJJJ“ zusätzlich
    den eigenen Kreisnamen der Person, z. B. „· Familie“ (nur die eigene
    Einsortierung)

## Akzeptanzkriterien

1. Kreis ändern (pgTAP): Gegeben Björn hat Saskia in Kreis 3 – Wenn Björn
   Saskias Kreis auf 1 setzt – Dann steht in Björns Zeile `circle_level = 1`,
   und Saskias Zeile (Saskia -> Björn) bleibt unverändert.
2. Nur eigene Zeilen (pgTAP): Björn kann die Zeile Saskia -> Björn nicht
   ändern (0 Zeilen betroffen, Wert unverändert).
3. Nur der Kreis (pgTAP): Björn kann in seiner eigenen Zeile weder
   `friend_id`, `owner_id` noch `connected_at` ändern (Berechtigungsfehler).
4. Gültige Kreise (pgTAP): `circle_level` 0 und 4 werden abgelehnt.
5. Geheime Einsortierung bleibt (pgTAP): Nach dem Ändern kann Saskia weiterhin
   nur ihre eigene Zeile lesen, nicht Björns.
6. Kreise umbenennen (pgTAP): Björn legt für Kreis 1 den Namen „Familie“ an;
   er liest ihn danach, Saskia liest keinen Kreisnamen von Björn.
7. Namensregeln (pgTAP): Name wird getrimmt; leer (auch nur Leerzeichen) und
   mehr als 30 Zeichen werden abgelehnt; Kreis 0 und 4 werden abgelehnt;
   pro Person und Kreis gibt es höchstens einen Namen.
8. Anzeige (Jest): Fehlt ein eigener Name, wird der Standardname verwendet;
   leere Eingabe in der App bedeutet „auf Standard zurücksetzen“.
9. Letzter Kontakt (pgTAP): Nach dem Verbinden ist `last_contact_at` in
   beiden Zeilen gleich `connected_at`; Björn kann `last_contact_at` seiner
   eigenen Zeile nicht ändern (Berechtigungsfehler).
10. Freundesliste: sortiert nach letztem Kontakt, zeigt den eigenen Kreisnamen
    je Person und keine Gesamtzahl (manuell).

## Randfälle

- Kreis auf den Wert setzen, den er schon hat -> keine Fehlermeldung
- Speichern ohne Netz -> Fehlermeldung, Anzeige springt auf den alten Kreis
  zurück
- Kreisname mit 30 Zeichen nach dem Trimmen -> angenommen; 31 -> abgelehnt
- Zwei Kreise mit gleichem Namen -> erlaubt (eigene Entscheidung der Person)
- Umbenennen wirkt sofort in Freundesprofil und Liste

## Missbrauchsfälle

- Als Angreifer lese ich, in welchem Kreis ich bei jemand anderem stehe ->
  nicht lesbar (pgTAP, wie Story 2)
- Als Angreifer ändere ich die fremde Zeile, um mich selbst in Kreis 1
  zu setzen -> keine Wirkung (pgTAP)
- Als Angreifer ändere ich `friend_id` meiner eigenen Zeile, um mich ohne
  QR-Code mit einer fremden Person zu verbinden -> Berechtigungsfehler (pgTAP)
- Als Angreifer verschiebe ich `connected_at` oder `last_contact_at`, um in
  fremden Listen nach oben zu rutschen oder die eigene Sortierung zu
  manipulieren -> Berechtigungsfehler (pgTAP)
- Als Angreifer lese, ändere oder lösche ich fremde Kreisnamen -> nichts
  lesbar, keine Wirkung (pgTAP)
- Als Angreifer lege ich Kreisnamen für eine andere Person an -> abgelehnt
  (pgTAP)
- Ohne Login -> kein Zugriff auf `circle_names` (pgTAP)

## Abgrenzung

- Was ein Kreis für die Sichtbarkeit von Posts bedeutet (inkl. „verliert
  sofort den Zugriff“): Story 4
- Freund entfernen und Blockieren: Story 9 (DELETE auf `connections` bleibt
  verboten)
- Mehr oder weniger als drei Kreise: nicht vorgesehen
- Freundesliste nach Kreisen filtern: nicht vorgesehen
- Aktualisieren von `last_contact_at` durch Kontakt: Story 7 und 8

## Änderungen an bestehenden Tests

- `qr_connect.test.sql` Test 31 erwartet, dass jedes UPDATE auf
  `connections` mit Berechtigungsfehler scheitert. Ab dieser Story ist das
  Ändern von `circle_level` in eigenen Zeilen erlaubt; der Test wird auf
  „UPDATE von `friend_id` scheitert mit 42501“ umgestellt (bewusste
  Spec-Änderung gegenüber Story 2).

## Offene Fragen

*(keine – letzter Kontakt, Kreisname in der Liste und Filter am 05.12.2026
entschieden)*

## Freigabe

Freigegeben von Björn Bernhardt am 05.12.2026.

Änderungen nach der Freigabe: Datum, was, warum.

- ...
