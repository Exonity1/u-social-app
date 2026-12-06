# Story 5: Chronologischer Feed

**Bezug:** Backlog-Eintrag 5 in `docs/backlog.md` · Kernfunktion aus
`docs/steckbrief.md`: „Endlicher, chronologischer Feed“ · baut auf Story 4
(Posts, `can_see_post`) auf · betroffene Komponenten laut
`docs/architektur.md`: Expo-App (Tab „Start“), Postgres (`user_state`,
RPC-Funktionen `get_feed` und `open_feed`, RLS)

## Story (Nutzerperspektive)

Als Nutzer möchte ich alle Posts, die ich sehen darf, chronologisch sehen,
damit ich in kurzer Zeit auf dem neuesten Stand bin.

## Ein- und Ausgaben

- Der Tab „Start“ wird vom vorläufigen Listen-Stand aus Story 4 zum Feed:
  - Alle sichtbaren, nicht abgelaufenen Posts (eigene eingeschlossen),
    neueste oben, keine Zahlen
  - Trennlinie „Neu seit deinem letzten Besuch“ zwischen den Posts, die seit
    dem letzten Besuch neu sind, und den älteren
  - Am Ende immer der Hinweis „Du bist auf dem neuesten Stand“ (auch bei
    leerem Feed, dann zusammen mit dem Hinweis aus Story 4)
  - Posts verblassen in der letzten Stunde vor dem Ablauf (siehe unten)
- Feed laden (serverseitig, behebt den verschobenen Review-Befund 3 aus
  Story 4): RPC `get_feed(p_now default now()) returns setof public.posts`
  -> Posts mit `can_see_post(id, p_now)` und `expires_at > p_now`, neueste
  zuerst. Der Ablauf wird mit der **Serverzeit** gefiltert, nicht mit der
  Geräteuhr; `p_now` gilt nur außerhalb der API (`effective_now`)
  - Die Funktion läuft als `security definer` und prüft die Sichtbarkeit
    selbst über `can_see_post(id, p_now)` für die eingeloggte Person. Grund:
    Die RLS-Policy auf `posts` ruft `can_see_post(id)` immer mit der echten
    Zeit auf; mit `security invoker` hätte RLS fremde Posts schon nach der
    echten Zeit gefiltert, und Grenzfälle mit festen Zeitpunkten wären nicht
    testbar
  - Rückgabetyp `setof public.posts`, damit die App wie bisher den Autor
    (`author:profiles(...)`) dazuladen kann
- Letzter Besuch:
  - Tabelle `user_state(user_id, feed_seen_at)`, eine Zeile pro Person, nur
    für die Person selbst lesbar; sonst keine Rechte (kein direktes
    `INSERT`/`UPDATE`)
  - RPC `open_feed(p_now default now())` -> den bisherigen Zeitpunkt (oder
    `null` beim ersten Besuch) und setzt ihn in einem Schritt auf `p_now`.
    Auch hier gilt `p_now` nur außerhalb der API (`effective_now`), damit
    niemand ein `feed_seen_at` in der Zukunft schreiben kann
  - Ein Besuch ist jedes Öffnen des Tabs „Start“ (Fokus). Die App ruft
    `open_feed` dabei einmal auf und merkt sich den zurückgegebenen
    Zeitpunkt für die Trennlinie, solange der Tab offen ist. Wer kurz in
    einen anderen Tab und zurück wechselt, hat damit einen neuen Besuch
- Trennlinie:
  - Neu ist ein Post, wenn er von einer anderen Person ist und `created_at`
    **echt nach** dem letzten Besuch liegt (`created_at > lastSeenAt`;
    gleich = nicht neu). Eigene Posts sind nie neu
  - Die Trennlinie steht direkt unter dem **untersten neuen Post** der
    (neueste-zuerst sortierten) Liste und erscheint nur, wenn darunter noch
    mindestens ein Post folgt – egal ob eigener oder älterer
  - Keine Trennlinie: beim ersten Besuch (`null`), wenn kein Post neu ist
    oder wenn der unterste neue Post ganz unten steht
  - Beispiel: letzter Besuch 12:00; fremder Post 12:05, eigener Post 12:02,
    fremder Post 11:50 -> Trennlinie zwischen 12:05 und 12:02. Eigener Post
    12:10 ganz oben bleibt über der Linie
- Verblassen: Deckkraft 1, solange mindestens 60 Minuten bis zum Ablauf
  bleiben; in der letzten Stunde linear von 1 auf 0,4 beim Ablauf
  (Beispiele: mehr als 60 Min. und genau 60 Min. -> 1; 30 Min. -> 0,7;
  15 Min. -> 0,55; 0 Min. oder schon vorbei -> 0,4)

