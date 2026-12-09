# Forever UI Studio

Ein eigenständiges Entwicklungs-Addon für **WoW Forever 1.60.1**. Es zeigt UI-Elemente aus dem lokalen Spielclient, bietet feste Beispielzustände für sechs HUD-Elemente und exportiert die gemessene Geometrie für Skycoat.

## Installation und Bedienung

1. Kopiere den Ordner `ForeverUIStudio` aus dem Paket in `Interface/AddOns` der Forever-Installation. Die Datei muss direkt unter `Interface/AddOns/ForeverUIStudio/ForeverUIStudio.toc` liegen.
2. Aktiviere **Forever UI Studio** in der Addon-Liste und öffne das Studio im Spiel mit `/foreverui`. Erneutes Eingeben oder Escape schließt das Fenster.
3. Wähle links ein Element und über **Variante** den gewünschten Zustand. Die Suche filtert die Elementnamen. Der Regler skaliert das Element gleichmäßig von 50 bis 200 %. Bei 100 % gelten die lokalen UI-Maße der Vorlage. Die globale UI-Skala steht daneben.
4. Wähle eine Hintergrundfarbe oder gib einen sechsstelligen RGB-Hexwert ein und drücke Enter. **Pixelmessung anzeigen** schaltet die Messebene. Über die Schaltfläche **Gesamtes Element** kannst du einzelne Teilregionen auswählen. **Anker** wählt einen der neun Boxpunkte. Das Studio zeigt dessen Koordinaten unten an. Bei langen Balken zeigt ein Hinweis, wenn die Vorschaufläche das Element abschneidet.
5. **Screenshot** startet einen Countdown von drei Sekunden. Nach dem Ausblenden der Bedienung und Messhilfen löst das Studio die native Aufnahme aus. Es kehrt nach der Erfolgsmeldung zurück. Bleibt die saubere Ansicht stehen, verwende die im Client belegte Screenshot-Taste (üblicherweise Druck). Klick oder `/foreverui` beendet die Ansicht auch manuell.
6. **JSON kopieren** öffnet den Export der aktuellen Variante. Kopiere die Auswahl mit Strg+C. **Neu vermessen** liest das Layout erneut ein.

## Spielfenster und HUD durchsuchen

Suche links nach einem Fensternamen wie **Charakterfenster**, **Zauberbuch**, **Talente**, **Berufe**, **Weltkarte** oder **Einstellungen**. Auch Blizzard-Frame- und Modulnamen sind durchsuchbar. Die Pfeile unter den Treffern blättern durch den Katalog. Ein Klick fügt den Frame zu **Aktive Elemente** hinzu. Über **Frame und Quelldatei** kannst du seinen Namen und den Link zur Definition kopieren.

**Original im Spiel** wechselt zur interaktiven Blizzard-Oberfläche. Öffne dort bei Bedarf den gewünschten Zustand, etwa die Bank beim Bankier. **Zurück ins Studio** erfasst die aktuell gezeigten Regionen mit ihren Texturen, Texten, Masken und Positionen. 3D-Szenen sowie geschützte oder erst bei einer Interaktion erzeugte Inhalte sind im Original sichtbar, soweit der Spielclient sie freigibt. Der JSON-Export führt ausgelassene Regionen unter `sample.omissions` auf, wenn die Erfassung ein Profil erzeugen konnte.

Mit `/foreverui hier` kannst du im Spiel den Blizzard-Frame unter dem Mauszeiger auswählen. Bei einem unbenannten Steuerelement sucht das Studio den nächsten zuordenbaren Elternframe. Die Verfügbarkeit von Fenstern und Inhalten richtet sich nach Charakter, Spielzustand und geladenen Modulen.

## Mehrere Elemente in der Vorschau

Ein Klick auf einen Elementnamen fügt ihn zur Ansicht hinzu oder wählt ihn aus. In der linken Menüleiste zeigt **Aktive Elemente** die Liste unabhängig vom Suchfilter. Scrolle für weitere Einträge, klicke zum Auswählen auf einen Namen oder entferne das jeweilige Element mit **×**. Ein Linksklick auf ein sichtbares Element wählt es aus. Ziehen verschiebt es. Halte beim Anfassen Umschalt gedrückt und ziehe nach rechts zum Vergrößern oder nach links zum Verkleinern (50–200 %). Position, Skalierung und Variante gelten pro Element. Messwerte und JSON beziehen sich auf die Auswahl, der Screenshot zeigt alle aktiven Elemente.

Wähle **Action Bars → ActionBar-Module**. Jedes Häkchen schaltet einen Baustein unabhängig ein oder aus. In der Startansicht folgen auf zwölf Aktionsplätze das Mikromenü, der Schlüsselbund und die Taschen mit Rucksack. Die XP-Leiste liegt über dieser Reihe und zeigt den aktuellen Erholungszustand. Die beiden Greifen schließen sie links und rechts ab. ActionBar 2 und 3 liegen bei zugeschalteten Modulen nebeneinander über der XP-Leiste. Die Seitenumschaltung sitzt links der Hauptleiste. Beim Entfernen eines Bausteins rücken die übrigen zusammen. Das Studio zeichnet die Menü- und Taschensymbole aus den installierten WoW-Texturen. Das Charakterporträt, die angelegten Taschen und die Aktionssymbole kommen aus den Client-APIs. **Neu vermessen** aktualisiert diese Ansicht. Der JSON-Export enthält die Schalter unter `sample.modules`.

