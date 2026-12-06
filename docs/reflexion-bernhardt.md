# Persönliche Reflexion – KI-Einsatz bei U social

*Autor: Björn Bernhardt*

In diesem Projekt habe ich U social nach dem Ausfall meiner Teampartnerin allein umgesetzt – mit hohem KI-Anteil und zwei unterschiedlichen Modellen in klar getrennten Rollen (Claude Opus 5.5 für Specs, Implementierung und Doku-Gerüste; Gemini 4 Neon für Test-Ableitung und Reviews im frischen Kontext). Rückblickend war das Wichtigste nicht, wie schnell die Agenten Code schreiben können, sondern an welchen Stellen ihre Grenzen sichtbar wurden und wie ich mein eigenes Vorgehen daraufhin angepasst habe.

---

## 1. Konkrete Anlässe aus dem Projekt

### Anlass A – Die `p_now`-Lücke in meiner eigenen Spec (Story 2, `ed0f00e`, `8dcfee8`, Tagebuch 05.12.)

**Was passiert ist:**  
Bei der Implementierung von Story 2 (Verbinden per QR-Code) fiel auf, dass meine eigene, bereits freigegebene Spec den optionalen Zeitparameter `p_now` in `create_qr_token` und `connect_via_qr` über die normale API zuließ. Ein technisch versierter Nutzer hätte damit an der App vorbei mit einem älteren Zeitstempel abgelaufene QR-Codes (z. B. aus einem Screenshot) einlösen oder mit einer Zukunftszeit länger gültige Codes erzeugen können – im direkten Widerspruch zum Missbrauchsfall „Screenshot“ in derselben Spec.

**Ursache:**  
Beim Schreiben und Freigeben der Spec hatte ich den Fokus auf exakte Testbarkeit gelegt (Grenzfälle wie `12:00:29.999` vs. `12:00:30` deterministisch prüfen), ohne gleichzeitig die Angreifer-Perspektive auf die API-Grenze mitzudenken. Eine Testhilfe in der Funktionssignatur wurde ungeprüft Teil der öffentlichen Schnittstelle.

**Konsequenz für mein Vorgehen:**  
Ich habe die Hilfsfunktion `public.effective_now(p_now)` eingeführt, die `p_now` automatisch ignoriert, sobald ein Aufruf über PostgREST erfolgt (`request.method` gesetzt), die nachträgliche Spec-Änderung sauber dokumentiert und Gemini zwei pgTAP-Tests nachziehen lassen (`ed0f00e`). Dass diese Tests wirklich greifen, habe ich anschließend mit dem Mutanten `coalesce(p_now, now())` belegt. Ab Story 4 und Story 5 war `effective_now` von Anfang an fester Standard in Spec und Tests – diese Fehlerklasse trat danach nicht mehr auf.

---

### Anlass B – Funktionstests finden keine Sicherheits- und Parallelitätslücken (Sicherheitsanalyse, `16fbe06`, `dacc6e4`, `docs/sicherheitsanalyse.md` Kap. 5)

**Was passiert ist:**  
Im Rückblick der Sicherheitsanalyse zeigte sich ein klares Muster: Keine einzige der sieben gefundenen Sicherheits- und Parallelitätslücken wurde durch normale Funktionstests entdeckt. Weder die fehlenden Pfad-Checks bei Profilbildern (Story 1), noch `p_now` (Story 2), der mögliche Deadlock beim gegenseitigen QR-Scannen (`dacc6e4`), die umschreibbare `owner_id` in `circle_names` (Story 3), das Informationsleck über `max_circle` direkt in `posts` (Story 4, gelöst über `post_audiences`), noch die ungeschützte Supabase-Automatik `public.rls_auto_enable()` (`16fbe06`) oder die unnötige Android-Berechtigung `RECORD_AUDIO` fielen durch reguläre Funktions- oder UI-Tests auf.

**Ursache:**  
Funktionstests prüfen vor allem den Happy Path und die explizit aufgeschriebene Spec-Absicht. Sicherheits- und Parallelitätslücken entstehen dagegen meist an vergessenen Annahmen (z. B. `UPDATE` auf eine Spalte, die man im UI gar nicht anfasst), an nebenläufigen Transaktionen (pgTAP läuft in einer einzigen Transaktion) oder an fremden Cloud- und Build-Defaults, die man gar nicht selbst geschrieben hat.

