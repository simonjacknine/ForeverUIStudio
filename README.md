# Forever UI Studio

Ein eigenständiges Entwicklungs-Addon für **WoW Forever 1.60.1**. Es zeigt isolierte Blizzard-Regionen mit festen Beispieldaten und exportiert ihre Geometrie für Skycoat. Skycoat wird zum Betrieb nicht benötigt.

## Installation und Bedienung

1. Kopiere den Ordner `ForeverUIStudio` aus dem Paket in `Interface/AddOns` der Forever-Installation. Die Datei muss direkt unter `Interface/AddOns/ForeverUIStudio/ForeverUIStudio.toc` liegen.
2. Aktiviere **Forever UI Studio** in der Addon-Liste und öffne das Studio im Spiel mit `/foreverui`. Erneutes Eingeben oder Escape schließt das Fenster.
3. Wähle links ein Element und über **Variante** den gewünschten Zustand. Die Suche filtert die Elementnamen. Der Regler skaliert das Element gleichmäßig von 50 bis 200 %. Bei 100 % gelten die lokalen UI-Maße der Vorlage. Die globale UI-Skala steht daneben.
4. Wähle eine Hintergrundfarbe oder gib einen sechsstelligen RGB-Hexwert ein und drücke Enter. **Pixelmessung anzeigen** schaltet die Messebene. Über die Schaltfläche **Gesamtes Element** kannst du einzelne Teilregionen auswählen. **Anker** wählt einen der neun Boxpunkte. Das Studio zeigt dessen Koordinaten unten an. Bei langen Balken zeigt ein Hinweis, wenn die Vorschaufläche das Element abschneidet.
5. **Screenshot** startet einen Countdown von drei Sekunden. Nach dem Ausblenden der Bedienung und Messhilfen löst das Studio die native Aufnahme aus. Es kehrt nach der Erfolgsmeldung zurück. Bleibt die saubere Ansicht stehen, verwende die im Client belegte Screenshot-Taste (üblicherweise Druck). Klick oder `/foreverui` beendet die Ansicht auch manuell.
6. **JSON kopieren** öffnet den Export der aktuellen Variante. Kopiere die Auswahl mit Strg+C. **Neu vermessen** liest das Layout erneut ein.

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

Aus dem Repository-Stamm führt `texlua tests/run.lua` die automatisierten Prüfungen aus. Mit `texlua tests/run.lua --examples` lassen sich die Beispiele neu erzeugen.

## Releases

Der [Release-Ablauf](RELEASE.md) beschreibt den automatischen ZIP-Build für GitHub und den Upload für WoW Forever auf CurseForge.
