# Projekttagebuch: U social

**Team:** Björn Bernhardt (bis 11.11.2026 gemeinsam mit Saskia Wengst)

Laufend führen, nicht am Ende nachschreiben -- das Tagebuch liegt im
Repository, die Historie zeigt, wann ein Eintrag entstanden ist. Es geht
nicht um jeden Prompt, sondern um die Stellen, an denen Sie etwas
entschieden haben: zwei bis drei Einträge pro Woche reichen.

Ehrlich bleiben: Ein Vorschlag des Agenten, der schiefging und den Sie
erkannt und korrigiert haben, ist ein guter Eintrag -- kein schlechter.
Bewertet wird die Begründung, nicht ob alles glatt lief.

Bewertet wird jede Person einzeln (§ 17 Abs. 1 PVO). Jeder Eintrag nennt
daher seine Autorin oder seinen Autor; beide Partner schreiben Einträge.

Architekturentscheidungen gehören zusätzlich in das Entscheidungsprotokoll
in `docs/architektur.md`; hier genügt dann ein Verweis.

---

## Woche 4

### 08.11.2026 -- Steckbrief, Backlog und Architektur mit dem Agenten

**Autor/in:** Björn Bernhardt

**Story / Commit:** Vorbereitung für Story 0, `498038d`

**An den Agenten gegeben:** Folien der Werkstatt Woche 4, die Vorlagen in
`docs/` und die Feature-Liste aus unserem vorherigen Brainstorming.
Agentenmodus mit Zugriff auf den Projektordner, Modell Claude Opus 5.5. Der
Agent hat Rückfragen gestellt (Anzahl Kreise, Login-Verfahren, Nutzernamen,
Entfernen von Freunden), die ich beantwortet habe.

**Ergebnis:** Steckbrief mit vier Fachregeln, Backlog mit 18 Stories und
MVP-Linie nach Story 10, Architekturskizze mit Datenmodell und
Entscheidungsprotokoll.

**Entscheidung:** Zwei Vorschläge des Agenten habe ich verworfen:

1. Der Agent wollte den Scope für die zwei Wochen kürzen. Wir behalten den
   vollen Scope (nur Profil-Track und Store-Verteilung fliegen raus) und
   steuern über die MVP-Linie; der große Scope steht als Risiko im
   Steckbrief.
2. Der Agent schlug vor, die Fachregeln zusätzlich als reinen
   TypeScript-Code mit Mock-Daten zu testen. Das habe ich hinterfragt: Unsere
   Regeln leben als SQL-Funktionen und RLS-Policies in Supabase, ein
   TypeScript-Test hätte nur eine Kopie geprüft, die von der echten Regel
   abweichen kann. Stattdessen testen wir mit pgTAP direkt gegen ein lokales
   Supabase (siehe Entscheidungsprotokoll in `docs/architektur.md`).

**Nächstes Mal:** Zuerst klären, wo die Logik tatsächlich läuft, bevor der
Agent Vorschläge zum Testen macht.

### 08.11.2026 -- Walking Skeleton

**Autor/in:** Björn Bernhardt

**Story / Commit:** Story 0, `498038d`

**An den Agenten gegeben:** Backlog-Eintrag Story 0, Architektur und
Instructions. Der Agent hat Code, Migration, pgTAP-Tests und die
GitHub-Actions-Pipeline geschrieben; Installationen und Tests habe ich im
Windows-Terminal selbst ausgeführt, weil der Agent keinen Internetzugang
hatte. Commits und Pushes mache ich grundsätzlich selbst (steht so auch in
`.github/copilot-instructions.md`).

**Ergebnis:** Registrierung, Login, Logout und Startscreen funktionieren im
Browser und auf meinem Android-Handy (Expo Go). Lint, Typecheck, 12
Jest-Tests und 11 pgTAP-Tests sind grün, ebenso die Pipeline, die im
GitHub-Runner ein komplettes Supabase startet.

**Entscheidung:** Übernommen, mit drei Korrekturen unterwegs:

1. `create-expo-app` wollte nicht in den bestehenden Ordner. Beim Verschieben
   per `robocopy` wurde unser `.git`-Ordner durch den des Templates
   überschrieben (Remote weg, Branch hieß `master`). Der Agent hat das an
   `git status` bemerkt; wir haben den Template-Commit als Start-Commit für
   `main` genutzt und den Remote neu eingetragen.
2. Der Typecheck schlug fehl, weil `describe`/`it` unbekannt waren. Statt
   `@types/jest` neu zu installieren, importieren die Tests aus
   `@jest/globals`, das mit Jest schon mitkommt.
3. Das Handy erreichte das lokale Supabase nicht. Schrittweise Diagnose
   (`Test-NetConnection`, `netstat`, Firewall-Regeln) ergab Block-Regeln
   für „Docker Desktop Backend“ in der Windows-Firewall, die unsere
   Erlaubnis-Regel überstimmt haben.

**Nächstes Mal:** Neue Projekte nicht in einen bestehenden Repo-Ordner
kopieren, sondern vorher prüfen, was das Template mitbringt (hier: ein
eigenes Git-Repo).

---

## Woche 5 bis 7

### 11.11.2026 -- Teamänderung: allein weiter

**Autor/in:** Björn Bernhardt

**Story / Commit:** Dokumentation, Branch `feature/dev-setup`

**An den Agenten gegeben:** Die Information, dass Saskia Wengst für das
restliche Semester ausfällt, sowie Steckbrief, Backlog und Definition of Done.
Agentenmodus mit Zugriff auf den Projektordner, Modell Claude Opus 5.5.

**Ergebnis:** Der Agent schlug vor, die MVP-Linie für eine Person nach oben zu
verschieben, und erinnerte daran, früh mit dem Dozenten zu sprechen.

**Entscheidung:** Nach Rücksprache mit dem Dozenten mache ich allein weiter.
Den Vorschlag, die MVP-Linie zu verschieben, habe ich verworfen: Der volle
Scope bleibt mein Ziel, die bestehende MVP-Linie ist das Sicherheitsnetz. Das
Partner-Review in der Definition of Done habe ich durch ein Selbst-Review mit
Checkliste ersetzt (`.github/pull_request_template.md`).

### 20.11.–25.11.2026 -- Entwicklungs-Setup neu gedacht

**Autor/in:** Björn Bernhardt

**Story / Commit:** Dokumentation und Setup, Branch `feature/dev-setup`

**An den Agenten gegeben:** Mein Wunsch, nicht bei jedem Test lokal Supabase
zu starten und mit der Windows-Firewall zu kämpfen, sondern direkt gegen die
Cloud zu entwickeln. Später die Rahmenbedingung, dass ich oft nur mit dem
Hotspot meines Handys unterwegs bin und nichts bezahlen will.

**Ergebnis:** Über mehrere Schritte ist dieses Setup entstanden: Entwickelt und
getestet wird lokal (Docker), das Handy hängt per USB-Kabel am Laptop und
erreicht über `adb reverse` direkt `localhost`. Das eine Cloud-Projekt bekommt
Migrationen nur über die GitHub-Integration beim Merge nach `main` und dient
als Demo. Die App läuft so am Handy, `npm run check` und `npm run db:test`
sind grün.

**Entscheidung:** Mehrere Vorschläge des Agenten habe ich angepasst oder
verworfen (Details im Entscheidungsprotokoll in `docs/architektur.md`):

1. Der Agent schlug zwei Cloud-Projekte vor (dev und prod). Verworfen, weil
   ich vorerst nur für die Uni entwickle und keine echten Nutzer habe.