**Konsequenz für mein Vorgehen:**  
„Alle Tests grün“ ist seitdem für mich nur noch eine notwendige, keine hinreichende Bedingung. Drei Maßnahmen haben sich konkret bewährt:
1. **Zwei-Modell-Strategie im frischen Kontext:** Das zweite Modell ohne Entstehungs-Kontext fand wiederholt echte Parallelitäts- und Teilfehler-Lücken (Deadlock in Story 2, Race beim Kreiswechsel und Teilfehler beim Speichern in Story 3).
2. **Missbrauchsfälle und Sicherheitsdesign direkt in der Spec:** Durch das Vorziehen der Kritik in das Spec-Review vor der Freigabe wurden später echte Fehler schon vor der ersten Codezeile abgefangen – etwa `security invoker` bei `get_feed` in Story 5 (`5c61a3f`) und die Paar-Sperre bei `remove_connection` in Story 9 (`b73c264`).
3. **Automatische Prüfwerkzeuge statt Bauchgefühl:** Supabase Security Advisor, `npm audit` und `license-checker` decken Klassen von Problemen ab, die im eigenen Code gar nicht sichtbar sind. Im nächsten Projekt lasse ich sie von Beginn an regelmäßig laufen und nicht erst vor der Abgabe.

---

### Anlass C – Scheinbare Sicherheit bei Fakten und Vorschlägen beider Modelle (`8a97f09`, `e3de8f6`, `5754778`, `d202600`)

**Was passiert ist:**  
Beide Modelle machten Fehler und formulierten sie im selben überzeugenden Ton wie korrekte Aussagen:
- **Claude Opus 5.5** verrechnete sich bei den pgTAP-Gesamtzahlen im Tagebuch (196 statt 193 bei Story 5, 217 statt 214 bei Story 9; korrigiert in `16fbe06` und `8a97f09`), übernahm veraltete Testnummern in das Gerüst der Sicherheitsanalyse und riet mir bei Story 9 fälschlich davon ab, den Steckbrief anzupassen – obwohl meine eigene Definition of Done genau das vorschreibt (`5754778`).
- **Gemini 4 Neon** übersah beim Testschreiben zu Story 4 ausgerechnet den Wächter-Test `hasnt_column('public', 'posts', 'max_circle')`, auf dem das Sicherheitsdesign beruht (`d202600`), und lieferte bei Story 9 zu einem korrekten Doppeltipp-Befund einen unwirksamen Patch-Vorschlag: Das Prüfen von `removingRef` in `confirmRemove` hätte den Doppeltipp gar nicht abgefangen, weil der Löschvorgang erst nach dem Bestätigen startet (`e3de8f6`).

**Ursache:**  
Sprachmodelle klingen bei Rechenfehlern, vergessenen Anforderungen oder halb durchdachten Fixes genauso sicher wie bei belegten Fakten. Zudem verlieren sie über lange Sitzungen oder mehrere Regeldateien hinweg einzelne Details aus dem Blick.

**Konsequenz für mein Vorgehen:**  
Ich behandle Aussagen, Zahlen, Testverweise und Review-Fixes beider Modelle konsequent als **Vorschläge**, nicht als Fakten. Zahlen und Testnummern prüfe ich direkt gegen die echte Ausgabe (`npm run db:test`, `npm run check`) oder die Quelldatei. Bei Review-Hinweisen trenne ich strikt zwischen dem Befund („Stimmt das Problem?“) und dem Lösungsvorschlag („Löst dieser Fix das Problem wirklich?“) – genau so entstand in `e3de8f6` die eigene Ref-Sperre für die offene Rückfrage statt des unwirksamen Vorschlags.

---

## 2. Grenzen und Risiken

### Verantwortung und eigenes Verstehen
Auch wenn ein großer Teil des Codes von Agenten erzeugt wurde, trage ich allein die Verantwortung für Architektur, Fachregeln, Sicherheit und jeden Merge auf `main`. Daraus folgten zwei feste Leitplanken: Erstens durften Agenten zu keinem Zeitpunkt committen, pushen oder mergen (`AGENTS.md`). Zweitens habe ich mir jede nicht-triviale Lösung erklären lassen und 53 Entscheidungen im Entscheidungsprotokoll (`docs/architektur.md`) festgehalten – darunter fünf bewusste Entscheidungen *gegen* Vorschläge des Agenten (z. B. pgTAP statt TypeScript-Mocks, GitHub-Integration statt manuellem `supabase db push`, Verzicht auf „Blockieren“ ohne DMs/Kommentare). Das größte Risiko beim KI-Einsatz bleibt aus meiner Sicht, Code zu übernehmen, den man selbst nicht mehr durchdringt – dann verliert man die Fähigkeit, Fehler im Ernstfall zu erkennen oder zu korrigieren.