## Akzeptanzkriterien

1. Feed-Inhalt (pgTAP): `get_feed` liefert für Saskia genau die Posts, die sie
   sehen darf und die noch nicht abgelaufen sind, neueste zuerst; eigene
   Posts eingeschlossen, eigene abgelaufene nicht.
2. Grenze (pgTAP): Ein fremder Post, der um 12:00 abläuft, ist in `get_feed`
   um 11:59:59.999 enthalten und um 12:00 nicht mehr (feste Zeitpunkte über
   `p_now`, unabhängig vom echten Datum).
3. Serverzeit (pgTAP): Über die API (`request.method` gesetzt) ignoriert
   `get_feed` ein altes `p_now` und liefert keine abgelaufenen Posts –
   geprüft an einem eigenen und einem fremden abgelaufenen Post.
4. Letzter Besuch (pgTAP): Erster Aufruf von `open_feed` liefert `null`, der
   zweite den Zeitpunkt des ersten; danach steht in `user_state` der neue
   Zeitpunkt. Über die API wird ein künftiges `p_now` ignoriert (Serverzeit).
5. Keine Lesespuren (pgTAP): Niemand liest `user_state` einer anderen Person;
   es gibt keine Tabelle oder Spalte, aus der ein Autor erfährt, wer seinen
   Post gesehen hat; direkte Schreibzugriffe auf `user_state` sind verboten.
6. Trennlinie (Jest): Position der Trennlinie nach den Regeln oben,
   inklusive des Beispiels, eigener Posts über und unter der Linie,
   `created_at = lastSeenAt`, erstem Besuch, „alles neu“ und „nichts neu“.
7. Verblassen (Jest): Deckkraft an den Grenzen 60 Min., 30 Min., 15 Min.,
   0 Min. und nach Ablauf wie oben.
8. Anzeige (manuell): Feed mit Trennlinie, Endhinweis und verblassenden
   Posts; nach erneutem Öffnen des Tabs wandert die Trennlinie.

## Randfälle

- Leerer Feed -> Hinweis aus Story 4 plus „Du bist auf dem neuesten Stand“
- Alle Posts neu oder keiner neu -> keine Trennlinie
- Post läuft ab, während der Feed offen ist -> verschwindet beim nächsten
  Laden; bis dahin mit Deckkraft 0,4
- `open_feed` scheitert (kein Netz) -> Feed wird trotzdem geladen, ohne
  Trennlinie, mit Fehlerhinweis wie in Story 4

## Missbrauchsfälle

- Als Angreifer lese ich `feed_seen_at` anderer, um zu sehen, wann sie online
  waren -> nichts lesbar (pgTAP)
- Als Angreifer setze ich `feed_seen_at` einer anderen Person -> nicht möglich
  (kein Schreibrecht; `open_feed` ändert nur die eigene Zeile) (pgTAP)
- Als Angreifer rufe ich `open_feed` mit `p_now` in der Zukunft auf -> über
  die API gilt die Serverzeit (pgTAP)
- Als Angreifer nutze ich `get_feed`, um Posts zu sehen, die mir RLS nicht
  zeigen würde -> `get_feed` prüft selbst `can_see_post` für die eingeloggte
  Person; Ergebnis wie bei direkter Abfrage (pgTAP)
- Als Angreifer rufe ich `get_feed` mit alter `p_now` auf, um abgelaufene
  Posts zu sehen -> Serverzeit über die API (pgTAP)
- Ohne Login -> `get_feed`, `open_feed` und `user_state` verweigert (pgTAP)

## Abgrenzung

- Archiv der eigenen abgelaufenen Posts: Story 15
- Kommentare unter Posts: Story 8
- Pull-to-Refresh und Nachladen in Seiten: nicht vorgesehen (endlicher Feed)
- Live-Aktualisierung ohne Neuladen: nicht vorgesehen

## Offene Fragen

*(keine – „Besuch“ = jedes Öffnen des Tabs „Start“ und Verblassen bis 0,4
am 06.12.2026 entschieden)*

## Freigabe

Freigegeben von Björn Bernhardt am 06.12.2026.

Änderungen nach der Freigabe: Datum, was, warum.

- 06.12.2026: Die Trennlinie zeigt links und rechts vom Text je einen Pfeil
  nach oben („↑ Neu seit deinem letzten Besuch ↑“). Warum: Beim Handytest war
  ohne Pfeile nicht klar, dass die neuen Posts **über** der Linie stehen. Der
  Text selbst (und damit `FEED_DIVIDER_LABEL` in den Tests) bleibt gleich.
