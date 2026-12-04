---
name: commit-message
description: "Formuliert eine Commit-Nachricht aus den aktuellen Änderungen nach Conventional Commits. Nur auf Anforderung."
argument-hint: "Story-Nummer, z. B. Story 2"
disable-model-invocation: true
---
1. Lies die Änderungen: git diff --staged (falls leer: git diff).
2. Formuliere eine Nachricht im Format "type: kurze Beschreibung" – auf
   Deutsch, im Imperativ oder als knappe Feststellung.
   Erlaubte Typen: feat, fix, docs, refactor, test, chore.
3. Nenne die beim Aufruf angegebene Story-Nummer in Klammern am Ende,
   z. B. "(Story 2)". Fehlt sie, frage danach. Gehört die Änderung zu keiner
   Story (Setup, Doku), schreibe "(ohne Story)".
4. Test-first: Ein Commit, der nur neue, noch rote Tests enthält, ist mit
   "rot" gekennzeichnet, der Commit, der sie grün macht, mit "Tests grün" –
   zusammen mit der Story-Nummer in einer Klammer, z. B.:
   "test: Akzeptanzkriterien aus Spec als pgTAP-Tests (Story 2, rot)"
   "feat: QR-Verbindung umsetzen (Story 2, Tests grün)"
5. Gib nur die fertige Nachricht aus. Nicht committen.
