# Projektdokumentation: U social

*Autor: Björn Bernhardt (alle Abschnitte)*

## 1. Überblick und Ergebnis

*Autor: Björn Bernhardt*

U social ist eine mobile Social-Media-App für echte Freundeskreise, gestaltet
nach dem Prinzip „healthy by design“ (siehe `docs/steckbrief.md`). Anders als
klassische Netzwerke verzichtet sie bewusst auf Likes, Follower- oder
Freundeszahlen, Lesebestätigungen, öffentliche Reichweite und endlose Feeds.
Stattdessen verbindet man sich nur beim echten Treffen per rotierendem QR-Code,
sortiert Freunde geheim in drei Kreise ein und teilt zeitlich begrenzte Posts,
die nach 24 Stunden, 72 Stunden oder 7 Tagen verblassen.

Zum Abgabestand am 06.12.2026 ist der Kernablauf der Anwendung vollständig
umgesetzt und über der angepassten MVP-Linie abgeschlossen:

- **Story 0 (Walking Skeleton):** Registrierung, Login, Logout, automatischer
  Profil-Trigger und durchgängige CI.
- **Story 1 (Profil bearbeiten):** Anzeigename, Bio, Pronomen (Freitext mit
  Schnellauswahl), Profilbild und Lieblingsfoto über privaten Storage.
- **Story 2 (Verbinden per QR-Code):** rotierender, einmalig verwendbarer
  QR-Code (30 s gültig, Erneuerung alle 25 s), Freundesliste und
  Freundesprofil.
- **Story 3 (Kreise verwalten):** geheime Einsortierung in drei umbenennbare
  Kreise, Freundesliste nach letztem Kontakt sortiert.
- **Story 4 (Text-Post mit Sichtbarkeit und Ablauf):** Text-Posts bis 1000
  Zeichen, Sichtbarkeit bis zu einem gewählten Kreis, Ablauf nach 24/72/168 h
  und Löschen mit Rückfrage.
- **Story 5 (Chronologischer Feed):** endlicher Feed aller sichtbaren, nicht
  abgelaufenen Posts mit Trennlinie „Neu seit deinem letzten Besuch“ und
  optischem Verblassen in der letzten Stunde.
- **Story 9 (Freund entfernen):** leises, beidseitiges Lösen einer Verbindung
  mit sofortigem Entzug von Profil-, Bild- und Post-Zugriff.