2. Danach schlug der Agent vor, Migrationen vor dem Merge per
   `supabase db push` manuell in die Cloud zu spielen. Ich habe gefragt, warum
   wir nicht die GitHub-Integration nutzen, sodass sich die Cloud nur ändert,
   wenn Code wirklich auf `main` ist. Der Agent hat daraufhin die Vor- und
   Nachteile gegenübergestellt und seinen Vorschlag zurückgenommen: Mit der
   Integration entspricht die Cloud immer `main`, und ungeprüfte Migrationen
   können sie nicht erreichen.
3. Für das Testen am Handy vor dem Merge war Supabase Pro mit Branching eine
   Option (ca. 25 $ im Monat) – verworfen wegen der Kosten. Statt das Handy
   über WLAN anzubinden (Firewall-Regeln, am Hotspot zusätzlich ein
   „öffentliches“ Netz und wechselnde IP-Adressen) nutze ich USB mit
   `adb reverse`. Vorher habe ich mir erklären lassen, wie riskant
   USB-Debugging auf dem Alltagshandy ist; ich schalte es nur während der
   Entwicklung ein.

Unterwegs aufgefallen und behoben:

- Nach dem Wechsel auf einen neuen Laptop zeigte Git 37 geänderte Dateien. Der
  Agent hat geprüft, dass sich nur die Zeilenenden unterschieden; eine
  `.gitattributes` verhindert das jetzt.
- `npm run db:push` traf zuerst das lokale statt des Cloud-Projekts, weil die
  Supabase-CLI in Version 3 standardmäßig lokal arbeitet. Das habe ich an der
  Fehlermeldung gemerkt (der Befehl ist inzwischen wieder entfernt).
- Auf meinen Wunsch schreibt `npm run db:start` jetzt `.env.local` automatisch
  (`scripts/write-env-local.mjs`), statt die Werte von Hand zu kopieren.
- Ebenfalls auf meinen Wunsch gehört zur Selbst-Review-Checkliste jetzt ein
  Review durch ein anderes KI-Modell mit frischem Kontext.

**Nächstes Mal:** Rahmenbedingungen wie „oft unterwegs am Hotspot“ und „keine
Kosten“ gleich am Anfang nennen. Der Agent hat das Setup dreimal umgeplant,
weil diese Informationen erst nach und nach kamen.

---

## Woche 8

### 04.12.2026 -- Agenten-Setup: Bordmittel, Skills und Spec-Vorlage

**Autor/in:** Björn Bernhardt

**Story / Commit:** Setup und Dokumentation, Branch `chore/agent-setup`

**An den Agenten gegeben:** Die Kursfolien aus den Wochen 1–8 sowie den
aktuellen Stand von `.github/copilot-instructions.md`, `AGENTS.md`, `README.md`
und `docs/spec.md`, um das Repository vor der Umsetzung der Fach-Stories auf
den vollständigen Stand der Kurs-Bordmittel zu bringen und den Projektstand
gegen die Abgabe-Prüfliste zu prüfen. Agentenmodus mit Zugriff auf den
Projektordner, Modell Claude Opus 5.5; Review des Pull Requests durch ein
anderes Modell (Gemini 4 Neon in Antigravity).

**Ergebnis:** Werkzeugübergreifende `AGENTS.md` mit Einrichtungs-, Prüf- und
Grenzregeln („Nicht ohne Rückfrage“), pfadspezifische
`.github/instructions/supabase.instructions.md` für Migrationen und pgTAP-Tests,
zwei Skills unter `.github/skills/` (`/commit-message` und `/review`),
aktualisierte Definition of Done in `README.md` und
`.github/copilot-instructions.md` sowie die neue Spec-Vorlage
`docs/specs/_vorlage.md` (ersetzt `docs/spec.md`) inklusive Abschnitt
`Missbrauchsfälle`.

**Entscheidung:** Setup übernommen, damit Detailregeln für Supabase und
wiederkehrende Abläufe (Review gegen Spec, Architektur und Fehlerklassen)
gezielt geladen werden, ohne die repositoryweite `copilot-instructions.md` zu
überladen. Den Vorschlag des Agenten, die MVP-Linie im Backlog schon jetzt
vorsorglich von Story 10 auf Story 5 hochzuziehen, habe ich verworfen: Das
Backlog ist von oben nach unten priorisiert; ich arbeite Story für Story sauber
ab und passe die Linie erst beim Feature Freeze am 06.12. an, falls die Zeit
tatsächlich nicht reicht.

**Nächstes Mal:** Pfadspezifische Instructions und Review-Skill direkt nach dem
Walking Skeleton einrichten, nicht erst in Woche 8.

### 04.12.–05.12.2026 -- Story 1: Profil bearbeiten (Test-first mit zwei Modellen)

**Autor/in:** Björn Bernhardt

**Story / Commit:** Story 1, Branch `feature/story-1-profil` – Spec `9a1acd1`
und Präzisierung `c72aa23`, Abhängigkeiten `e6065be`, rote Tests `19052a6`,
Implementierung `ad93a11`, Base64-Test `281fc15`

**An den Agenten gegeben:** Zwei Modelle in getrennten Sitzungen (Woche 5:
Tests und Implementierung getrennt): Claude Opus 5.5 hat die Spec-Datei
`docs/specs/01-profil-bearbeiten.md` entworfen und später die Implementierung
geschrieben. Gemini 4 Neon (in Antigravity) hat in einer eigenen Sitzung nur
auf Basis der Spec die pgTAP- und Jest-Tests abgeleitet – und nach dem
Android-Upload-Fix auch den Unit-Test für `base64ToBytes` ergänzt.

**Ergebnis:** Tab-Navigation („Start“ und „Profil“), Profilansicht und
Bearbeitungsformular mit Anzeigename, Bio, Pronomen (Freitext +
Schnellauswahl), Profilbild (quadratisch zugeschnitten) und Lieblingsfoto inkl.
Entfernen-Funktion. Datenbank-Migration mit Trim-/Null-Trigger,
Pfad-Check-Constraints und privatem Storage-Bucket `profile-images` (nur
`image/jpeg`, 5 MB, Signed URLs 1 h). Alle 29 Jest-Tests und 48 pgTAP-Tests
sind grün; der manuelle SVG-Upload-Versuch wurde vom Bucket mit
`Mime type image/svg+xml is not supported` abgelehnt.

**Entscheidung:** Übernommen, aber mit mehreren eigenen Korrekturen und
Nachweisen entlang des gesamten Ablaufs:

1. **Test-Review vor dem roten Commit (`c72aa23`, `19052a6`):** Beim Prüfen der
   generierten Tests fielen drei Dinge auf:
   - Die Storage-Lösch-Tests wären am Supabase-Schutztrigger
     `storage.protect_objects_delete` gescheitert. Statt der Vermutung des
     Agenten zu glauben, habe ich das per SQL-Abfrage nachgewiesen und
     `storage.allow_delete_query = 'true'` gezielt vor den `DELETE`-Tests
     setzen lassen.
   - Dabei fiel eine echte Sicherheitslücke auf: `avatar_path` und
     `favorite_photo_path` hätten per API auf Dateien fremder Nutzer zeigen
     können. Das führte zu einer dokumentierten Spec-Änderung nach der Freigabe
     und eigenen Check-Constraints plus pgTAP-Tests (`23514`).
   - Stille Annahmen der Tests beim Avatar-Platzhalter (Großbuchstabe, „?“ bei
     leerem Namen) habe ich bewusst in die Spec übernommen, statt sie einfach
     stehenzulassen.
2. **Ehrliche Rot-Phase (`19052a6`):** In Jest waren 13 Tests rot; pgTAP brach
   nach 5 Tests ab, und einige Längentests waren schon vorher grün, weil die
   Check-Constraints seit Story 0 bestanden.
