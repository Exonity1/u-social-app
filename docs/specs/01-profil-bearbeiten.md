# Story 1: Profil bearbeiten

**Bezug:** Backlog-Eintrag 1 in `docs/backlog.md` · Kernfunktion aus
`docs/steckbrief.md`: Profil (Anzeigename, Profilbild, Bio, Pronomen,
Lieblingsfoto) · betroffene Komponenten laut `docs/architektur.md`: Expo-App
(Navigation, Profil-Screen), Postgres (`profiles`), Supabase Storage

## Story (Nutzerperspektive)

Als Nutzer möchte ich Anzeigename, Bio, Pronomen, Profilbild und ein
Lieblingsfoto festlegen, damit meine Freunde wissen, wer ich bin.

## Ein- und Ausgaben

- Eingabe (Formular „Profil bearbeiten“):
  - Anzeigename: Text, Pflicht, 1–50 Zeichen nach Entfernen von Leerzeichen am Rand
  - Bio: Text, optional, höchstens 300 Zeichen (Leerzeichen am Rand werden
    entfernt; leer oder nur Leerzeichen wird als `null` gespeichert)
  - Pronomen: Freitext, optional, höchstens 30 Zeichen (Leerzeichen am Rand
    werden entfernt; leer oder nur Leerzeichen wird als `null` gespeichert).
    Drei Schnellauswahl-Buttons „er/ihm“, „sie/ihr“, „they/them“ setzen den
    jeweiligen Text in das Feld; danach ist er frei änderbar
  - Trimmen und `null` – in der App **und** in der Datenbank (Trigger auf
    `profiles`, damit die Regel auch bei Zugriffen an der App vorbei gilt):
    Bei Anzeigename, Bio und Pronomen werden Leerzeichen am Rand entfernt;
    Bio und Pronomen werden leer oder nur aus Leerzeichen zu `null`. Alle
    Längengrenzen gelten **nach** dem Trimmen.
  - Profilbild und Lieblingsfoto: je ein Bild aus der Galerie (JPEG, PNG oder
    WebP). Das Profilbild wird quadratisch zugeschnitten, das Lieblingsfoto
    nicht. Vor dem Upload wird verkleinert (längste Kante höchstens 1600 px)
    und als JPEG komprimiert. Beide Bilder lassen sich über einen Button
    „Entfernen“ wieder löschen (Datei im Storage löschen, Pfad auf `null`)
- Ausgabe:
  - Tab „Profil“ zeigt Profilbild, Anzeigename, Pronomen, Bio und darunter das
    Lieblingsfoto
  - gespeichert in `profiles` (`display_name`, `bio`, `pronouns`,
    `avatar_path`, `favorite_photo_path`) und im privaten Storage-Bucket
    `profile-images` unter `<user_id>/avatar.jpg` bzw. `<user_id>/favorite.jpg`
  - `avatar_path` ist entweder `null` oder genau `<eigene id>/avatar.jpg`,
    `favorite_photo_path` entweder `null` oder genau `<eigene id>/favorite.jpg`.
    Die App erzeugt die Pfade nur aus der eigenen ID; die Datenbank erzwingt
    die Regel zusätzlich (Check-Constraint), damit kein Profil auf fremde
    Dateien zeigen kann
  - Bilder werden über Signed URLs mit 1 Stunde Gültigkeit (`3600` s) angezeigt

## Akzeptanzkriterien

1. Navigation: Gegeben ein eingeloggter Nutzer – Wenn die App startet – Dann
   gibt es unten die Tabs „Start“ und „Profil“.
2. Speichern: Gegeben Björn ändert Anzeigename, Bio und Pronomen – Wenn er
   speichert und die App komplett neu startet – Dann zeigt der Tab „Profil“
   die neuen Werte.
3. Pronomen-Schnellauswahl: Gegeben das Pronomen-Feld enthält „he/him“ – Wenn
   Björn „sie/ihr“ antippt – Dann steht im Feld „sie/ihr“ (das Feld wird
   ersetzt, nicht ergänzt), und erst „Speichern“ übernimmt den Wert.
4. Bilder: Gegeben Björn wählt ein Profilbild und ein Lieblingsfoto aus der
   Galerie – Wenn er speichert – Dann liegen sie unter
   `profile-images/<seine id>/avatar.jpg` bzw. `favorite.jpg`, und das Profil
   zeigt sie an. Ein neues Bild ersetzt das bisherige derselben Art. Über den
   Button „Entfernen“ und anschließendes Speichern wird die jeweilige Datei
   aus dem Storage gelöscht und der Pfad in `profiles` auf `null` gesetzt.
5. Nur das eigene Profil (pgTAP): Gegeben Björn und Saskia sind registriert –
   Wenn Björn Saskias Profil oder Bilder ändern, löschen oder lesen will –
   Dann wird es verweigert bzw. es kommt nichts zurück; seine eigenen Daten
   kann er lesen, ändern und seine eigenen Bilder löschen.
6. `is_admin` (pgTAP, besteht seit Story 0): Ein Nutzer kann `is_admin` nicht
   selbst setzen.
