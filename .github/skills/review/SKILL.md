---
name: review
description: "Prüft den Diff eines Story-Branches gegen Spec-Datei, Architektur, Instructions und Definition of Done und gibt eine Befundliste aus. Nur auf Anforderung, ändert nichts."
argument-hint: "Branch und ggf. Spec-Datei, z. B. feature/story-2-qr docs/specs/02-qr-verbindung.md"
disable-model-invocation: true
---
Du reviewst einen Story-Branch. Ändere keinen Code und keine Datei.

1. Änderungen ermitteln: `git diff main...<Branch>` und `git log main..<Branch> --oneline`.
   Jede geänderte Datei vollständig lesen, nicht nur die geänderten Zeilen.
2. Maßstab lesen: die angegebene Spec-Datei, `docs/architektur.md`,
   `.github/copilot-instructions.md`, die Definition of Done im `README.md`
   und – bei Änderungen unter `supabase/` – `.github/instructions/supabase.instructions.md`.
   Branch ohne Spec-Datei (`chore/<name>`): Die Punkte 3.1 und 3.2 entfallen.
   Prüfe stattdessen, ob Doku, Instructions, `AGENTS.md`, Skills und DoD
   zueinander und zum Repository passen (Befehle, Pfade, Regeln) und ob eine
   Regel einer anderen widerspricht.
3. Prüfen, in dieser Reihenfolge:
   1. Testdateien: neu, gelöscht, abgeschwächt, übersprungen? Gibt es in der
      Historie einen Commit mit roten Tests vor der Implementierung? Wurden
      Tests nach diesem Commit verändert?
   2. Jedes Akzeptanzkriterium und jeder Randfall der Spec: Ist es umgesetzt
      und durch einen Test mit festem erwartetem Wert belegt?
   3. Datenbank: Hat jede neue Tabelle RLS? Prüft mindestens ein Test den
      unberechtigten Zugriff? `security definer` nur mit `set search_path = ''`?
      Wurde eine bereits gemergte Migration verändert?
   4. Geheime Einsortierung: Kann irgendein Weg (Abfrage, Fehlermeldung,
      Zähler, Profilfeld) verraten, in welchem Kreis jemand bei anderen steht?
   5. UI: Zahlen (Likes, Freunde, Kommentare), Lesebestätigungen, „schreibt
      gerade“ – alles verboten.
   6. Fehlerklassen: erfundene oder veraltete APIs, fehlende Randfälle, stille
      Annahmen (Zeitzonen, Zeit ohne `p_now`), verschluckte Fehler, neue
      Abhängigkeiten, Secrets.
   7. Abgeschaltete Prüfungen: `eslint-disable`, `@ts-ignore`, `it.skip`,
      auskommentierte Tests, geänderte CI- oder Lint-Konfiguration.
4. Befundliste ausgeben, eine Zeile je Befund:
   Nr. | Datei:Zeile | Label (issue / suggestion / question / nitpick / praise)
   | blocking ja/nein | Befund | Begründung mit Verweis auf Spec, Architektur,
   Instructions oder DoD.
5. Am Ende nennen, was du nicht prüfen konntest und warum.
