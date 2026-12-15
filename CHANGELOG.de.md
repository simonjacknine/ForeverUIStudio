## [1.2.0] - 2026-12-15

### Neu

- Suche mit deutschen oder englischen Begriffen und durchsuche die Treffer hierarchisch. Die Ladehilfe erklärt, welches Spielfenster du öffnen musst und wie du zum ausgewählten Unterelement zurückkehrst.
- Mit **Messfläche fixieren** bleiben Messpunkte beim Ein- und Ausblenden der Seitenleisten an ihrer Position.
- Übernimm ein Element, eine ausgewählte Teilregion oder alle sichtbaren Elemente vom Inspektor in den Designer. Die gesamte Übernahme lässt sich in einem Schritt rückgängig machen.
- Speichere beide Arbeitsbereiche als benanntes Projekt. Beim Laden erhältst du Layout, Auswahl, Kamera, Hilfslinien und Ansichtseinstellungen zurück. Du kannst zum vorherigen Arbeitsstand zurückkehren.
- Der Designer prüft Layouts automatisch bei 1080p, 1440p und 4K. Ein Klick auf eine Warnung wählt die betroffene Ebene aus. Markiere Schutzflächen, um unerwünschte Überlappungen zu erkennen.
- Starte den Skycode-Referenzassistenten manuell mit `/foreverui skycode`. Er nimmt vier Bilder auf und exportiert die zugehörigen Messwerte als JSON. Mit `tools/skycode_bundle.py` aus dem Repository führst du die Dateien offline zusammen.

### Behoben

- Der Inspektor zeigt Grün erst nach erfolgreicher Messung. Scheitert die nächste Erfassung, kennzeichnet er die letzten erfolgreichen Messwerte in der Vorschau, in gespeicherten Momentaufnahmen und im JSON-Export als **Veraltet**.

## [1.1.0] - 2026-12-14

### Neu

- Der Frame-Baum zeigt Unterelemente und Blizzard-Anker. Die Suche im Baum behält die übergeordneten Frames im Blick. Live-Updates aktualisieren dynamische Inhalte.
- Die Bibliothek zeigt beim Suchen eine Vorschau und filtert nach Verfügbarkeit. Statusfarben unterscheiden verfügbare, unvollständige und gesperrte Inhalte.
- Speichere Momentaufnahmen desselben Frames und vergleiche zwei Profile anhand ihrer Regions-IDs. Die farbige Ansicht zeigt Änderungen, neue und entfernte Regionen mit einstellbarer Pixeltoleranz.
- Passe die Breite beider Seitenleisten an, klappe Werkzeuggruppen ein oder aktiviere den Kompaktmodus. Zoome mit dem Mausrad, verschiebe die Ansicht mit der rechten oder mittleren Maustaste und füge bewegliche Hilfslinien hinzu.
- Über „Kürzel“ in der Fußzeile änderst du die Studio-Tastenkombinationen. Strg+F öffnet die Suche, Strg+D den Profilvergleich und Strg+0 setzt die Ansicht zurück.

### Behoben

- Beim Bearbeiten einer Ebene bleibt der eingegebene Layoutname auch ohne Enter erhalten. Freie Frame-Pfade wie `HUD.Test` und `HUD_Test` erhalten getrennte Profile.
- Nach einem Kampf oder einer fehlgeschlagenen Suche bleibt die letzte erfolgreiche Vorschau erhalten. Der Inspektor verwendet Arbeitskopien wieder und erkennt, wenn das Spiel einen dynamischen Frame ersetzt.
- Rückgängig und Wiederholen verwenden vorhandene Ebenen weiter. Fehlt die Quelle einer gelöschten Ebene, bewahrt ein Platzhalter ihre Größe und Verbindungen.
- Ungültige JSON-Zahlen und falsche Datentypen ersetzen das aktuelle Layout nicht mehr. Der Import prüft die Verbindungen und positioniert anschließend alle Ebenen in einem Durchlauf.
- Rundungsfehler an ganzzahligen Pixelgrenzen erzeugen keine zusätzlichen Pixel mehr. Fehlen einzelne Platzangaben, verwendet die Hauptaktionsleiste die angezeigte Seite.
- Der Offline-Export schützt vorhandene Dateien und vergibt bei Namenskonflikten eindeutige Dateinamen. Mit `--alpha-pairs-dir` erhältst du die Messwerte zu den Schwarz-Weiß-Aufnahmen.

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