3. **Implementierung ohne Teständerungen (`ad93a11`):** Der Agent hat keine
   Testdatei angefasst und für die neue `ImageManipulator`-API in Expo SDK 58
   direkt in `node_modules` nachgesehen, statt veraltete APIs aus dem
   Trainingsstand zu raten (Woche 1: Cutoff Date). Bei den Storage-Policies
   ging er strenger vor als die Spec (genau die zwei Dateinamen statt nur
   eigener Ordner) – das habe ich geprüft und bewusst übernommen (siehe
   Entscheidungsprotokoll in `docs/architektur.md`).
4. **Manueller Test am Handy fand zwei Fehler trotz grüner Tests:**
   - Der Bio-Text war schwarz auf dunklem Hintergrund, weil die übergebene
     `style`-Prop in `Field` den Feldstil ersetzt statt ergänzt hatte.
   - Nach einem App-Neustart waren hochgeladene Bilder weg: Per SQL-Abfrage
     auf `storage.objects` zeigte sich, dass die Dateien nur 14 Byte groß waren
     (`fetch()` auf lokale URIs unter Android). Statt eine neue Abhängigkeit
     (`expo-file-system`) hinzuzufügen, wurde der Upload gezielt auf Base64 aus
     `expo-image-manipulator` (`base64ToBytes`) umgestellt.
5. **Test nachgezogen und mit Mutant geprüft (`281fc15`):** Den fehlenden
   Unit-Test für `base64ToBytes` hat Gemini erst nach dem Fix geschrieben. Um
   zu belegen, dass er wirklich prüft, habe ich den Mutanten `& 0x7f`
   eingebaut: Erst der JPEG-Header-Testfall (`/9j/` → `[255, 216, 255]`, Bytes
   über 127) hat den Mutanten eliminiert.

**Nächstes Mal:** Plattform-spezifische Dinge wie Uploads unter Android früh
mit einem echten Test am Gerät gegenprüfen – und bei nachträglich geschriebenen
Tests direkt mit einem Mutanten prüfen, ob sie wirklich rot werden.

### 05.12.2026 -- Story 2: Verbinden per QR-Code (Test-first mit zwei Modellen)

**Autor/in:** Björn Bernhardt

**Story / Commit:** Story 2, Branch `feature/story-2-qr` – Spec `07411ee`,
Abhängigkeiten `a0225db`, rote Tests `5b0db4c`, nachgezogener Test `ed0f00e`,
Implementierung `8dcfee8`, Review-Korrekturen im anschließenden `fix`-Commit

**An den Agenten gegeben:** Wieder zwei Modelle in getrennten Sitzungen wie bei
Story 1: Claude Opus 5.5 hat die Spec-Datei `docs/specs/02-qr-verbindung.md`
entworfen und die Implementierung geschrieben; Gemini 4 Neon (in Antigravity)
hat in einer eigenen Sitzung allein auf Basis der Spec die pgTAP- und
Jest-Tests abgeleitet sowie später den nachgezogenen Test für `effective_now`
ergänzt.

**Ergebnis:** Neuer Tab „Freunde“ mit „Mein Code“ (rotierender QR-Code), „Code
scannen“, Freundesliste mit „Kennt ihr euch seit“ (ohne Gesamtzahl) und
Freundesprofil zum Lesen. Datenbank-Migration mit `connections`, `qr_tokens`,
den RPC-Funktionen `create_qr_token` und `connect_via_qr`, spaltenweisem
Leserecht auf `profiles` und Storage-Leseregel für Verbundene. Alle 49
Jest-Tests und 87 pgTAP-Tests sind grün (davon 39 für Story 2).

**Entscheidung:** Übernommen, mit mehreren eigenen Nachschärfungen, einer
gefundenen Sicherheitslücke in der eigenen Spec und einem realen
Zwei-Geräte-Test:

1. **Spec-Arbeit (`07411ee`):** Vor der Freigabe habe ich das Datumsformat
   (`TT.MM.JJJJ`) und das genaue Token-Format (`64` Hex-Zeichen) nachgeschärft;
   die festen Fehlerschlüssel (`token_invalid`, `token_expired`, `token_used`,
   `token_own`, `already_connected`) und Kleinbuchstaben habe ich vom Agenten
   übernommen. Blockieren habe ich bewusst in Story 9 und Kreise in Story 3
   abgegrenzt. Meine Rückfrage, ob Profile an sich privat sind, führte zum
   spaltenweisen Leserecht auf `profiles`, sodass `is_admin` für niemanden
   direkt lesbar ist.
2. **Test-Review vor dem roten Commit (`5b0db4c`):** Test 6 prüfte anfangs nur,
   ob `token_hash` anders als das Token ist und wie 64 Hex-Zeichen aussieht –
   eine Implementierung mit beliebigem Zufallswert wäre grün gewesen. Ich habe
   den Test vor dem Commit auf den echten SHA-256-Vergleich umstellen lassen.
   Gleichzeitiges Scannen zweier Personen ist in pgTAP (eine Transaktion) nicht
   testbar und wurde bewusst im Code per `FOR UPDATE` gelöst.
3. **Ehrliche Rot-Phase (`5b0db4c`):** In Jest waren 19 Tests rot; pgTAP brach
   nach 2 von 37 Tests ab, weil `public.connections` noch fehlte.
4. **Sicherheitslücke in der eigenen Spec (`8dcfee8`, `ed0f00e`):** Bei der
   Implementierung fiel auf, dass `p_now` als Parameter vom Client kommt – ein
   Angreifer hätte damit per API und alter Zeit einen abgelaufenen
   Screenshot-Code einlösen oder mit einer Zukunftszeit einen länger gültigen
   Code erzeugen können. Das widersprach dem Missbrauchsfall „Screenshot“ in
   derselben Spec. Ich habe `public.effective_now` freigegeben (bei gesetztem
   `request.method` über PostgREST gilt immer `now()`), die Änderung nach der
   Freigabe in der Spec dokumentiert und Gemini die zwei fehlenden pgTAP-Tests
   nachziehen lassen. Mit dem Mutanten `coalesce(p_now, now())` statt `now()`
   habe ich belegt, dass beide Tests (34 und 35) rot werden – dasselbe Muster
   wie bei `base64ToBytes` in Story 1.
5. **Manueller Test mit zwei echten Android-Geräten im LAN:**
   - Verbinden per QR-Code funktioniert, abgelaufene Codes werden abgelehnt,
     und Änderungen an Profil oder Bildern sind beim verbundenen Gerät sofort
     sichtbar.
   - Bei zwei Geräten zeigte sich: `adb reverse` funktioniert ohne `-s` nur mit
     einem Gerät; im LAN brauchte es die lokale IP, weil Expo sonst die
     WSL-Adresse gewählt hat.
   - **Sicherheitsbeobachtung:** Im LAN-Setup waren lokales Supabase und Studio
     ohne Passwort im WLAN erreichbar – Punkt für die Sicherheitsanalyse in
     Woche 8.
6. **Kleinigkeiten:** Eine von ESLint gemeldete unnötige Hook-Abhängigkeit
   (`attempt`) wurde entfernt; der Widerspruch zwischen Backlog (30 s
   Erneuerung) und Spec (25 s Erneuerung) ist angeglichen.