7. Keine Zahlen: Das Profil zeigt weder Freundes- noch Postzahlen.

## Randfälle

- Anzeigename leer oder nur Leerzeichen -> Fehlermeldung in der App, nichts gespeichert
- Anzeigename mit Leerzeichen am Rand -> wird ohne diese gespeichert
- Anzeigename genau 50 Zeichen -> gespeichert; 51 Zeichen -> abgelehnt (App und Datenbank)
- Bio genau 300 Zeichen -> gespeichert; 301 -> abgelehnt (App und Datenbank)
- Pronomen genau 30 Zeichen -> gespeichert; 31 -> abgelehnt (App und Datenbank)
- Bio oder Pronomen geleert oder nur Leerzeichen -> am Rand getrimmt, in der
  Datenbank `null`, im Profil nicht angezeigt
- Noch kein Profilbild -> Platzhalter mit dem ersten Buchstaben des
  getrimmten Anzeigenamens in Großbuchstaben („saskia“ -> „S“); ist der
  getrimmte Name leer, wird „?“ angezeigt
- Noch kein Lieblingsfoto -> Bereich wird nicht angezeigt
- Upload schlägt fehl (z. B. keine Verbindung) -> Fehlermeldung; das bisherige
  Bild und die übrigen Profilwerte bleiben unverändert
- Löschen einer Datei beim „Entfernen“ schlägt fehl -> Fehlermeldung; der Pfad
  in `profiles` bleibt gesetzt und das Bild wird weiter angezeigt
- Bio mit 300 Zeichen plus Leerzeichen am Rand -> gespeichert (Grenze nach dem
  Trimmen); Pronomen entsprechend mit 30 Zeichen
- Bio oder Pronomen werden an der App vorbei (direkt per API) mit Leerzeichen
  am Rand oder nur aus Leerzeichen gespeichert -> die Datenbank speichert den
  getrimmten Wert bzw. `null` (pgTAP)
- Galerie-Berechtigung verweigert -> Hinweis, dass Bilder dann nicht gewählt
  werden können; Text-Felder bleiben nutzbar
- Bild über 5 MB nach dem Verkleinern oder anderer Dateityp als JPEG -> vom Bucket
  abgelehnt (erlaubt ist nur `image/jpeg`, die App wandelt jedes Bild in JPEG um), Fehlermeldung

## Missbrauchsfälle

- Als Angreifer lade ich eine Datei in den Ordner eines anderen Nutzers ->
  von der Storage-Policy abgelehnt (pgTAP)
- Als Angreifer lese ich das Profilbild eines anderen Nutzers über den
  Storage-Pfad -> nichts lesbar (pgTAP); Story 2 erweitert das Lesen auf
  Verbundene
- Als Angreifer lösche ich ein Bild im Ordner eines anderen Nutzers ->
  von der Storage-`DELETE`-Policy abgelehnt (pgTAP)
- Als Angreifer setze ich per API `avatar_path` oder `favorite_photo_path`
  auf die Datei eines anderen Nutzers (z. B. `<fremde id>/avatar.jpg`) oder
  auf einen beliebigen anderen Pfad -> von der Datenbank abgelehnt (pgTAP)
- Als Angreifer setze ich per API `is_admin = true` oder schreibe eine Bio
  mit 10.000 Zeichen -> von Rechtevergabe bzw. Check-Constraint abgelehnt (pgTAP)
- Als Angreifer lade ich eine HTML- oder SVG-Datei als Profilbild hoch ->
  von der Storage-API abgelehnt, weil der Bucket nur `image/jpeg` erlaubt
  (pgTAP prüft die Bucket-Konfiguration: privat, nur `image/jpeg`, höchstens
  5 MB; Upload-Versuch einer SVG mit Skript einmal manuell bei der Abnahme,
  Ergebnis im Pull Request)

## Abgrenzung

- Profile anderer Personen ansehen: erst ab Story 2 (Verbindungen); bis dahin
  sieht jede Person nur ihr eigenes Profil
- „Kennt ihr euch seit“: Story 2
- Bilder direkt mit der Kamera aufnehmen: nicht vorgesehen
- Konto löschen, E-Mail oder Passwort ändern: nicht Teil dieser Story

## Abhängigkeiten

- `expo-image-picker` (Galerie, Zuschnitt) und `expo-image-manipulator`
  (Verkleinern, Komprimieren), beide von Expo und in Expo Go enthalten,
  installiert per `npx expo install`

## Offene Fragen

*(keine – alle Punkte entschieden)*

## Freigabe

Freigegeben von Björn Bernhardt am 04.12.2026.

Änderungen nach der Freigabe: Datum, was, warum.

- 04.12.2026: Bildpfade dürfen nur auf den eigenen Ordner zeigen (App und
  Datenbank) und neuer Missbrauchsfall dazu – Lücke im Review der Tests
  gefunden (ein Profil hätte auf fremde Dateien zeigen können).
- 04.12.2026: Platzhalter ohne Profilbild präzisiert (Großbuchstabe, „?“ bei
  leerem Namen) – die Tests hatten das angenommen, die Spec sagte es nicht.