Die Entwicklung lief über **12 Pull Requests** – elf fachliche und technische
sowie dieser abschließende Doku-PR (PR #12) – alle als Merge-Commit auf
`main`, ohne Squash; ab PR #2 jeweils mit Selbst-Review nach Checkliste und
Zweitmodell-Review. Die Fachregeln und UI-Logik sind durch **214 pgTAP-Tests**
in 7 Testdateien und **102 Jest-Tests** in 6 Testdateien abgesichert; beide
Suites laufen lokal sowie bei jedem Pull Request und jedem Push auf `main` in
GitHub Actions.
Einrichtung, Start und Prüfbefehle sind im `README.md` dokumentiert
(`npm run db:start`, `npm run dev:usb`, `npm run check`, `npm run db:test`).

## 2. Projektverlauf (Woche 4–8)

*Autor: Björn Bernhardt*

Der zeitliche Verlauf des Projekts lässt sich über die Git-Historie und das
Projekttagebuch (`docs/tagebuch.md`) in drei Phasen gliedern:

- **Start in Woche 4 (08./09.11.2026):** Erstellung von Steckbrief, Architektur
  und Backlog sowie Umsetzung des Walking Skeleton (Story 0, PR #1, damals noch
  ohne Review gemergt).
- **Unterbrechung, Teamausfall und Setup-Umstellung (11.11.–04.12.2026):** Am
  11.11. fiel meine Teampartnerin Saskia Wengst für das restliche Semester aus;
  nach Rücksprache mit dem Dozenten führte ich das Projekt allein fort. Am
  19.11. gab Prof. Günther fünf konkrete Hinweise zum damaligen Stand (u. a.
  Weiterarbeit nach dem Skeleton, Einhalten der eigenen Review-Regeln,
  laufendes Tagebuch, Git-Kennung und `LICENSE`-Datei; vollständig dokumentiert
  im Tagebuch-Nachtrag vom 06.12., Commit `1a6e0b6`). Zwischen dem 20. und
  25.11. entstand das neue Entwicklungs-Setup mit lokalem Supabase per Docker,
  Handy-Anbindung per USB (`adb reverse`) und Cloud-Migrationen ausschließlich
  über `main` (`5699afc`, gemergt mit PR #2 am 04.12.).
- **Gebündelte Umsetzung und Abschluss (04.–06.12.2026):** Am 04.12. wurden das
  Agenten-Setup (Instructions, Skills, Spec-Vorlage, PR #3) und `.mailmap`
  (`a547a1e`) fertiggestellt. Danach folgten in geschlossenen, durchgängig
  getesteten und reviewten Iterationen die Stories 1–5 sowie – nach Anpassung
  der MVP-Linie (`2c99f69`) – Story 9 (PRs #4–#9), die Lizenzbereinigung
  (PR #10) sowie die
  Sicherheitsanalyse inklusive Härtung (PR #11) und abschließend diese
  Projektdokumentation mit Reflexion (PR #12).

Die Verteilung der Commits auf `main` macht die späte Bündelung deutlich:
08.11.: 2, 09.11.: 2, 25.11.: 1, 04.12.: 11, 05.12.: 25 und 06.12.: 21 Commits
(Stand Merge von PR #11, vor dem Doku-PR #12).

**Ehrliche Einordnung der Lücke (09.11.–04.12.):** In diesem Semester lagen
parallel zum Modul eine Nachschreibklausur, eine mündliche Ergänzungsprüfung
sowie weitere Gruppenarbeiten, die zusammen mit dem Teamausfall und den
Setup-Problemen sehr viel Zeit gebunden haben. Ganz unschuldig bin ich an der
Länge der Lücke dennoch nicht: Ein oder zwei kleinere Stories hätte ich
zwischen dem 09.11. und dem 04.12. trotzdem noch unterbringen können, statt die
gesamte Story-Arbeit auf die letzten drei Tage zu bündeln. Positiv war immerhin,
dass das saubere Setup ab dem 04.12. eine sehr hohe und trotzdem kontrollierte
Geschwindigkeit mit konsequentem Test-first- und Review-Ablauf ermöglicht hat.

## 3. Scope: geplant und umgesetzt

*Autor: Björn Bernhardt*

Nach dem Ausfall meiner Teampartnerin habe ich die ursprüngliche MVP-Linie
bewusst erst am 06.12. anhand des realen Fortschritts angepasst (`2c99f69`,
Steckbrief-Änderung vom 06.12.). Entscheidend war das Prinzip, lieber ein
stimmiges, vollständig getestetes Kernprodukt ohne halbe Funktionen abzugeben
als unfertige Fragmente anzufangen. Deshalb rückte „Freund entfernen“ (Story 9)
über die MVP-Linie, während Medien-Posts, Direktnachrichten, Kommentare, Melden
und Admin-Seite darunter wanderten. „Blockieren“ wurde bewusst als eigene
Story 18 herausgelöst und unter die Linie verschoben: Ohne Direktnachrichten
und Kommentare ist der Feed der einzige Kontaktkanal, und den trennt „Freund
entfernen“ bereits vollständig.

| Kernfunktion (Steckbrief) | Stand | Story |
| --- | --- | --- |
| Verbinden beim echten Treffen (rotierender QR-Code) | umgesetzt | 2 |
| Drei Kreise, geheime Einsortierung | umgesetzt | 3 |
| Verblassende Posts für ausgewählte Kreise | Text-Posts umgesetzt; Bild, Video, Audio, Treffen nicht | 4 (6, 12–14 offen) |
| Endlicher, chronologischer Feed mit Trennlinie | umgesetzt | 5 |
| Kommentare öffentlich oder als DM | nicht umgesetzt | 8 |
| Direktnachrichten | nicht umgesetzt | 7 |
| Blockieren, Melden, Moderation, Admin-Seite | Freund entfernen umgesetzt; Rest nicht | 9 (10, 11, 18 offen) |
| Privates Archiv | nicht umgesetzt | 15 |

**Folgen für die Fachregeln im Steckbrief:**
- **Fachregel 2 (Ablauf 24/72/168 h):** vollständig umgesetzt und per pgTAP
  inklusive Grenzwerten getestet.
- **Fachregel 1 (Sichtbarkeit):** vollständig für Kreis-Zugehörigkeit,
  Verbindung, eigenen Post und Ablauf umgesetzt; die Randfälle „Blockierung“
  und „ausgeblendet“ entfallen mit den verschobenen Stories 18 und 10.
- **Fachregel 3 (QR-Verbindung):** vollständig umgesetzt (30 s Gültigkeit,
  Einmaligkeit, keine Selbst- oder Doppelverbindung); der Randfall
  „Blockierung“ entfällt mit Story 18.
- **Fachregel 4 (Moderation):** nicht umgesetzt (Stories 10 und 11 unter der
  MVP-Linie).

**Weitere Abweichungen von der ursprünglichen Planung:** Das Repository liegt
nach Absprache mit dem Dozenten auf GitHub (mit GitHub Actions statt GitLab
CI). Die installierbare APK (Story 17) liegt unter der MVP-Linie und ist zum
Abgabezeitpunkt noch nicht gebaut.

## 4. Architektur

*Autor: Björn Bernhardt*

Die vollständige Architekturskizze, das Datenmodell und das
Entscheidungsprotokoll stehen in `docs/architektur.md`. Kernentscheidung ist
ein **bewusst dünner Client ohne eigenes Backend**: Die Expo-App (React Native,
TypeScript, Expo Router) kommuniziert über `supabase-js` direkt mit Supabase
(Postgres 17, Auth, Storage). Alle Fach- und Zugriffsregeln liegen als
SQL-Funktionen, RLS-Policies, Check-Constraints und Trigger in Postgres und
sind als Migrationen unter `supabase/migrations/` versioniert. Dadurch gelten
sie auch für Zugriffe an der App vorbei (direkt gegen PostgREST oder Storage)
und werden genau dort getestet, wo sie laufen.

Während der Umsetzung wurde das ursprüngliche Datenmodell aus Woche 4 an
mehreren Stellen gezielt und begründet weiterentwickelt:

- **`post_audiences` statt `max_circle` in `posts` (Story 4, Spec `b65c93d`, Migration `84c882e`):**
  Da RLS nur Zeilen und keine Spalten filtert, hätte eine Spalte `max_circle`
  in `posts` jedem berechtigten Betrachter verraten, in welchem Kreis er beim
  Autor steht. Die Auslagerung in eine nur für den Autor lesbare Tabelle
  schützt die geheime Einsortierung konsequent.
- **`circle_names` und `last_contact_at` (Story 3, Spec `5772476`, Migration `7deeb63`):** Eigene
  Kreisnamen liegen getrennt mit eingeschränktem Update-Recht (nur `name`
  änderbar); `last_contact_at` ermöglicht die Sortierung nach letztem Kontakt
  ohne Zähler.
- **`user_state` und `get_feed` als `security definer` (Story 5, Spec `5c61a3f`, Migration `7a8a803`):**
  Der letzte Feed-Besuch (`feed_seen_at`) liegt getrennt von `profiles`, damit
  niemand Lesespuren anderer sehen kann. `get_feed` filtert Sichtbarkeit und
  Ablauf in der Datenbank mit der Serverzeit; als `security definer` prüft es
  die Sichtbarkeit selbst für die eingeloggte Person, weil RLS sonst mit der
  echten Zeit filtern würde und Grenzfälle mit festen Zeitpunkten nicht
  testbar wären.
- **`effective_now` (Story 2, `8dcfee8`, Test `ed0f00e`):** Zeitabhängige Funktionen nehmen
  einen Parameter `p_now` für exakte Grenzwerttests entgegen, ignorieren ihn
  aber automatisch bei Aufrufen über PostgREST (`request.method` gesetzt),
  sodass kein Client die Serverzeit manipulieren kann.

Alle Architekturentscheidungen sind im Entscheidungsprotokoll in
`docs/architektur.md` festgehalten – insgesamt **53 Einträge**, davon **5
ausdrücklich als verworfene Agenten-Vorschläge**.

## 5. Fachregeln und Teststrategie

*Autor: Björn Bernhardt*

Um die Nichtdeterministik der KI-Agenten einzufangen und die Fachregeln hart
abzusichern, wurde ab Story 1 jede Story strikt **test-first** und mit **zwei
Modellen in getrennten Sitzungen** umgesetzt:

1. **Freigegebene Spec** (`docs/specs/<Nr>-<kurzname>.md`) inklusive
   Akzeptanzkriterien, Randfällen und Missbrauchsfällen.
2. **Rote Tests** durch Gemini 4 Neon allein auf Basis der Spec (ohne
   Implementierung), geprüft und als eigener **roter Commit** gesichert.
3. **Implementierung** durch Claude Opus 5.5 gegen die roten Tests, ohne
   Testdateien zu verändern (`npm run check` und `npm run db:test` grün).
4. **Manueller Handytest** (teils mit zwei Geräten), anschließendes
   **Zweitmodell-Review** im frischen Kontext, Nachbesserungen, Doku-Update und
   **Merge-Commit** (kein Squash, damit der rote Commit in der Historie
   sichtbar bleibt).

Fachregeln werden ausschließlich mit **pgTAP** gegen eine echte lokale
Postgres-/Supabase-Instanz geprüft (214 Tests), reine UI- und Formatierlogik
mit **Jest** (102 Tests). Explizit abgedeckte Grenzfälle sind u. a. die
QR-Ablaufgrenze (`12:00:29.999` vs. `12:00:30`), die Post-Ablaufgrenze
(`23:59:59.999` vs. `24:00`), nachträgliche Kreiswechsel, die Asymmetrie
gerichteter Verbindungen sowie das Ignorieren von `p_now` über die API.
Nachgezogene Tests wurden gezielt mit **Mutanten** geprüft (u. a.
`base64ToBytes` in Story 1, Commit `281fc15`, und `coalesce(p_now, now())` in
Story 2).

Eine bewusste Grenze dieser Teststrategie liegt bei **Gleichzeitigkeit**:
Parallele Transaktionen (z. B. gleichzeitiges gegenseitiges QR-Scannen) lassen
sich in pgTAP nicht direkt simulieren. Diese Fälle wurden daher über
Code-Reviews identifiziert und direkt in SQL über `FOR UPDATE` und
Paar-Sperren (`pg_advisory_xact_lock`) gelöst (`dacc6e4`, `2a92429`).

## 6. Sicherheit

*Autor: Björn Bernhardt*

Die vollständige Sicherheitsanalyse mit schützenswerten Daten,
Angreiferprofilen, 14 Bedrohungen samt Belegen, Prüfergebnissen und
akzeptierten Restrisiken liegt in `docs/sicherheitsanalyse.md`. Zentrales
Ergebnis ist, dass alle sieben während des Projekts gefundenen
Sicherheits- und Parallelitätslücken nicht durch normale Funktionstests
auffielen, sondern erst durch Spec-Entwurf, Test-Reviews, Zweitmodell-Reviews,
den Supabase Security Advisor und den APK-Prebuild. Zwei späte Funde aus der
Abschlussanalyse wurden direkt im Code behoben: die öffentlich aufrufbare
Supabase-Automatik `public.rls_auto_enable()` wurde per Migration entzogen
(`16fbe06`, `e043e86`), und die unnötige Android-Berechtigung `RECORD_AUDIO`
wurde in `app.json` explizit über `blockedPermissions` gesperrt.

## 7. Lizenzen und Urheberrecht

*Autor: Björn Bernhardt*

Das Projekt steht unter der **MIT-Lizenz** mit meinem Copyright (`LICENSE`,
© 2026 Björn Bernhardt; PR #10, Commits `eea2b92` und `ed87fcc`). Da Saskia
Wengst keine Beiträge zum Repository geleistet hat, bin ich alleiniger
Rechteinhaber. Auf Hinweis des Dozenten vom
19.11. wurde die ursprünglich aus dem Expo-Template übernommene Lizenzdatei
bereinigt und der Hinweis auf das zugrundeliegende Expo-Template sauber in
`NOTICE` abgelegt. Eine automatische Prüfung mit `license-checker --production`
ergab **587 Produktionsabhängigkeiten**, die sämtlich unter freizügigen, mit
MIT vereinbaren Lizenzen stehen (Details in `docs/sicherheitsanalyse.md`).

Bei KI-generiertem Code ist rechtlich weiterhin nicht abschließend geklärt, in
welchem Umfang rein generierter Code urheberrechtlich geschützt ist. Für mich
bleibt dennoch klar: Spezifikation, Architekturentscheidungen, Testfreigabe,
Reviews und damit die volle Verantwortung für das Ergebnis liegen eindeutig bei
mir – genau deshalb ist eine klare, transparente MIT-Lizenz inklusive sauberer
Drittanbieter-Hinweise (`NOTICE`) der richtige Rahmen.

## 8. Arbeitsweise mit KI-Agenten

*Autor: Björn Bernhardt*

Die Zusammenarbeit mit KI-Agenten war über klare Rollen, dauerhafte
Projektregeln (`AGENTS.md`, `.github/copilot-instructions.md`,
`.github/instructions/supabase.instructions.md`) und wiederkehrende Skills
(`/commit-message`, `/review`) strukturiert. **Claude Opus 5.5** übernahm
Spec-Entwürfe, Implementierungen und Doku-Gerüste; **Gemini 4 Neon** (in
Antigravity) erstellte in getrennten Sitzungen die Tests allein aus der Spec
und führte die Zweitmodell-Reviews im frischen Kontext durch. Commits, Pushes
und Merges lagen ausnahmslos bei mir.

Besonders wertvoll für die Qualität war, Vorschläge der Agenten nicht pauschal
zu übernehmen, sondern gezielt zu hinterfragen, zu verwerfen oder durch das
jeweils andere Modell prüfen zu lassen (vollständige Belege mit Commit-Bezug im
Projekttagebuch `docs/tagebuch.md`):

- **Bewusste Entscheidungen gegen den Agenten:**
  - *pgTAP statt TypeScript-Mocks (08.11., `498038d`):* Der Agent schlug vor,
    Fachregeln zusätzlich als TypeScript-Code mit Mocks zu testen. Verworfen,
    weil so nur eine Kopie geprüft worden wäre statt der echten Postgres-Regeln.
  - *GitHub-Integration statt manuellem `supabase db push` (25.11., `5699afc`):*
    Der Agent wollte Migrationen vor dem Merge manuell in die Cloud spielen.
    Auf meine Rückfrage hin wurde der Ansatz verworfen, sodass die Demo-Cloud
    immer exakt dem geprüften Stand auf `main` entspricht.
  - *Weitere verworfene Vorschläge:* vorsorgliches Verschieben der MVP-Linie
    (11.11.), zwei Cloud-Projekte für dev/prod (20.11.) sowie das Umsetzen von
    Blockieren trotz fehlender DMs/Kommentare (06.12., `2c99f69`).
- **Erkannte Fehlgriffe und Korrekturen unterwegs:**
  - *`p_now`-Sicherheitslücke (Story 2, 05.12., `8dcfee8`, Test `ed0f00e`):* Beim
    Implementieren fiel auf, dass meine eigene freigegebene Spec `p_now` auch
    über die API zugelassen hätte – damit hätten Clients abgelaufene QR-Codes
    einlösen können. Gelöst über `effective_now` und zusätzlichen roten Test.
  - *Unwirksamer Review-Fix & falscher Doku-Rat (Story 9, 06.12., `e3de8f6`,
    `5754778`):* Im Zweitmodell-Review war der Befund zum Doppeltipp korrekt,
    der vorgeschlagene Fix (Prüfung von `removingRef` in `confirmRemove`) hätte
    das Problem aber nicht gelöst und wurde durch eine eigene Ref für die
    offene Rückfrage ersetzt. Im selben PR korrigierte ich Claudes Rat, den
    Steckbrief nicht anzupassen, weil das meiner eigenen DoD widersprach.
  - *Weitere Funde aus dem Tagebuch:* 14-Byte-Upload unter Android (Story 1,
    `ad93a11`), `security invoker` bei `get_feed` (Story 5, Spec `5c61a3f`),
    falsche Testnummern und pgTAP-Summen von Claude (06.12.; Testnummern vor
    `16fbe06` in der Sicherheitsanalyse korrigiert, Summen im Tagebuch in
    `8a97f09`).
- **Wirkung des Zwei-Modell-Prinzips:** Das jeweils andere Modell deckte
  mehrfach echte Lücken auf, die im Entstehungskontext übersehen wurden –
  darunter der mögliche Deadlock beim gegenseitigen QR-Scannen (Story 2,
  `dacc6e4`), fehlende Absicherung von `owner_id` in `circle_names` sowie
  Teilfehler/Race beim Kreiswechsel (Story 3, `9930a9f`, `1a35195`) und der
  fehlende Wächter-Test `hasnt_column('public', 'posts', 'max_circle')`
  (Story 4, `d202600`).

## 9. Grenzen und offene Punkte

*Autor: Björn Bernhardt*

Transparent benannte Schwächen und Abweichungen im Prozess:

- **Selbst-Review am selben Tag statt am Folgetag:** Im Entscheidungsprotokoll
  vom 20.11. war vorgesehen, das Selbst-Review erst am Folgetag mit zeitlichem
  Abstand durchzuführen. Durch den engen Zeitplan ab dem 04.12. fanden die
  Selbst-Reviews faktisch am selben Tag statt (wie auch in den PRs vermerkt)
  und wurden stattdessen durch das Zweitmodell-Review im frischen Kontext
  abgefedert.
- **PR #1 ohne Review** und **späte Bündelung der Stories (04.–06.12.):** Beide
  Punkte lassen sich rückwirkend nicht glätten und bleiben offen dokumentiert.
- **Offener Funktionsumfang:** Die Stories 6–8 und 10–18 (insbesondere
  Bild-/Medien-Posts, Direktnachrichten, Kommentare, Melden/Moderation,
  Blockieren, Archiv und Onboarding) liegen unter der MVP-Linie.

**Nächste Schritte nach der Abgabe:** Als Erstes stehen der lokale APK-Build
und ein echter Nutzertest mit ein paar Freunden gegen das Cloud-Supabase an, um
weitere Praxis-Bugs zu finden. Danach soll das Produkt schrittweise entlang der
offenen Stories weitergebaut werden – mit deutlich stärkerem Fokus auf
**UI und UX**. Im bisherigen Verlauf ist die Oberfläche eher organisch mit den
Stories mitgewachsen, statt vorab gezielt zu planen, wie die App visuell
überzeugend aussieht und sich im Alltag möglichst rund bedienen lässt.

---

**Anlagen und weiterführende Dokumente:**
- Projekttagebuch (Anlage): `docs/tagebuch.md`
- Persönliche Reflexion: `docs/reflexion-bernhardt.md`
- Steckbrief, Architektur, Backlog, Sicherheitsanalyse: `docs/steckbrief.md`,
  `docs/architektur.md`, `docs/backlog.md`, `docs/sicherheitsanalyse.md`