7. **Zweitmodell-Review (Gemini, frischer Kontext):** Sieben Befunde, davon
   zwei Prozesshinweise (Tagebuch und Docs noch nicht committet) und ein Lob.
   Die vier Code-Befunde habe ich alle übernommen (Details und Begründungen im
   PR):
   - **Deadlock bei gegenseitigem Scannen:** Scannen sich zwei Personen
     gleichzeitig gegenseitig, fügen beide Einlösungen dieselben zwei Zeilen in
     umgekehrter Reihenfolge ein und blockieren sich. Weder die Tests noch das
     Selbst-Review hatten das gefunden. Gelöst mit einer Sperre pro
     Personenpaar (`pg_advisory_xact_lock`): Die zweite Einlösung wartet und
     bekommt sauber `already_connected`. Geminis Vorschlag (Einfügereihenfolge
     sortieren) hätte auch funktioniert, wäre aber über den Fehlerpfad
     `unique_violation` gelaufen.
   - **Kamera läuft beim Tabwechsel weiter:** Der naheliegende Weg über die
     Prop `active` von `CameraView` gilt laut `node_modules` nur für iOS;
     deshalb wird die Kamera unter Android nur gerendert, solange der Screen
     im Fokus ist (`useIsFocused`).
   - **Alter Code blitzt bei der Rückkehr auf** und **Lieblingsfoto bleibt nach
     einem Ladefehler dauerhaft ausgeblendet:** beide klein und direkt behoben.

   Fazit: Das zweite Modell hat mit dem Deadlock einen echten
   Parallelitätsfehler gefunden, den Tests in einer einzigen Transaktion
   grundsätzlich nicht zeigen können.

**Nächstes Mal:** Missbrauchsfälle schon beim Schreiben der Spec direkt gegen
jeden Parameter der Schnittstelle prüfen – insbesondere Testhilfen wie `p_now`
niemals ungeprüft über die API freigeben.

### 05.12.2026 -- Story 3: Kreise verwalten (Test-first mit zwei Modellen)

**Autor/in:** Björn Bernhardt

**Story / Commit:** Story 3, Branch `feature/story-3-kreise` – Spec `5772476`,
rote Tests `9930a9f`, Implementierung `7deeb63`, Review-Korrekturen `1a35195`

**An den Agenten gegeben:** Wie bei Story 2 mit zwei Modellen in getrennten
Sitzungen: Claude Opus 5.5 hat die Spec-Datei `docs/specs/03-kreise-verwalten.md`
entworfen und die Implementierung geschrieben; Gemini 4 Neon (in Antigravity)
hat in einer eigenen Sitzung allein auf Basis der Spec die pgTAP- und
Jest-Tests abgeleitet und später das Zweitmodell-Review durchgeführt.

**Ergebnis:** Bereich „Dein Kreis“ auf dem Freundesprofil mit direktem
Speichern, eigene Seite „Kreise umbenennen“ (Standardnamen bei leerem Feld)
und Freundesliste sortiert nach letztem Kontakt inklusive eigenem Kreisnamen je
Person (weiterhin ohne Gesamtzahl). Datenbank-Migration mit `last_contact_at`
auf `connections`, spaltenweisem Update-Recht nur für `circle_level` und neuer
Tabelle `circle_names` mit RLS und Trim-Trigger. Alle 57 Jest-Tests und 120
pgTAP-Tests sind grün (davon 33 für Story 3).

**Entscheidung:** Übernommen, mit eigenen Entscheidungen bei Spec, Test-Review
und Zweitmodell-Review:

1. **Spec-Arbeit (`5772476`):** Vor der Freigabe habe ich mir genau erklären
   lassen, wie die Einsortierung gespeichert wird (zwei Zeilen pro Freundschaft,
   jede Seite sieht nur ihre eigene) und wie die Oberfläche aussieht. Die drei
   offenen Fragen habe ich selbst entschieden: `last_contact_at` schon jetzt
   anlegen, den eigenen Kreisnamen in der Freundesliste anzeigen, keinen
   Kreis-Filter. Beim eigenen Abgleich mit `docs/architektur.md` fiel auf, dass
   Tabellenname (`circles` vs. `circle_names`) und Spalten nicht mehr passten
   und auch die Zeile zu `qr_tokens` veraltet war – beides wurde nachgezogen.
   Zusätzlich habe ich den Missbrauchsfall „fremde Kreisnamen löschen“ ergänzt.
2. **Test-Review vor dem roten Commit (`9930a9f`):** Im Review fiel auf, dass
   der Missbrauch über `UPDATE owner_id` in `circle_names` fehlte – jemand
   hätte eigene Kreisnamen einer anderen Person „zuschieben“ können. Der Test
   wurde ergänzt; daraus folgte die Entscheidung, nur `name` änderbar zu machen
   und in der App ohne Upsert (`insert`/`update`/`delete`) zu speichern. Test 31
   aus `qr_connect.test.sql` wurde wie in der Spec dokumentiert bewusst auf
   `friend_id` umgestellt (ehrlich festgehalten: er ist vor und nach der
   Implementierung grün).
3. **Ehrliche Rot-Phase (`9930a9f`):** In Jest waren 7 Tests rot; pgTAP brach
   nach 1 von 33 Tests ab, weil `public.circle_names` noch fehlte.
4. **Implementierung (`7deeb63`):** Keine Testdatei wurde verändert. Weil die
   Migration aus Story 2 bereits gemergt ist und nicht geändert werden darf,
   wurde `connect_via_qr` über eine neue Migration per `create or replace` um
   `last_contact_at` ergänzt.
5. **Handytest mit zwei Geräten im LAN:** Geprüft wurden Geheimhaltung der
   Einsortierung, Grenzen bei 30/31 Zeichen, Flugmodus und schnelles
   Umschalten – dabei trat kein Fehler auf.
6. **Zweitmodell-Review (Gemini, frischer Kontext, `1a35195`):** Das zweite
   Modell fand zwei echte Fehler, die weder die Tests noch der Handytest
   gezeigt hatten:
   - **Teilfehler beim Speichern der Kreisnamen:** Brach das Speichern nach dem
     ersten Kreis ab, blieb der bisherige Stand im State veraltet – jeder
     weitere Versuch scheiterte mit `23505` (Primary-Key-Konflikt).
   - **Wettlauf beim schnellen Umschalten:** Zwei schnelle Klicks auf
     verschiedene Kreise schickten parallele Anfragen, die sich überholen
     konnten. Lokal im LAN war das nicht sichtbar, weil die Antworten zu
     schnell kamen.

   Beide Fehler und fünf kleinere Hinweise habe ich übernommen. Befund 8
   (zusätzlicher Test für das Ändern von `circle_level` in `circle_names`) habe
   ich bewusst verworfen, weil das keine Sicherheitswirkung hätte. Damit zeigt
   sich dasselbe Muster wie beim Deadlock in Story 2: Das Zweitmodell findet
   gezielt Fehler bei Gleichzeitigkeit und Teilfehlern.
7. **Beobachtung nach dem Handytest:** Danach schlug pgTAP-Test 10 aus Story 2
   lokal fehl, weil er alle Zeilen in `connections` zählte und die Verbindungen
   vom Handytest noch in der lokalen Datenbank lagen. Nach `npm run db:reset`
   war er wieder grün; in der CI tritt das nicht auf. Die Lehre daraus: Tests
   sollten nicht von einer leeren Datenbank ausgehen.

**Nächstes Mal:** Beim manuellen Test gezielt ein langsames Netz simulieren
(z. B. über die Android-Entwickleroptionen oder Flugmodus mitten im Speichern),
weil lokale Antworten zu schnell sind, um Races zu zeigen – und pgTAP-Tests
immer auf die eigenen Testpersonen einschränken, statt ganze Tabellen zu zählen.

### 05.12.2026 -- Story 4: Text-Post mit Sichtbarkeit und Ablauf (Test-first mit zwei Modellen)

**Autor/in:** Björn Bernhardt

**Story / Commit:** Story 4, Branch `feature/story-4-text-post` – Spec `b65c93d`,
rote Tests `d202600`, Implementierung `84c882e`, Review-Korrekturen `a202c64`

