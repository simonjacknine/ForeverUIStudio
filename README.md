# Forever UI Studio

Ein eigenständiges Entwicklungs-Addon für **WoW Forever 1.60.1**. Es zeigt isolierte Blizzard-Regionen mit festen Beispieldaten und exportiert ihre Geometrie für Skycoat. Skycoat wird zum Betrieb nicht benötigt.

## Installation und Bedienung

1. Kopiere den Ordner `ForeverUIStudio` aus dem Paket in `Interface/AddOns` der Forever-Installation. Die Datei muss direkt unter `Interface/AddOns/ForeverUIStudio/ForeverUIStudio.toc` liegen.
2. Aktiviere **Forever UI Studio** in der Addon-Liste und öffne das Studio im Spiel mit `/foreverui` (direkt auf einen Frame mit `/foreverui inspect <FrameName>` oder direkt im Baukasten mit `/foreverui design`). Erneutes Eingeben oder Escape schließt das Fenster.
3. Über den Modus-Umschalter oben links wechselst du jederzeit zwischen **Inspektor** und **Design-Modus**:
   - **Inspektor** (5 Arbeitsabschnitte):
     - **1 · Quelle & Element:** Suche, Kartenliste, **Variante** sowie **Freier Frame** (Eingabefeld für beliebige globale/verschachtelte Framenamen, **Vorlagen**-Schnellauswahl z. B. für `PlayerCastingBarFrame`/`BuffFrame` und **Picken** zur Auswahl unter dem Mauszeiger).
     - **2 · Ansicht & Hintergrund:** Gleichmäßige Skalierung (50–200 %) mit Schnell-Buttons sowie Hintergrundfarbe (RGB-Hex oder Kontrast-Presets).
     - **3 · Vermessung & Abgleich:** **Pixelmessung** ein-/ausschalten, **Soll/Ist**-Abgleich zwischen fester Referenz und live erfasstem nativen Frame (inkl. gestrichelter Vergleichskontur und Delta-Ausgabe), **Teilregion** (alternativ direkt per Hover & Klick im Canvas wählbar), **Anker** (9 Boxpunkte) und **Neu vermessen**.
     - **4 · Aufnahme:** **Screenshot** (3 s Countdown, saubere Einzelaufnahme) sowie **Alpha-Paar S/W** (nimmt nacheinander identisch positionierte Aufnahmen auf `#000000` und `#FFFFFF` auf und stellt den Hintergrund anschließend wieder her). Bleibt eine Einzelaufnahme stehen, nutze die im Client belegte Screenshot-Taste (üblicherweise Druck); Klick oder `/foreverui` kehrt zurück.
     - **5 · Export & Speicher:** **JSON kopieren** öffnet die schreibgeschützte Exportansicht (Strg+C). **In DB speichern** sichert das Profil in `ForeverUIStudioDB` (`SavedVariables`), **Alle Varianten exportieren** vermisst und speichert alle verfügbaren Varianten in einem Durchgang. Studio-Einstellungen bleiben über `/reload` erhalten.
   - **Design-Modus** (UI-Baukasten mit 5 Abschnitten):
     - **1 · Bausteine:** Beliebige UI-Elemente oder einzelne **Sub-Elemente** (z. B. `health`, `mana`, `portrait`, `elite`, `compass`, `slot1`, inkl. zugehöriger Masken) auf der Bühne platzieren oder direkt per **Sub-Element auskoppeln** aus einem bestehenden Element herauslösen.
     - **2 · Verbindung (Anker-Graph):** Jedes Element oder Sub-Element lässt sich über beliebige Ankerpunkte (`TOPLEFT`..`BOTTOMRIGHT`) und X/Y-Offsets mit dem Canvas, mit einem anderen Element oder direkt mit einem **Sub-Element eines anderen Elements** (z. B. `player_1.health`) verbinden – mit automatischer Zyklusprüfung, visuellen Verbindungslinien und Drag-&-Drop im Canvas.
     - **3 · Transform & Ebenen:** Skalierung, Deckkraft, Z-Reihenfolge (`Vor`/`Zurück`), Duplizieren, Löschen, optionales Raster-Snap (`4`/`8`/`16 UI`) und Linien-/Gitter-Toggle.
     - **4 · Bühne & Aufnahme:** Hintergrundfarben und sauberer Screenshot der zusammengestellten UI.
     - **5 · Layout-Speicher & Export:** Layouts unter eigenem Namen in `ForeverUIStudioDB.designs` sichern/laden, als vollständiges **Design JSON** (inkl. berechneter `localUI`/`normalized`/`pixelRange`-Geometrie) oder ausführbaren **Lua-Code** exportieren und fremde Layouts per **JSON importieren** laden.

