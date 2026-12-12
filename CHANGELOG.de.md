## [1.0.2] - 2026-12-12

### Verbessert

- Nach dem Anmelden oder /reload öffnet sich zuerst der Inspektor. Mit /foreverui design startest du direkt im Design-Modus.
- Der Inspektor prüft die Vorschau, bevor er ein Element in die aktive Liste aufnimmt. Schlägt die Erfassung fehl, bleiben die bisherige Vorschau und ihre Messwerte erhalten.
- Mit „Vorschau laden“ lädst du das Blizzard-Modul bei Bedarf. Braucht ein Fenster aktuelle Spieldaten, wähle „Original öffnen“, rufe den passenden Inhalt auf und klicke für einen neuen Versuch auf „Zurück ins Studio“.

### Behoben

- Der Inspektor kann Fenster wie „Berufe“ bereits anzeigen, bevor WoW sie positioniert. Er nutzt dafür die Originalgrößen, Anker und Teilflächen.
- Die Katalogsuche erkennt deutsche Umlaute korrekt. Kurze Suchbegriffe treffen nicht mehr über den gemeinsamen Präfix Blizzard_ auf jedes Modul zu.
- Beschriftungen und einfache Markierungen ersetzen Symbole, die auf einigen Schaltflächen als leere Kästchen erschienen.

## [1.0.1] - 2026-12-12

### Neu

- Inspektor, Design-Modus und Katalog sind auf Deutsch und Englisch verfügbar.
- Mit `/foreverui here` oder `/foreverui hier` untersuchst du den Frame unter dem Mauszeiger.

### Verbessert

- Deutsche Clients verwenden Deutsch. Bei allen anderen Spielsprachen sind Studio und Versionshinweise auf Englisch.
- Eigene Namen, Frame-IDs und Anker bleiben beim Sprachwechsel erhalten.
- AddonGazette enthält einen englischen Rückblick auf 1.0.0.

## [1.0.0] - 2026-12-12

### Neu

- F8 blendet die Studio-GUI aus. Esc oder der halbtransparente Button holt sie zurück.
- Der Designer unterstützt Strg+Z und Strg+Y, Gruppen, Komponenten und den geschützten Layout-Import.

### Verbessert

- 58 Varianten, HUD-Filter, Solo-Ansicht und physische Messwerte für Alpha-Paare.
- Neue Porträt- und Zielzustände, korrigierte Questanker und gestapelte Ruf- und XP-Leisten.

### Behoben

- Der Designer erhält Masken und die Modulwahl. Der Katalog zeigt die letzte Erfassung an.