**An den Agenten gegeben:** Wie bei Story 2 und 3 mit zwei Modellen in
getrennten Sitzungen: Claude Opus 5.5 hat die Spec `docs/specs/04-text-post.md`
entworfen und die Implementierung geschrieben; Gemini 4 Neon (in Antigravity)
hat in einer eigenen Sitzung allein auf Basis der Spec die pgTAP- und
Jest-Tests abgeleitet sowie das Review durchgeführt (inkl. frischem
Zweitmodell-Review nach dem Implementierungs-Commit).

**Ergebnis:** Tab „Start“ mit Liste der sichtbaren Posts, Seite „Neuer Post“
(Text bis 1000 Zeichen, „Sichtbar für“, „Verblasst nach“), eigene Posts mit
„Sichtbar für …“, „verblasst in …“ und Löschen mit Rückfrage; „Ausloggen“ ins
Profil verschoben. Migration mit `posts`, `post_audiences`, `create_post` und
`can_see_post()` – damit ist Fachregel 2 (Ablauf) vollständig und Fachregel 1
(Sichtbarkeit) bis auf Blockierung (Story 9) und Ausblenden (Story 10)
umgesetzt. 86 Jest-Tests und 163 pgTAP-Tests grün (davon 43 für Story 4).

**Entscheidung:** Übernommen, mit eigenen Entscheidungen bei Spec, Test-Review
und den Reviews vor und nach dem Commit:

1. **Spec-Arbeit (`b65c93d`):** Claude hat im Spec-Entwurf erkannt, dass eine
   Spalte `max_circle` direkt in `posts` die geheime Einsortierung aushebeln würde: Wer
   einen Post sieht, könnte daraus seinen Kreis beim Autor ableiten, weil RLS
   nur Zeilen und keine Spalten filtert. Ich habe die Auslagerung in die eigene
   Tabelle `post_audiences` (nur für den Autor lesbar) geprüft und übernommen.
   Die offenen Fragen habe ich selbst entschieden: Liste direkt im Tab „Start“
   und „Ausloggen“ dafür ins Profil verschieben, Grenze 1000 Zeichen mit dem
   Grundsatz „Regeln leben in Postgres“, sowie Löschen mit Rückfrage. Vor der
   Freigabe habe ich eindeutige Zeitstufen für „vor …“ und „verblasst in …“
   verlangt, damit die Jest-Tests keine stillen Annahmen treffen, und die
   Entscheidung ins Entscheidungsprotokoll übernehmen lassen.
2. **Test-Review vor dem roten Commit (`d202600`):** Beim Prüfen der
   Gemini-Tests durch Claude fehlte ausgerechnet der Test, auf dem das
   Sicherheitsdesign beruht: `hasnt_column('public', 'posts', 'max_circle')`.
   Zusätzlich wurde ergänzt, dass `post_audiences` nicht direkt gelöscht werden
   kann. Positiv: Gemini hat die Lehre aus Test 10 (Story 3) direkt umgesetzt
   und zählt in allen pgTAP-Tests nur noch die eigenen Testdaten.
3. **Ehrliche Rot-Phase (`d202600`):** In Jest waren 28 Tests rot; pgTAP brach
   nach 3 von 43 Tests ab, weil `public.posts` noch fehlte. Der Wächter-Test
   `hasnt_column` war dabei schon vor der Implementierung grün (ohne Tabelle
   gibt es auch keine Spalte) und schlägt erst an, falls `max_circle` später
   irrtümlich in `posts` eingebaut wird.
4. **Implementierung (`84c882e`):** Keine Testdatei wurde verändert. Die
   Ablaufregel steht doppelt in Postgres – in `create_post` und zusätzlich als
   Check-Constraint (`posts_expires_at_matches`). `can_see_post` prüft nur für
   die eingeloggte Person (`auth.uid()`), damit niemand fremde Kreise erraten
   kann. `effective_now` aus Story 2 wurde direkt wiederverwendet, sodass die
   `p_now`-Lücke von Anfang an geschlossen war.
5. **Review vor dem Commit (Gemini):** Noch vor dem Commit fanden sich drei
   Randfälle in der App: paralleles Löschen mehrerer Posts überschrieb
   `deletingId`, ein erfolgreich gelöschter Post blieb bei anschließendem
   Ladefehler im State stehen, und ein schneller Doppeltipp auf „Posten“ im
   selben Frame konnte vor dem Re-Render doppelt senden (ohne diesen Fix wäre
   der Doppeltipp-Randfall aus der Spec nur halb erfüllt gewesen). Alle drei
   wurden direkt vor `84c882e` behoben. Den Client-Filter über die Geräteuhr
   bei `expires_at` habe ich bewusst gelassen und im Code dokumentiert.
6. **Handytest mit zwei Geräten im LAN:** Geprüft wurden Sichtbarkeit für
   Kreis 1 und Kreis 3, nachträglicher Kreiswechsel, Löschen mit „Abbrechen“
   und Bestätigen sowie die Textgrenzen – alles lief einwandfrei.
7. **Zweitmodell-Review im frischen Kontext (Gemini, `a202c64`):** Diesmal
   gab es keinen Befund mehr zu Logik, Sicherheit, Gleichzeitigkeit oder
   Teilfehlern. Gefunden wurden drei Praxis-Lücken: Die Lösch-Rückfrage fehlte
   im Browser (`Alert.alert` greift im Web nicht), bei einem Ladefehler fehlte
   ein „Erneut versuchen“-Button, und App und Postgres zählten Emojis
   unterschiedlich (UTF-16 `.length` vs. Unicode-Codepoints in `char_length()`
   – genau der Fall, der in Story 3 als Testidee aufkam). Alle drei Punkte habe
   ich übernommen, die Geräteuhr-Frage bewusst auf Story 5/15 verschoben. Die
   Fehlerklassen aus Story 2 und 3 waren diesmal schon vor dem Review
   abgefangen – die Lehren haben gewirkt.

**Nächstes Mal:** Bei jeder neuen Tabellenspalte sofort prüfen, wer die Zeile
sehen darf und ob die Spalte etwas verrät, das diese Personen nicht wissen
dürfen (RLS schützt nur Zeilen). Längenregeln zwischen App und Datenbank immer
einheitlich nach Unicode-Zeichen statt `.length` zählen – und wenn Web als
Testweg im README steht, neue Interaktionen auch kurz im Browser prüfen.

### 06.12.2026 -- Story 5: Chronologischer Feed (Test-first mit zwei Modellen)

**Autor/in:** Björn Bernhardt

**Story / Commit:** Story 5, Branch `feature/story-5-feed` – Spec `5c61a3f`,
rote Tests `d8719b6`, Implementierung `7a8a803`, Review-Korrekturen `a08ed52`

**An den Agenten gegeben:** Wie bei Story 2 bis 4 mit zwei Modellen in
getrennten Sitzungen: Claude Opus 5.5 hat die Spec `docs/specs/05-feed.md`
entworfen und die Implementierung geschrieben; Gemini 4 Neon (in Antigravity)
hat in einer eigenen Sitzung vor der Freigabe die Spec geprüft, allein auf Basis
der freigegebenen Spec die pgTAP- und Jest-Tests abgeleitet und vor dem Commit
ein Code-Review durchgeführt.

**Ergebnis:** Tab „Start“ als endlicher Feed: neueste Posts oben, Trennlinie
„↑ Neu seit deinem letzten Besuch ↑“, Verblassen in der letzten Stunde,
Endhinweis „Du bist auf dem neuesten Stand“. Migration mit `user_state`,
`get_feed` und `open_feed`. 102 Jest-Tests und 193 pgTAP-Tests grün
(davon 15 bzw. 30 für Story 5).

**Entscheidung:** Übernommen, mit eigenen Entscheidungen bei Spec, Test-Review,
Review vor dem Commit und dem manuellen Handytest:

1. **Spec-Arbeit (`5c61a3f`):** Die beiden offenen Fragen habe ich selbst
   entschieden: Ein „Besuch“ ist jedes Öffnen des Tabs „Start“ (Fokus), und
   Posts verblassen in der letzten Stunde bis Deckkraft `0,4` statt der
   vorgeschlagenen `0,35`. Im Spec-Review vor der Freigabe (Gemini) fiel ein
   echter Konstruktionsfehler auf: Im Entwurf war `get_feed` als
   `security invoker` geplant. Die RLS-Policy auf `posts` hätte fremde Posts
   dann aber schon über `can_see_post(id)` mit der echten Zeit gefiltert,
   sodass die Grenztests mit festen Zeitpunkten in der CI sofort rot geworden
   wären. Gelöst wurde das über `security definer` mit expliziter Prüfung über
   `can_see_post(id, p_now)`. Weitere Ergebnisse des Spec-Reviews:
   `effective_now` auch für `open_feed`, eine eindeutige Trennlinien-Regel mit
   Beispiel inklusive `created_at = lastSeenAt` sowie der feste Rückgabetyp
   `setof public.posts`. Damit wurde zum ersten Mal ein echter Fehler bereits in
   der Spec abgefangen statt erst im Code.
2. **Test-Review vor dem roten Commit (`d8719b6`):** Gemini hat AK 3 bewusst
   auch an einem eigenen abgelaufenen Post geprüft – nur so wird getestet, ob
   `get_feed` selbst die Serverzeit nutzt, weil bei fremden abgelaufenen Posts
   bereits `can_see_post` blockt. Beim Test-Review durch Claude fiel auf, dass
   Test 6 die Reihenfolge über `array_agg` prüfte, die SQL ohne explizite
   Sortierung nicht garantiert; Gemini hat den Test daraufhin auf
   `WITH ORDINALITY` umgestellt.
3. **Ehrliche Rot-Phase (`d8719b6`):** In Jest waren 15 Tests rot; pgTAP brach
   nach 3 von 30 Tests ab, weil `public.user_state` noch fehlte.
4. **Implementierung (`7a8a803`):** Keine Testdatei wurde verändert. Der aus
   Story 4 verschobene Befund (Ablauf-Filter über die Geräteuhr statt
   Serverzeit) ist damit erledigt.
5. **Review vor dem Commit (Gemini):** Noch vor `7a8a803` fanden sich drei
   Punkte in `HomeScreen`: „Erneut versuchen“ nach einem Offline-Start holte
   den gescheiterten `open_feed`-Aufruf nicht nach; die Trennlinie sprang beim
   Tabwechsel kurz auf der alten Liste, weil `open_feed` und das Laden der Posts
   nacheinander liefen (jetzt laufen sie parallel und werden gemeinsam in den
   State übernommen); und die Abstände über und unter der Trennlinie waren
   asymmetrisch. Alle drei wurden vor dem Commit behoben.
6. **Handytest mit zwei Geräten im LAN:** Dabei fiel ein Bedienproblem auf, das
   weder Spec noch Tests erfasst hatten: Ohne Richtungshinweis war unklar, ob
   die neuen Posts über oder unter der Trennlinie stehen. Die Lösung sind
   Pfeile nach oben („↑ Neu seit deinem letzten Besuch ↑“), dokumentiert als
   Spec-Änderung nach der Freigabe. Das Verblassen in der letzten Stunde wurde
   per SQL-Update in Supabase Studio gezielt überprüft.
7. **Zweitmodell-Review im frischen Kontext (Gemini, `a08ed52`):** Gemini
   fand erneut einen Doppeltipp-Fall, diesmal an „Erneut versuchen“: Zwei
   parallele `open_feed`-Aufrufe hätten den gemerkten Zeitpunkt überschrieben
   und die Trennlinie gelöscht – behoben mit einer Ref-Sperre wie bei „Posten“
   in Story 4. Dazu eine Sackgasse: Bei einem Ladefehler mit bereits geladenen
   Posts gab es keinen „Erneut versuchen“-Button, und der einzige Ausweg (ein
   Tabwechsel) hätte einen neuen Besuch erzeugt. Außerdem fehlte ein
   Tie-Breaker in der Sortierung der App. Alle drei habe ich übernommen.
   Verworfen habe ich, die Deckkraft nach Serverzeit statt Geräteuhr zu
   berechnen: Das ist rein optisch, welche Posts sichtbar sind, entscheidet die
   Serverzeit in `get_feed`.

**Nächstes Mal:** Bei Datenbankfunktionen, die mit RLS zusammenspielen, schon
in der Spec ausdrücklich festlegen, mit wessen Rechten (`security invoker` vs.
`security definer`) und mit welcher Zeit gefiltert wird – sonst fällt der
Fehler erst in der CI auf. Und wenn die Bedeutung einer UI-Markierung von ihrer
Position abhängt (über oder unter einer Trennlinie), das direkt in der Spec mit
beschreiben. Außerdem bekommt jeder Button, der eine Anfrage auslöst, von Anfang
an eine Sperre gegen Doppeltipp – der Fall ist in Story 4 und 5 jeweils erst im
Review aufgefallen.

### 06.12.2026 -- MVP-Linie angepasst und Story 9: Freund entfernen

**Autor/in:** Björn Bernhardt

**Story / Commit:** Branch `feature/story-9-freund-entfernen` – MVP-Linie
`2c99f69`, Spec `b73c264`, rote Tests `63e77fb`, Implementierung `2a92429`,
Review-Korrekturen `e3de8f6`

**An den Agenten gegeben:** Wie bei Story 2 bis 5 mit zwei Modellen in
getrennten Sitzungen: Zuerst mit Claude Opus 5.5 die MVP-Linie neu bewertet und
die Spec `docs/specs/09-freund-entfernen.md` entworfen; Gemini 4 Neon (in
Antigravity) hat in einer eigenen Sitzung vor der Freigabe die Spec geprüft,
allein auf Basis der freigegebenen Spec die 21 pgTAP-Tests abgeleitet und vor
dem Commit ein Code-Review durchgeführt. Die Implementierung kam von Claude.

**Ergebnis:** MVP-Linie in `docs/backlog.md` und `docs/architektur.md`
angepasst (Stories 0–5 und 9 über der Linie; Stories 6, 7, 8, 10 sowie
Blockieren als neue Story 18 darunter). Button „Freund entfernen“ auf dem
Freundesprofil mit Rückfrage (mobil und im Browser) und Doppeltipp-Sperre;
Migration mit `public.remove_connection(uuid)` (beidseitiges Löschen mit
Paar-Sperre, leise ohne Benachrichtigung). 102 Jest-Tests und 214 pgTAP-Tests
grün (davon 21 neue pgTAP-Tests für Story 9).

**Entscheidung:** Übernommen, mit zwei bewussten Produktentscheidungen zur
MVP-Linie und gegen einen Agenten-Vorschlag:

1. **MVP-Linie angepasst (`2c99f69`):** Am Abgabetag habe ich den Umfang nach
   dem tatsächlichen Stand als Einzelperson neu geschnitten: Story 9 („Freund
   entfernen“) rückt über die Linie, die Stories 6 (Bild-Post), 7 (DMs), 8
   (Kommentare) und 10 (Melden) rutschen darunter. Begründung: Im
   Bewertungsraster zählt ein stimmiges, sauber getestetes Produkt mehr als ein
   großer Umfang mit halbfertigen Fragmenten, und es bleibt genug Zeit für
   Projektdokumentation, Sicherheitsanalyse und Reflexion. Ehrliche Folge:
   Fachregel 4 (Moderation) ist nicht umgesetzt. Bewusster Unterschied zum
   11.11.: Damals hatte ich den Agenten-Vorschlag verworfen, die Linie
   vorsorglich zu verschieben; heute verschiebe ich sie auf Basis realer Fakten
   statt auf Verdacht.