Die Hotkey-Liste oben rechts zeigt die Maussteuerung des aktiven Modus. Halte **Umschalt** beim Anfassen gedrückt und ziehe mit der linken Maustaste, um ein ganzes Element zu verschieben. Im Design-Modus werden ausgekoppelte Teilregionen bei diesem Griff übersprungen.

## Offline-Werkzeuge

- **SavedVariables extrahieren:** `python3 tools/extract_savedvariables.py <Pfad/zu/ForeverUIStudio.lua> --out profiles.json --split-dir out/ --designs-dir designs/` exportiert gespeicherte Profile als JSON sowie Design-Layouts als `.json` und `.lua`.
- **Alpha-Kontur berechnen:** `python3 tools/alpha_contour.py --black schwarz.png --white weiss.png --profile profil.json --out profil_verifiziert.json` berechnet aus einem verlustfreien Schwarz/Weiß-Paar (PNG, TGA oder BMP) per Difference-Matting die exakten sichtbaren Pixelgrenzen (`alphaContour.visiblePixelRange` und `insetPx`).

## AddonGazette

Forever UI Studio unterstützt optional **[AddonGazette](https://github.com/simonjacknine/addongazette)** (API v1, `## X-AddonGazette: 1`). Ist AddonGazette installiert, erscheinen die Versionshinweise von Forever UI Studio automatisch im Katalog (`/gazette`) sowie – bei Abo – in den **Daily News** (auf Deutsch und Englisch, unabhängig von der Ladereihenfolge). Ohne AddonGazette läuft das Studio ohne Einschränkungen eigenständig weiter.

## Karten

| Element | Enthaltene Referenz und Zustände |
| --- | --- |
| PlayerFrame | Ruhender Porträtrahmen mit Name, Level, Gesundheit und Mana. Wahlweise 100/100 % oder 64/38 %. |
| TargetFrame | Angetapptes Ziel mit teilgefüllten Balken, normal oder Elite. Der Elite-Schmuck hat den eigenen Camelot-Anker. |
| Minimap | Runde Gesamtansicht mit Gebietskopf, Tracking, Kalender und Addon-Anzeige sowie separater Kompassrahmen. Die Gesamtansicht fordert ein eigenes natives Kartenwidget an. Wenn der Client nur ein Kartenwidget zulässt, bleiben Rahmen und Bedienelemente messbar. Der Export weist die fehlende Projektion aus. |
| Quest Tracker | Eingeklappter Hauptkopf oder geöffneter Tracker mit Modulkopf, Quest 182 und einer Zielzeile zu Kreatur 706. Beispiel ohne POI, Filter und Questgegenstand. |
| Action Bars | Sichtbare, unbelegte Slots einer Zusatzleiste ohne Tastenbeschriftung. 6 oder 12 Plätze, horizontal oder vertikal, Abstand 2 UI-Einheiten. Eine weitere Variante zeigt das vom Client aufgelöste Symbol für Angriff (Zauber 6603). |
| XP-Leiste | Nicht ausgeruhter Zustand mit 42 % Fortschritt. Tastatur- und Gamepad-Breite mit 20 bzw. 10 Segmenten. |

**Nativer Gesamtzustand** ist für alle sechs Kategorien zusätzlich wählbar. Das Studio liest außerhalb des Kampfes die sichtbaren Blizzard-Kinder und Bildregionen des Originalelements und baut sie als passive Kopie im Studio auf. Damit kannst du beispielsweise die Hauptaktionsleiste mit ihren aktuell sichtbaren Endstücken, Tasten, Icons und Beschriftungen untersuchen. **Neu vermessen** erfasst den aktuellen Zustand erneut. Der TargetFrame wird bei Zielwechsel neu erfasst. Zum Vermessen eines ausgeblendeten Elements stehen die festen Beispielvarianten zur Verfügung.

Die Pixelwerte beziehen sich bei der Gesamtansicht auf die kopierbaren Regionen. Gesperrte Werte, aktive Cooldown-Effekte und andere fehlende Inhalte erscheinen unter `sample.omissions`. Das native Kartenwidget zeigt den aktuellen Ort. Ein reproduzierbarer Vergleich des Karteninhalts erfordert dieselbe Spielposition und Blickrichtung. Verwende für einen Vergleich mit Blizzards Standardlayout ein unverändertes HUD.

Alle Karten tragen **Nicht verifiziert**, bis ein direkter Aufnahmevergleich im passenden Client vorliegt. Die Studio-Objekte besitzen einen eigenen Elternframe. Die Einheiten- und Aktionsvorschauen verwenden ausschließlich ihre eigenen Bildregionen und lokalen Beispielwerte. Im Kampf pausiert das Studio die Vorschau und stellt sie nach Kampfende wieder her.

## Koordinaten und JSON

Der Ursprung liegt oben links an der Vorschaufläche. X wächst nach rechts und Y nach unten. Die Referenzbox umfasst die gezeichneten Teilregions-Rechtecke einschließlich ihrer transparenten Ränder. Separate Layout- und Maskenregionen sind messbar. Ihre Überstände vergrößern die Referenzbox nicht. `nativeFrameBounds` enthält zusätzlich die ursprüngliche Framefläche, beim PlayerFrame beispielsweise 232 × 100 UI-Einheiten.

Der Export enthält drei getrennte Darstellungen je Teilregion.

- `localUI` gibt die Geometrie relativ zur Referenzbox in unskalierten UI-Einheiten an.
- `normalized` setzt Breite und Höhe der Referenzbox auf eins. Für einen Anker ab WoW-TOPLEFT gilt `dx = u × widthUI` und `dy = −v × heightUI`. Außen liegende Anker behalten ihre Werte.
- `previewPx` enthält ungerundete geometrische Pixelkoordinaten relativ zur Vorschau. `pixelRange` umschließt sie als halboffenen Bereich mit abgerundetem Minimum und aufgerundetem Maximum. Breite und Höhe sind die Differenzen der jeweiligen Grenzen.

Die Umrechnung nutzt die physische Client-Auflösung, Forevers 768 Basis-Einheiten in Y und die effektive Skala jeder Region. Beide Achsen werden gegen UIParent geprüft. Fällt die Prüfung aus, bleiben die lokalen Maße verfügbar. Beim Ein- oder Ausblenden des Gitters wird keine Geometrie verschoben. Die Einzelpixelstriche ab 150 % liegen am ausgewählten Anker. Sie liegen im gleichen physischen Raster wie die Lineale.

`anchors` enthält die Boxpunkte, `regions[].frameAnchors` die vom Client gemeldeten Anker. `protection` beschreibt rechteckige Reservierungsflächen. Ob ein Pixel innerhalb einer Textur sichtbar ist, lässt sich an der nativen Aufnahme überprüfen. Das Addon liest keine Bilddateien.

## Nachweise

Die [Quellen- und Build-Liste](SOURCES.md) dokumentiert die Adapter und den Stand der Abnahme. [Beispiel-JSON für alle Varianten](examples/profiles.json) zeigt das Exportformat mit ausdrücklich gekennzeichneten simulierten Layouts. Für Maße aus deiner eigenen Sitzung verwende den Export im Spiel.

## Offline-Lua-Testsuite

Die vollständige Offline-Prüfung (TOC-/XML-Validierung, `luac5.1`-Syntaxprüfung, Lua-5.1-Unit- & Integrationstests sowie Python-Tool-Tests) läuft lokal ohne WoW-Client:

- **Lua 5.1 installieren:**
  - Debian/Ubuntu: `sudo apt-get update && sudo apt-get install -y lua5.1`
  - macOS (Homebrew): `brew install lua@5.1`
  - Windows (Scoop): `scoop install lua51`
- **Komplette Testsuite starten:** `python3 tools/run_tests.py` (mit `--examples` werden zusätzlich die Beispielprofile in `examples/profiles.json` neu erzeugt).
- **Direkte Lua-Aufrufe:** `lua5.1 tests/unit.lua` und `lua5.1 tests/run.lua` (auch mit `luajit` oder `texlua` lauffähig).

## Releases

Der [Release-Ablauf](RELEASE.md) beschreibt den automatischen ZIP-Build für GitHub und den Upload für WoW Forever auf CurseForge.