Die Menütransparenz startet bei 30 %. **Menütransparenz** und **Hintergrundtransparenz** lassen sich unabhängig zwischen 0 und 100 % einstellen. Bei vollständig transparentem Menü stellt ein Schließen und erneutes Öffnen des Studios seine Sichtbarkeit wieder her.

## Auflösung simulieren

Unter **Auflösung** stehen **Nativ** (Startwert), **1080p** (1920 × 1080), **1440p** (2560 × 1440) und **4K UHD** (3840 × 2160) zur Wahl. Die Simulation passt die 16:9-Fläche mittig ins WoW-Fenster ein. Raster, Messwerte und JSON verwenden die Pixel der Zielauflösung mit dem Ursprung oben links auf dieser Fläche. Bei gleicher UI-Skala belegt ein Element denselben Anteil der simulierten Bildhöhe. Seine Pixelmaße verdoppeln sich von 1080p zu 4K.

Im JSON enthält `simulation` den gewählten Modus, `previewResolution` die Messfläche und `screenResolution` die tatsächliche Clientauflösung. Die Screenshot-Funktion nimmt weiterhin das laufende WoW-Fenster in dessen tatsächlicher Auflösung auf.

## Karten

| Element | Enthaltene Referenz und Zustände |
| --- | --- |
| PlayerFrame | Ruhender Porträtrahmen mit Name, Level, Gesundheit und Mana. Wahlweise 100/100 % oder 64/38 %. |
| TargetFrame | Angetapptes Ziel mit teilgefüllten Balken, normal oder Elite. Der Elite-Schmuck hat den eigenen Camelot-Anker. |
| Minimap | Runde Gesamtansicht mit Gebietskopf, Tracking, Kalender und Addon-Anzeige sowie separater Kompassrahmen. Die Gesamtansicht fordert ein eigenes natives Kartenwidget an. Wenn der Client nur ein Kartenwidget zulässt, bleiben Rahmen und Bedienelemente messbar. Der Export weist die fehlende Projektion aus. |
| Quest Tracker | Eingeklappter Hauptkopf oder geöffneter Tracker mit Modulkopf, Quest 182 und einer Zielzeile zu Kreatur 706. Beispiel ohne POI, Filter und Questgegenstand. |
| Action Bars | Modulare Hauptleiste mit zwölf Plätzen, zwei zusätzlichen Aktionsleisten und unabhängig schaltbaren HUD-Bausteinen. |
| XP-Leiste | Nicht ausgeruhter Zustand mit 42 % Fortschritt. Tastatur- und Gamepad-Breite mit 20 bzw. 10 Segmenten. |

**Nativer Gesamtzustand** ist bei PlayerFrame, TargetFrame, Minimap, Quest Tracker und XP-Leiste zusätzlich wählbar. Das Studio liest außerhalb des Kampfes die sichtbaren Blizzard-Kinder und Bildregionen des Originalelements und baut sie als passive Kopie im Studio auf. **Neu vermessen** erfasst den aktuellen Zustand erneut. Der TargetFrame wird bei Zielwechsel neu erfasst. Zum Vermessen eines ausgeblendeten Elements stehen die festen Beispielvarianten zur Verfügung.

Die Pixelwerte beziehen sich bei der Gesamtansicht auf die kopierbaren Regionen. Gesperrte Werte, aktive Cooldown-Effekte und andere fehlende Inhalte erscheinen unter `sample.omissions`. Das native Kartenwidget zeigt den aktuellen Ort. Ein reproduzierbarer Vergleich des Karteninhalts erfordert dieselbe Spielposition und Blickrichtung. Verwende für einen Vergleich mit Blizzards Standardlayout ein unverändertes HUD.

Alle Karten tragen **Nicht verifiziert**, bis ein direkter Aufnahmevergleich im passenden Client vorliegt. Die Studio-Objekte besitzen einen eigenen Elternframe. Die Einheiten- und Aktionsvorschauen verwenden ausschließlich ihre eigenen Bildregionen und lokalen Beispielwerte. Im Kampf pausiert das Studio die Vorschau und stellt sie nach Kampfende wieder her.

## Koordinaten und JSON

Der Ursprung (0, 0) liegt oben links im gesamten WoW-Fenster. Das Pixelraster reicht bis zur gegenüberliegenden Ecke und läuft auch unter den Bedienfeldern weiter. X wächst nach rechts und Y nach unten. Die Referenzbox umfasst die gezeichneten Teilregions-Rechtecke einschließlich ihrer transparenten Ränder. Separate Layout- und Maskenregionen sind messbar. Ihre Überstände vergrößern die Referenzbox nicht. `nativeFrameBounds` enthält zusätzlich die ursprüngliche Framefläche, beim PlayerFrame beispielsweise 232 × 100 UI-Einheiten.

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