2. **Blockieren gestrichen – Entscheidung gegen den Agenten (`2c99f69`):**
   Claude hatte vorgeschlagen, Blockieren mit eigener Tabelle `blocks`, eigenem
   Fehlerschlüssel in `connect_via_qr` und einer Erweiterung von `can_see_post`
   umzusetzen. Ich habe diesen Vorschlag verworfen und Blockieren als eigene
   Story 18 unter die MVP-Linie verschoben. Begründung: Ohne DMs und Kommentare
   ist der Feed der einzige Kontaktkanal, und den trennt „Freund entfernen“
   bereits vollständig (`can_see_post`, Profil- und Storage-Policy setzen eine
   Verbindung voraus). Eine neue Verbindung erfordert ohnehin aktives Zeigen
   oder Scannen eines QR-Codes. Das verbleibende Restrisiko (eine entfernte
   Person scannt in einer Gruppe den kurz sichtbaren QR-Code) ist bewusst
   akzeptiert und dokumentiert. Folge für den Steckbrief: Der Randfall
   „Blockierung“ in den Fachregeln 1 (Sichtbarkeit) und 3 (QR-Verbindung)
   entfällt; das steht jetzt im Abschnitt „Änderungen“ des Steckbriefs und wird
   in der Projektdokumentation erklärt.
3. **Spec-Arbeit (`b73c264`):** Die Lehren aus Story 4 und 5 sind direkt in den
   Spec-Entwurf eingeflossen (Rückfrage auch im Browser, Doppeltipp-Sperre per
   Ref). Im Spec-Review vor der Freigabe (Gemini) kamen zwei Punkte dazu: die
   Paar-Sperre (`pg_advisory_xact_lock`) gegen Deadlocks bei gleichzeitigem
   Entfernen oder Entfernen gegen QR-Scan – damit kam die Lehre aus Story 2
   diesmal schon in der Spec an statt erst im Code-Review – sowie der Hinweis
   auf das Restrisiko bereits ausgestellter Signed URLs (bis zu 1 h gültig)
   für die Sicherheitsanalyse.
4. **Test-Review und Rot-Phase (`63e77fb`):** Bewusst nur pgTAP-Tests (21
   Stück), weil es in der App keine neue reine Rechen- oder Formatierlogik
   gibt. Test 2 prüft vor dem Entfernen als Sanity-Check, dass Post, Profil und
   Profilbild tatsächlich sichtbar waren; Test 32 aus Story 2 sichert weiter
   unverändert ab, dass direktes `DELETE` auf `connections` verboten bleibt.
   Ehrliche Rot-Phase: pgTAP brach direkt ab, weil `remove_connection` noch
   fehlte; Jest blieb unverändert grün.
5. **Implementierung (`2a92429`) und Review vor dem Commit (Gemini):** Die
   Testdatei blieb unverändert. Im Review vor dem Commit fanden sich zwei
   kleine UI-Randfälle in `FriendProfileScreen`: Die Kreis-Knöpfe waren während
   des Entfernens noch aktiv, und ein alter `removeError` blieb beim erneuten
   Öffnen des Profils stehen. Beides wurde noch vor `2a92429` behoben. Den
   umgekehrten Fall (Entfernen, während gerade ein Kreis gespeichert wird) habe
   ich bewusst nicht gesperrt, weil das Löschen in jedem Fall gewinnt.
6. **Handytest mit zwei Geräten im LAN:** Geprüft wurden Rückfrage mit
   „Abbrechen“ (Verbindung bleibt) und „Entfernen“ (Person verschwindet sofort
   aus der Liste), Verschwinden von Eintrag, Profil und Posts auf dem zweiten
   Gerät beim nächsten Laden sowie erneutes Verbinden per QR-Code in Kreis 3 –
   alles lief einwandfrei.
7. **Zweitmodell-Review im frischen Kontext (Gemini, `e3de8f6`):**
   - **Steckbrief nicht aktuell:** Gemini wies darauf hin, dass der Steckbrief
     noch „Blockierung“ und „Moderation“ führte. Claude hatte mir vorher
     geraten, den Steckbrief als Stand aus Woche 4 nicht anzufassen – das
     widersprach aber meiner eigenen DoD (Punkt 6: Steckbrief aktuell halten).
     Übernommen: Der Steckbrief hat jetzt einen datierten Eintrag unter
     „Änderungen“ mit den Folgen für den Kriterien-Check; der ursprüngliche
     Text bleibt stehen.
   - **Navigation nach dem Entfernen:** Nach einer langsamen Anfrage wurde
     auch dann zurücknavigiert, wenn man den Screen schon verlassen hatte, und
     ohne Verlauf (Browser-Reload) blieb der Button hängen. Übernommen.
   - **Zweite Rückfrage bei Doppeltipp:** Der Befund stimmte, der
     vorgeschlagene Fix (Abfrage von `removingRef` in `confirmRemove`) hätte
     aber nicht gereicht, weil das Entfernen erst nach der Bestätigung startet
     und die Ref beim Doppeltipp noch `false` ist. Stattdessen sperrt eine
     eigene Ref, solange die Rückfrage offen ist.
   - **Verworfen:** `now()` statt festem `p_now` im Test-Setup – kein Test
     hängt von einem festen Zeitpunkt ab, und `now()` ist in der Transaktion
     konstant; eine Teständerung hätte nichts verbessert.

**Nächstes Mal:** Den Umfang an echten Fakten neu bewerten statt vorsorglich zu
kürzen – und wenn gekürzt wird, konsequent nach dem Produktprinzip schneiden
und nicht nach Aufwand. Außerdem vor jedem Feature fragen, ob es im aktuellen
Produkt überhaupt eine Funktion erfüllt: Blockieren wäre ohne DMs und
Kommentare reiner Aufwand ohne echten Nutzen gewesen.

### 06.12.2026 -- Nachtrag: Rückmeldung des Dozenten vom 19.11.2026 und Umgang damit

**Autor/in:** Björn Bernhardt

**Story / Commit:** keine Story – betrifft u. a. `a547a1e` (`.mailmap`),
PR #2–#9, `eea2b92` und `ed87fcc` (Lizenz)

**Anlass:** Am 19.11.2026 gab Prof. Günther eine Zwischenrückmeldung zum
damaligen Stand (`main` / `48ce22e`, ausdrücklich noch keine Bewertung).
Positiv hervorgehoben hat er Steckbrief und Backlog aus Nutzersicht, das
Entscheidungsprotokoll, die Entscheidung gegen den Agenten-Vorschlag (pgTAP
statt TypeScript-Mocks) sowie das Walking Skeleton mit Regeln in der Datenbank
und Tests in der CI. Gleichzeitig gab es fünf konkrete Hinweise zum Stand und
zur Arbeitsweise. Dieser Nachtrag entsteht erst heute (bewusst mit heutigem
Datum statt rückdatiert), weil ich die Rückmeldung damals zwar gelesen und
schrittweise abgearbeitet, aber erst beim Abschluss-Abgleich gemerkt habe, dass
sie noch nicht geschlossen im Tagebuch dokumentiert war.

**Ergebnis:** Was aus den fünf Hinweisen geworden ist:

1. **Weiterarbeiten (seit 09.11. kein Commit, nur Story 0, keine Fachregeln):**
   Entwicklungs-Setup ab 25.11. (`5699afc`, gemergt mit PR #2 am 04.12.),
   Agenten-Setup (PR #3, 04.12.) und anschließend die Stories 1–5 sowie 9
   (PRs #4–#9, 04.–06.12.). Die Fachregeln 1–3 sind in Postgres umgesetzt und
   mit pgTAP in der CI abgesichert (Regel 2 vollständig, Regel 1 und 3 ohne
   die Randfälle „Blockierung“ bzw. „ausgeblendet“, siehe Eintrag zu Story 9);
   die MVP-Linie wurde am 06.12. auf den realen Stand angepasst.
2. **Eigene Regeln einhalten (PR #1 ohne Review):** Ab PR #2 hat jeder PR ein
   Selbst-Review nach Checkliste, ein Zweitmodell-Review (Gemini) mit
   begründeten Entscheidungen (Übernehmen/Verwerfen) und einen dokumentierten
   Review-Kommentar. PR #1 bleibt ehrlich ohne Review – das lässt sich
   nachträglich nicht heilen.
3. **Tagebuch laufend führen:** Ein zusammenfassender Eintrag zu den Wochen 5–7
   am 25.11., ab dem 04.12. dann ein eigener Eintrag pro Story und
   Grundsatzentscheidung.
4. **Git-Kennung:** `.mailmap` ordnet den Git-Autorennamen `Exonity` sauber
   Björn Bernhardt zu (`a547a1e`, 04.12.).
5. **`LICENSE` aus dem Expo-Template:** Blieb bis zum 06.12. liegen; jetzt steht
   die MIT-Lizenz mit eigenem Copyright in `LICENSE` und der Expo-Hinweis in
   `NOTICE` (`eea2b92`, `ed87fcc`). Beim Zweitmodell-Review fiel dabei noch
   eine zu pauschale Aussage über die Lizenzen der Abhängigkeiten auf und wurde
   korrigiert.

**Entscheidung:** Die fünf Punkte habe ich nicht alle sofort am 19.11.
erledigt, sondern in zwei Phasen: Nach dem Teamausfall und den lokalen
Setup-Hürden habe ich zuerst das Entwicklungs- und Agenten-Setup stabilisiert
(25.11. bis 04.12.), bevor die eigentlichen Stories in schneller Folge mit
festem Test-first- und Review-Ablauf entstanden sind. Die Regeln zu Reviews,
`.mailmap` und laufendem Tagebuch habe ich direkt ab PR #2 konsequent
eingehalten. Die `LICENSE`-Datei dagegen habe ich als Kleinigkeit eingestuft
und aus dem Blick verloren – sie fiel mir erst heute beim Abgleich mit dem
Bewertungsraster wieder auf und wurde dann sauber nachgezogen.

**Nächstes Mal:** Rückmeldungen sofort als eigene Aufgaben ins Backlog
übernehmen, damit Kleinigkeiten wie die Lizenz nicht bis zum Abgabetag liegen
bleiben. Und nach dem Walking Skeleton früher kleine, fertige Stories liefern,
statt zu lange am Setup zu bauen und die Story-Arbeit am Ende zu bündeln.

### 06.12.2026 -- Sicherheitsanalyse und Prüfungen (ohne Story)

**Autor/in:** Björn Bernhardt

**Story / Commit:** keine Story, Branch `chore/sicherheit` – Sicherheitsanalyse
`docs/sicherheitsanalyse.md`, Migration `20261206140000_revoke_rls_auto_enable.sql`

**An den Agenten gegeben:** Claude Opus 5.5 hat die Prüfwerkzeuge (`npm audit`,
`license-checker`, Supabase Security Advisor) ausgewertet und das Gerüst für
`docs/sicherheitsanalyse.md` angelegt (Überschriften, Tabellen mit Bedrohungen,
Maßnahmen und Belegen, gefundene Lücken, Prüfergebnisse und Restrisiken). Die
inhaltlichen Texte – Ziel und Umfang, Angreifer, Einordnungen, Priorisierung
der Restrisiken und offene Punkte – habe ich selbst ausgearbeitet (mit
Unterstützung beim Ausformulieren).

**Ergebnis:**
- `docs/sicherheitsanalyse.md` mit 14 Bedrohungen, jeweils mit konkreter
  Maßnahme im Produkt und Beleg (pgTAP-Test, Migration oder Konfiguration).
- `npm audit --omit=dev`: ursprünglich 8 Meldungen (1 kritisch, 1 hoch, 5
  mittel, 1 niedrig), nach `npm audit fix` (ohne `--force`) noch 3 mittlere
  (`minimatch` in `@expo/fingerprint`) – alle ausschließlich in Build- und
  Entwicklungswerkzeugen, keine im App-Code.
- `license-checker --production`: 587 Pakete, alle freizügig und mit MIT
  vereinbar.
- **Supabase Security Advisor:** ein echter Fund – `public.rls_auto_enable()`
  stammte nicht aus eigenen Migrationen, sondern aus einer Supabase-Automatik
  in der Cloud, und war als `security definer` ohne Login per API aufrufbar.
  Per bedingter Migration `20261206140000_revoke_rls_auto_enable.sql` behoben.
- **Android-Berechtigungen:** Die beim APK-Prebuild aufgefallene
  Mikrofon-Berechtigung (`RECORD_AUDIO`) wurde in `app.json` über
  `blockedPermissions` gesperrt.

**Entscheidung:**
1. **`npm audit fix --force` bewusst nicht ausgeführt:** Das hätte Expo auf
   SDK 52 zurückgestuft. Die verbleibenden mittleren Meldungen liegen nur in
   Build-/Testwerkzeugen und sind als Restrisiko akzeptiert.
2. **`rls_auto_enable` per Migration statt im Dashboard behoben:** Konsequent
   nach der Regel „Schemaänderungen nur als Migration“; bedingt über
   `to_regprocedure(...) is not null`, weil die Funktion lokal und in der CI
   nicht existiert.
3. **Übrige Advisor-Warnungen bewusst akzeptiert:** Die eigenen
   `security definer`-RPCs sind die gewollte App-Schnittstelle, jede arbeitet
   nur für `auth.uid()` und ist mit Missbrauchsfällen per pgTAP getestet.
   `qr_tokens` hat absichtlich RLS ohne Policy, damit niemand die Tabelle
   direkt lesen kann.
4. **Fehlschluss erkannt:** Nach `npm audit fix` lud die App zunächst nicht
   mehr; die Ursache wurde vorschnell dem Update zugeschrieben und zurückgesetzt.
   Tatsächlich war noch `REACT_NATIVE_PACKAGER_HOSTNAME` aus dem WLAN-Test
   gesetzt, sodass das Handy die falsche Adresse lud. Nach der Korrektur lief
   die App auch mit dem Update einwandfrei – Lehre: Ursache sauber prüfen,
   bevor man ein Update verwirft.
5. **Fehler des Agenten korrigiert:** Im Gerüst der Sicherheitsanalyse standen
   veraltete Testnummern für `posts.test.sql` (29 statt 30, 36/37 statt 38/39),
   weil später zwei Tests ergänzt worden waren – beim Gegenlesen gefunden und
   korrigiert. Außerdem hatte sich bei Claude ein Rechenfehler bei den
   pgTAP-Gesamtzahlen im Tagebuch eingeschlichen (196 statt 193 bei Story 5,
   217 statt 214 bei Story 9), der auffiel, als `npm run db:test` 214 Tests
   meldete, und ebenfalls korrigiert wurde.

**Nächstes Mal:** Automatische Prüfwerkzeuge (Supabase Security Advisor,
`npm audit`) früh und regelmäßig laufen lassen statt erst am Abgabetag – der
Fund `rls_auto_enable` wäre womöglich schon deutlich früher aufgefallen. Und Zahlen
sowie Testverweise, die ein Agent nennt, immer direkt gegen die Quelle
(Testausgabe bzw. Testdatei) prüfen.
