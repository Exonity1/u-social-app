# Story 9: Freund entfernen

**Bezug:** Backlog-Eintrag 9 in `docs/backlog.md` (seit 06.12.2026 ohne
Blockieren, siehe Entscheidungsprotokoll) · Kernfunktion aus
`docs/steckbrief.md`: „Sicherheit und Moderation“ (Teil: Verbindungen lösen) ·
betroffene Komponenten laut `docs/architektur.md`: Expo-App (Freundesprofil),
Postgres (`connections`, RPC-Funktion `remove_connection`)

## Story (Nutzerperspektive)

Als Nutzer möchte ich Verbindungen leise lösen können, damit ich selbst
bestimme, wer mich sieht.

## Ein- und Ausgaben

- Freundesprofil (Story 2/3): ganz unten der Button „Freund entfernen“
  (zurückhaltend gestaltet, nicht in der Akzentfarbe)
  - Rückfrage: „<Name> entfernen?“ – „Ihr seht danach gegenseitig keine Posts
    und Profile mehr. <Name> wird nicht benachrichtigt.“ mit „Abbrechen“ und
    „Entfernen“; im Browser die Rückfrage des Browsers (Lehre aus Story 4)
  - Während des Entfernens ist der Button gesperrt, auch gegen Doppeltipp im
    selben Moment (Lehre aus Story 4 und 5)
  - Danach zurück zur Freundesliste; die Person steht dort nicht mehr
- Datenbank:
  - RPC `remove_connection(p_friend_id uuid)` -> nichts; löscht in **einem**
    Schritt beide Zeilen (eingeloggte Person -> `p_friend_id` und
    `p_friend_id` -> eingeloggte Person). Wer entfernt, bestimmt nur die
    eigene Person (`auth.uid()`), nie zwei fremde
  - Ist die Person nicht (mehr) verbunden, passiert nichts und es gibt keinen
    Fehler (z. B. wenn beide gleichzeitig entfernen)
  - Vor dem Löschen nimmt die Funktion dieselbe Paar-Sperre wie
    `connect_via_qr` (`pg_advisory_xact_lock` auf dem sortierten Paar der
    beiden IDs). So gibt es keinen Deadlock, wenn beide gleichzeitig
    entfernen, und Entfernen und ein gleichzeitiger QR-Scan desselben Paars
    laufen nacheinander statt durcheinander (Lehre aus Story 2)
  - Direktes `DELETE` auf `connections` bleibt verboten (Test 32 aus Story 2
    bleibt unverändert gültig)
  - Es wird nichts gespeichert, was die andere Person lesen könnte (keine
    Benachrichtigung, kein Protokoll)
- Folgen ohne weitere Änderungen: `can_see_post`, die Profil-Policy und die
  Storage-Policy setzen eine Verbindung voraus – nach dem Entfernen sehen sich
  beide sofort nicht mehr. Eigene Kreisnamen, Posts und der letzte Besuch
  bleiben unverändert
- Erneut verbinden ist per QR-Code möglich; die neue Verbindung startet wie
  jede neue in Kreis 3 mit neuem `connected_at` (der alte Kreis wird nicht
  wiederhergestellt)

## Akzeptanzkriterien

1. Entfernen (pgTAP): Björn und Saskia sind verbunden; Björn ruft
   `remove_connection(Saskia)` auf -> beide Zeilen (Björn -> Saskia und
   Saskia -> Björn) sind weg; andere Verbindungen von Björn und Saskia bleiben.
2. Beide Seiten (pgTAP): Dasselbe gilt, wenn Saskia entfernt.
3. Keine Sicht mehr (pgTAP): Danach sieht Saskia Björns Post „bis Kreis 3“
   nicht mehr (weder über `can_see_post` noch `get_feed`), kann Björns Profil
   nicht mehr lesen und seine Profilbilder nicht mehr laden – und umgekehrt.
4. Nicht verbunden (pgTAP): `remove_connection` für eine nicht verbundene
   Person und ein zweiter Aufruf nach dem Entfernen laufen ohne Fehler und
   ändern nichts.
5. Leise (pgTAP): Nach dem Entfernen kann Saskia keine Zeile lesen, die sich
   auf Björn bezieht (`connections`); es gibt keine weitere Tabelle, in die
   `remove_connection` schreibt.
6. Erneut verbinden (pgTAP): Nach dem Entfernen können sich beide per QR-Code
   neu verbinden; beide stehen danach in Kreis 3.
7. Entfernen in der App (manuell): Rückfrage, nach „Entfernen“ zurück zur
   Liste ohne die Person; nach „Abbrechen“ bleibt alles; bei der anderen
   Person verschwinden Eintrag, Profil und Posts beim nächsten Laden.

## Randfälle

- Beide entfernen sich gleichzeitig -> beide Aufrufe gelingen, keine
  Verbindung bleibt übrig
- Kein Netz beim Entfernen -> Fehlermeldung, das Profil bleibt offen, die
  Verbindung besteht weiter
- Die andere Person hat ihr Profil gerade offen -> beim nächsten Laden „Dieses
  Profil kannst du nicht sehen.“ (Verhalten aus Story 2)
- Bereits ausgestellte Signed URLs für Profilbilder (Gültigkeit 1 Stunde, Story
  1) funktionieren bis zu ihrem Ablauf weiter; neue Abrufe sperrt die
  Storage-Policy sofort. Bewusst akzeptiertes Restrisiko, Punkt für die
  Sicherheitsanalyse

## Missbrauchsfälle

- Als Angreifer trenne ich die Verbindung zweier anderer Personen -> nicht
  möglich, `remove_connection` kennt nur die eigene Person (pgTAP)
- Als Angreifer lösche ich per API direkt Zeilen in `connections` -> weiter
  verweigert (Test 32 aus Story 2)
- Als Angreifer rufe ich `remove_connection` ohne Login auf -> verweigert
  (pgTAP)
- Als Angreifer behalte ich nach dem Entfernen Zugriff auf Posts, Profil oder
  Bilder der anderen Person -> keine Sicht mehr (pgTAP, AK 3)

## Abgrenzung

- Blockieren: Story 18 unter der MVP-Linie (Entscheidung vom 06.12.2026)
- Bestätigung oder Rückgängig machen nach dem Entfernen: nicht vorgesehen
  (neu verbinden per QR)
- Entfernen direkt aus der Freundesliste (z. B. Wischen): nicht vorgesehen

## Offene Fragen

*(keine)*

## Freigabe

Freigegeben von Björn Bernhardt am 06.12.2026.

Änderungen nach der Freigabe: Datum, was, warum.

- ...