### Urheberrecht und Lizenzen (`eea2b92`, `ed87fcc`)
Bei rein KI-generiertem Code ist rechtlich weiterhin nicht abschließend geklärt, ob und in welchem Umfang ein urheberrechtlicher Schutz entsteht. Meine eigene geistige Leistung sehe ich im Gesamtprojekt klar in der Spezifikation, dem Datenmodell, den Sicherheits- und Produktentscheidungen, der Testfreigabe und den Reviews. Unabhängig davon gilt für fremden Code höchste Sorgfalt: Die zunächst aus dem Expo-Template übernommene `LICENSE`-Datei blieb zu lange liegen und wurde erst nach dem Hinweis des Dozenten sauber bereinigt (`eea2b92`, `ed87fcc`) – jetzt steht das Projekt unter der MIT-Lizenz mit meinem Copyright (`LICENSE`), der Hinweis auf das Expo-Template liegt sauber in `NOTICE`, und alle 587 Produktionsabhängigkeiten wurden mit `license-checker --production` auf Vereinbarkeit geprüft. Dass selbst im Lizenz-PR erst das Zweitmodell eine zu pauschale Formulierung zu transitiven Lizenzen fand (`ed87fcc`), bestätigt das Muster aus Anlass C.

### Datenschutz, Ethik und Ressourcen
In Prompts, Tests und der Demo-Umgebung wurden ausschließlich fiktive Daten verwendet – keine echten Nutzerdaten und keine Geheimnisse (nur `.env.example` ist versioniert, der `service_role`-Key kam nie in die App). Inhaltlich war das Leitbild „healthy by design“ eine bewusste ethische Produktentscheidung: Der Verzicht auf Likes, Freundeszahlen, Lesebestätigungen und endlose Feeds zielt darauf ab, Vergleichsdruck und Sucht-Muster zu verhindern. Wie viel „gesünder“ diese App jetzt ist, kann ich nur schätzen, basierend auf meiner eigenen Erfahrung mit Social-Media-Plattformen wie Instagram. Auch beim KI-Einsatz selbst spielt Verantwortung für Ressourcen eine Rolle: Statt Agenten mit vagen Prompts wiederholt ganze Dateien neu generieren zu lassen, haben klare Specs, pfadspezifische Instructions und gezielte kleine Schritte den Tokenverbrauch in Grenzen gehalten; gemessen habe ich den Verbrauch nicht, an Nutzungsgrenzen bin ich aber nie gestoßen.

### Eigene Grenzen und Zeitmanagement
Die größte Schwäche meines Projektverlaufs lag nicht in der Technik, sondern in der zeitlichen Verteilung: Zwischen dem 09.11. und dem 04.12. entstand eine deutliche Lücke. Zwar fielen in diese Wochen der Teamausfall, eine Nachschreibklausur, eine mündliche Ergänzungsprüfung, weitere Gruppenarbeiten und die Setup-Probleme mit Docker und Firewall – ganz darauf schieben kann ich die Lücke aber nicht. Ein oder zwei kleine Stories wären in dieser Zeit realistisch möglich gewesen, statt alle Fach-Stories auf die letzten drei Tage (04.–06.12.) zu bündeln.

Die direkten Folgen waren spürbar: Das eigentlich geplante Selbst-Review am Folgetag (mit zeitlichem Abstand) fand in der Praxis jeweils am selben Tag statt und wurde nur durch das Zweitmodell-Review abgefedert; PR #1 blieb ohne Review; die `LICENSE`-Datei rutschte bis zum Abgabetag durch; und die Benutzeroberfläche wuchs eher nebenbei mit den Stories mit, statt vorab als stimmiges UI/UX-Konzept geplant zu werden. Für das nächste Projekt nehme ich mir vor, nach dem Walking Skeleton deutlich früher kleine, fertige Stories zu liefern – und Rückmeldungen sofort als eigene Aufgaben ins Backlog aufzunehmen, damit echter Puffer für Abstand beim Review, frühe Sicherheits-Checks und bewusste Gestaltung der Oberfläche bleibt.

---

## 3. Fazit

KI-Agenten haben es mir ermöglicht, U social trotz Teamausfall als sauber getestetes, dokumentiertes und abgesichertes Kernprodukt fertigzustellen. Gleichzeitig hat das Projekt sehr deutlich gezeigt, wo ihre Grenzen liegen: Sie denken nicht automatisch wie ein Angreifer, sie übersehen Parallelität und fremde System-Defaults, und sie irren sich mit derselben Überzeugungskraft, mit der sie richtige Antworten geben. Verlässliche Software entsteht deshalb nicht durch möglichst viel Automatisierung, sondern durch klare Specs, harte Tests gegen das echte Zielsystem, eine zweite unabhängige Perspektive – und die eigene Bereitschaft, jeden Vorschlag zu prüfen und notfalls zu verwerfen.
