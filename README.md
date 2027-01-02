# Forever UI Studio

[English guide](README.en.md) · [Patch notes in English](CHANGELOG.md) · [Datenschutz](PRIVACY.de.md)

Ein eigenständiges Entwicklungs-Addon für **WoW Forever 1.60.1**. Es zeigt UI-Elemente aus dem lokalen Spielclient, bietet feste Beispielzustände für sechs HUD-Elemente und exportiert die gemessene Geometrie für Skycoat.

## Datenschutz im Entwicklungsstand

Mit **Ansicht → Datenschutz und Daten** oder `/foreverui datenschutz` öffnest du die geschützte Vorschau, prüfst das datensparsame Support-JSON und verwaltest lokale Einträge. Die neuen Funktionen sind noch nicht in v1.2.0 enthalten. [Was wird gespeichert und wie lösche ich es?](PRIVACY.de.md)

## Neu in 1.2.0

Im **Inspektor** findet die Suche auch `Erfolgssuche`, `Haendler`, `Spieler` und Kombinationen wie `Erfolge Suchergebnisse`. **Hierarchie** gruppiert die Treffer nach Frame-Pfad. Ein Klick öffnet den Zweig, **Dieses Element** wählt den übergeordneten Frame, sofern er selbst ein Treffer ist. Über **Flache Liste** wechselst du zurück. Suche und Navigation laden keine Blizzard-Fenster.

Grün kennzeichnet eine erfolgreiche Messung. **Nur Layout** und **Unvollständig** weisen auf Einschränkungen hin. **Veraltet** zeigt die letzte erfolgreiche Kopie mit Erfassungszeit, wenn das erneute Auslesen scheitert. Diese Warnung bleibt in einer gespeicherten Momentaufnahme und im JSON erhalten. Die Live-Ansicht wird bei der nächsten erfolgreichen Messung wieder aktuell.

**Vorschau laden** lädt das benötigte Modul. **Original öffnen** führt zum passenden Spielfenster oder erklärt die nötige Interaktion. Für die Ergebnisliste der Erfolge öffnest du eine Suche mit mehr als fünf Treffern und wählst alle Ergebnisse. Lass die Liste geöffnet und klicke **Zurück ins Studio**. Das Studio prüft den ausgewählten Unterbereich erneut. **Übergeordnet** wechselt bei Bedarf ausdrücklich zum verfügbaren Eltern-Frame.

### Entwurf und Projekte

- **Ansicht > Messfläche fixieren** legt die native Messfläche über die ganze Spielfläche. Die Seitenleisten liegen darüber. Ein- und Ausblenden verschiebt keine Messpunkte. Der Schalter ist anfangs aus.
- **In Design übernehmen** überträgt das aktuelle Element, die gewählte sichtbare Teilregion oder alle sichtbaren Elemente samt Position, Skalierung und Modulwahl. Eine gemeinsame Übernahme lässt sich mit einem Schritt rückgängig machen.
- **Projekte** speichert einen benannten Arbeitsstand mit beiden Modi, aktiven Elementen, Sichtbarkeit, Sperren, Entwurf, Auswahl, Kamera, Hilfslinien, optionaler Suche, Transparenz und Simulation. Überschreiben und Löschen erfordern eine Bestätigung. Bei aktiver automatischer Sicherung kannst du nach dem Laden den vorigen Arbeitsstand wiederherstellen. Die Spielinhalte werden aus lokalen Quellen neu aufgebaut. Fehlende Quellen werden gemeldet. Die Verfügbarkeit von dynamischen Fenstern hängt weiterhin vom Spielzustand ab.
- Unter **Ansicht** funktionieren 1080p, 1440p und 4K auch im Designer. Nach Änderungen zeigt dieser automatisch die Ergebnisse für alle drei Größen. **Auflösungen prüfen** öffnet die Details in beiden Modi. Ein Klick auf eine Warnung wählt die betreffende Ebene. Als **Schutzfläche** markierte Ebenen lösen bei Überlappungen eine Warnung aus. Die Prüfung rechnet die aktuellen geometrischen Grenzen und Anker bei gleicher UI-Skala um. Sie ändert keine Grafikeinstellungen.

### Skycode-Referenzassistent

Starte den Assistenten ausschließlich mit **`/foreverui skycode`**. Wähle eine sichtbare native Ansicht oder eine modulare Aktionsleiste. **Native Ansicht vorbereiten** setzt Simulation, Kamera und Vorschaugröße zurück und wählt bei einem Beispiel die native Variante. Unbestätigte Builds sind gekennzeichnet. Bei einer veralteten, unvollständigen oder abgeschnittenen Auswahl bleibt die Serie gesperrt.

Bei aktivem Screenshot-Schutz bestätigst du mit **Diese Aufnahme erlauben** die unmaskierte Serie. **Serie starten** nimmt nacheinander die saubere Vorschau, die Messung mit Anker sowie die Auswahl auf Schwarz und Weiß auf. Esc bricht ab. Für die Alpha-Analyse müssen die Bilder verlustfrei sein, etwa im TGA-Format. Nach vier erfolgreichen Aufnahmen erscheint das JSON mit gemeinsamer ID. Unter **Letzte Referenz als JSON** kannst du es wieder abrufen. Die Bilddateien liegen separat im Screenshot-Ordner von WoW.

Übergib dem Offline-Werkzeug die vier tatsächlichen Dateien in der genannten Reihenfolge. Als Quelle akzeptiert es das kopierte JSON oder nach `/reload` die SavedVariables-Datei `ForeverUIStudio.lua`. Bei mehreren gespeicherten Serien wählt `--series` eine bestimmte ID, sonst gilt die letzte.

```powershell
python tools/skycode_bundle.py ../FUI-private/referenz.json --clean ../FUI-private/01.tga --measurement ../FUI-private/02.tga --black ../FUI-private/03.tga --white ../FUI-private/04.tga --out ../FUI-private/out
```

Der Ordner mit der Aufnahme-ID enthält Originalprofil, neu codierte PNG-Bilder ohne Quelldatei-Metadaten, Alpha-Auswertung und Prüfbericht. Das Paket enthält weiterhin Vollbilder und vollständige Messdaten. Für einen unabhängigen Vergleich mit einem separaten Originalbild ergänze beispielsweise `--native original.tga --origin 120 90` mit der tatsächlichen linken oberen Ecke im Bild. `gryphonBottomDeltaPx` misst den Abstand der sichtbaren Unterkanten in den jeweiligen Bildausschnitten zur Hauptleiste. Negative Werte bedeuten höher liegende Greifen. Überlagernde Elemente können den Wert beeinflussen.

## Installation und Bedienung · 1.2.0

Das Studio verwendet auf einem deutschen WoW-Client automatisch Deutsch. Bei allen anderen Spielsprachen und bei fehlender Spracherkennung ist Englisch die Standardsprache. Texte aus dem laufenden Spiel, technische Frame-Namen und eigene Layoutnamen bleiben erhalten. Die Beschriftungen im JSON-Profilformat der Version 1 bleiben für bestehende Werkzeuge kompatibel.

Entpacke [ForeverUIStudio-1.2.0.zip](https://github.com/simonjacknine/ForeverUIStudio/releases/download/v1.2.0/ForeverUIStudio-1.2.0.zip) unter `Interface/AddOns` der Forever-Installation. Die Datei `Interface/AddOns/ForeverUIStudio/ForeverUIStudio.toc` muss dort direkt erreichbar sein. Aktiviere das Addon und öffne es mit `/foreverui`. Ein vorhandenes 0.2.0-Profil behält die Auswahl der nativen Ansicht.

Beim ersten Öffnen nach dem Anmelden oder `/reload` startet das Studio im Inspektor. Mit `/foreverui design` kannst du direkt im Design-Modus starten. Innerhalb derselben Sitzung bleibt der zuletzt gewählte Modus erhalten.

| Taste oder Befehl | Wirkung |
| --- | --- |
| `F8` im Studio | Blendet Bedienelemente, Hilfe und Messung aus. Oben links bleibt ein Button mit 50 % Deckkraft sichtbar. Unter dem Mauszeiger wird er vollständig sichtbar. Erneutes F8 stellt die GUI wieder her. |
| `Esc` oder **Studio · Esc** | Stellt die ausgeblendete GUI wieder her. Bei sichtbarer GUI schließt Esc das Studio, sofern kein Eingabefeld oder Untermenü offen ist. |
| `/foreverui inspect PlayerFrame` | Öffnet einen Frame anhand seines Namens. |
| `/foreverui here` oder `/foreverui hier` | Verwendet den Blizzard-Frame unter dem Mauszeiger. |
| **Picken** | Maus auf das Ziel bewegen und F8 drücken oder das zuletzt erfasste Ziel mit **Auswählen** übernehmen. Esc bricht den Picker ab. |
| `/foreverui design` | Öffnet den Design-Modus. |
| `Strg+Z` und `Strg+Y` | Macht im Design-Modus Änderungen rückgängig oder wiederholt sie. Texteingaben behalten ihre eigenen Shortcuts. |

Das Studio verändert keine gespeicherten Tastenbelegungen. Im Kampf pausieren die Vorschau und die Studio-Kürzel. Die untere Aktionsleiste enthält **Bibliothek**, **Details**, **Hilfe**, **GUI · F8**, Aufnahme und Export. Beide Seitenleisten sind einklappbar. Das Raster passt seinen Kontrast an die Hintergrundfarbe an. Wähle eine Farbfläche oder bestätige einen RGB-Hexwert mit Enter.

### Arbeitsfläche

| Bedienung | Wirkung |
| --- | --- |
| Am farbigen Griff einer Seitenleiste ziehen | Breite ändern. Rechtsklick setzt diese Seite zurück. |
| Gruppenüberschrift anklicken | Werkzeuge ein- und ausklappen. |
| Mausrad oder **− / +** | Zwischen 25 und 400 % zoomen. Mit dem Mausrad bleibt die Stelle unter dem Mauszeiger im Fokus. |
| Rechte oder mittlere Maustaste ziehen | Die Ansicht verschieben. Ein Klick auf die Zoomzahl oder **Strg+0** setzt die Ansicht zurück. |
| **Ansicht** oder **Alt+V / Alt+H** | Vertikale bzw. horizontale Hilfslinie hinzufügen. Ziehen verschiebt sie, Rechtsklick entfernt sie. Die Beschriftung gibt den Abstand zur Mitte in UI-Einheiten an. |
| **Ansicht → Kompaktmodus** | Seitenleisten und Fußzeile verkleinern. Die Bedienhinweise lassen sich über **Hilfe** einblenden. |
| **Kürzel** | Aktion wählen und neue Tastenkombination drücken. Esc bricht ab. Das Studio meldet Doppelbelegungen und speichert die Kürzel nur für das Studio. |

Zoom und Navigation ändern die Ansicht in Inspektor und Design-Modus. Die Skalierung des Elements lässt sich weiterhin über den Regler oder Alt-Ziehen ändern. Für ein Schwarz-Weiß-Paar oder einen nativen Screenshot-Abgleich zuerst die Ansicht zurücksetzen. Der Magnet im Designer berücksichtigt die Hilfslinien. Seitenbreiten, Gruppen, Hilfslinien, Kompaktmodus, Kürzel, Toleranz und Live-Updates bleiben über `/reload` erhalten.

### Unterelemente und Blizzard-Anker

**Strg+F** öffnet die Suche im Inspektor. Beim Tippen oder Verweilen auf einem Treffer erscheint eine Vorschau. Die Suche lädt keine Blizzard-Module und öffnet keine Spielfenster. Enter übernimmt einen direkt verfügbaren ersten Treffer. **Alle Zustände** filtert nach Verfügbarkeit. Grün steht für verfügbar, Gelb für unvollständig oder nur Layout, Rot für gesperrt und Blau für eine erforderliche Aktion. Manche Einschränkungen werden erst beim Erfassen sichtbar.

Öffne **Frame-Baum** direkt im Inspektor oder unter **Details**. Die Suche im Baum zeigt passende Namen und Objekttypen mitsamt ihren Eltern. Ausgeblendete Kinder erscheinen grau. Geschützte Inhalte werden übersprungen oder als gesperrt markiert. Bewege die Maus über einen Eintrag oder wähle ihn aus. In nativen Ansichten zeigt das Studio die lesbaren Blizzard-Anker mit Ziel, Gegenpunkt und Versatz. Sind beide Positionen messbar, verbindet die Pixelmessung sie farbig. Beispiele tragen die Kennzeichnung **Studio-Anker**.

**Live-Updates** aktualisiert die ausgewählte dynamische Vorschau ungefähr einmal pro Sekunde und weitere sichtbare Quellen reihum. Bei einer fehlgeschlagenen Messung bleibt die letzte Kopie sichtbar. Während Kampf, Aufnahme, Bearbeitung oder geöffnetem Profilvergleich pausiert der automatische Abruf.

### Gespeicherte Messprofile vergleichen

1. Wähle unter **3 · Vermessung & Abgleich** die Aktion **Momentaufnahme speichern**. Diese Kopie erhält eine eigene ID. Speichere danach eine weitere Messung, etwa nach dem Verschieben eines Elements.
2. Öffne **Messprofile vergleichen** oder drücke **Strg+D**. Wähle A und B und klicke auf eine Zeile, um die Region und ihre Abweichungen hervorzuheben. Die Ansicht zeigt die gemessenen Rechtecke im gemeinsamen Pixelkoordinatensystem der Vorschauen. Unterschiedliche Auflösungen und Skalierungen können das Ergebnis beeinflussen.
3. Blau zeigt die alte Position einer Änderung, Gelb die neue, Grün hinzugekommene und Rot entfernte Regionen. **?** steht für fehlende Pixelwerte. Die Toleranz gilt für X, Y, Breite und Höhe. Erst wenn mindestens ein Betrag die Grenze überschreitet, zählt die Geometrie als geändert. Ressourcenwechsel werden immer markiert. Bestätige die Eingabe mit Enter oder nutze **− / +**. Die Toleranz gilt auch für die roten Markierungen im Soll/Ist-Abgleich.

Der Vergleich ordnet Regionen anhand ihrer IDs zu. Für einen pixelweisen Bildvergleich verwende das separate Screenshot-Werkzeug weiter unten.

### Varianten und Katalog

Die sechs Kategorien bieten zusammen 59 Varianten einschließlich sieben nativer Ansichten. Der Katalog umfasst zusätzlich 10.927 Quellpfade. Ein Pfad kann auch ein Unterelement eines Fensters sein. Der Filter **HUD live** enthält 75 vorab erfasste Einträge. Beim Öffnen ergänzt das Studio vorhandene Aktionsknöpfe, Ziel- und Fokuszauberleisten sowie die zugehörigen Zielrahmen.

**Ungeprüft** bedeutet, dass es in dieser Sitzung noch keinen Versuch gab. **Bereit** steht für eine lesbare Vorschau. **Nur Layout** zeigt die Anordnung eines ausgeblendeten oder noch nicht positionierten Originals. Dafür nutzt das Studio die Größen und relativen Anker des Clients. Im JSON kennzeichnet `sample.geometrySource` eine Berechnung aus Ankern (`anchors`) oder Teilflächen (`children`). **Unvollständig** weist auf ausgelassene Inhalte hin. Die optische Übereinstimmung mit einem nativen Screenshot bleibt für alle Varianten offen.

### BetterBlizzFrames

Wenn BetterBlizzFrames (BBF) und Forever UI Studio aktiviert sind, öffnet `/foreverui bbf` die beiden BBF-Einträge im Inspektor und wählt den Spielerrahmen. Du findest sie auch über die Suche nach `bbf` oder über **PlayerFrame** bzw. **TargetFrame → Variante → BBF**.

| Befehl | Ansicht |
| --- | --- |
| `/foreverui bbf player` | Spielerrahmen mit den aktuell sichtbaren BBF-Anpassungen |
| `/foreverui bbf target` | Zielrahmen des aktuellen Ziels. Ohne sichtbares Ziel öffnet sich die Classic-Vorschau. |
| `/foreverui bbf player classicHD` | Spielervorschau mit HD-Rahmen |
| `/foreverui bbf target rareElite` | Zielvorschau mit dem seltenen Eliterahmen |

Wechsle unter **Variante** zwischen **Live** und bis zu 19 Stilvorschauen für den Spieler bzw. 18 für das Ziel. Live liest die sichtbaren Teile des Originals samt BBF-Unterelementen, soweit der Client Zugriff erlaubt. Nutze **Neu vermessen** nach Änderungen. Für die Vorschauen verwendet Studio Beispieldaten und lokale Grafiken. Damit kannst du auch ohne Ziel messen und im Designer arbeiten. Deine BBF-Einstellungen bleiben unverändert.

Für den direkten Aufruf kannst du hinter `player` oder `target` einen Stil angeben. Zur Auswahl stehen `live`, `classic`, `classicHD`, `classicBig`, `classicHDLarge`, `elite`, `rare`, `rareElite`, `big`, `xl`, `noMana`, `noPortrait`, `noPortraitBig`, `pixel`, `mini` und je nach BBF-Version `retail`, `retail-big`, `retail-no-mana`, `prepatch` und `symmetric` (nur Spieler). Der Export unterscheidet `sample.mode` mit den Werten `live` und `preview`.

### FlareUI

Aktiviere FlareUI und Forever UI Studio und lade die Oberfläche neu. Mit `/foreverui flare` oder `/foreverui flareui` öffnest du den Inspektor mit dem Spielerrahmen und allen FlareUI-Einträgen. Du findest sie auch über die Suche nach `flareui`. Die sechs Standardkarten bieten unter **Variante** eine Verknüpfung zum passenden FlareUI-Element.

| Befehl | Ansicht |
|---|---|
| `/foreverui flare player current` | Spielerrahmen als Vorschau mit den aktuellen Einstellungen |
| `/foreverui flare target modern` | Zielrahmen im Stil Modern, auch ohne Ziel |
| `/foreverui flare party` | Sichtbare Gruppe oder Gruppenvorschau beim Solospiel |
| `/foreverui flare actions live` | Sichtbare erste FlareUI-Aktionsleiste |
| `/foreverui flare xp preview` | XP-Leiste mit Beispieldaten |
| `/foreverui flare nameplates cast` | Namensplakette beim Zaubern |

Für `player`, `target`, `focus`, `pet`, `targettarget` und `focustarget` kannst du `flareui`, `forever`, `modern`, `current` oder `live` angeben. Weitere Elemente sind z. B. `raid`, `boss`, `castbar`, `health`, `minimap`, `tracker`, `bags`, `loot`, `chat`, `meter` und `tooltip`.

Ohne Stil versucht Studio bei sichtbaren Originalen zuerst **Live · FlareUI**. Für eine **Vorschau** verwendet Studio die lokalen Beispielfunktionen von FlareUI mit Musterwerten. **Neu vermessen** aktualisiert die Kopie nach Änderungen. Dein FlareUI-Profil bleibt unverändert. Manche Zusatzleisten sind nur als Live-Ansicht verfügbar, wenn FlareUI sie im Spiel erzeugt hat.

### Inspektor

1. Suche nach Namen und wähle eine Variante. **Alle** öffnet die Filter für Favoriten, zuletzt verwendete Elemente, Beispiele, native Frames und **HUD live**. Dort findest du unter anderem Gruppe, Schlachtzug, Buffs, Debuffs, Zauberleiste, Klassenressourcen und Tooltip. Der tatsächliche Zustand hängt vom Client ab.
2. **Solo** isoliert die Auswahl. In der Liste aktiver Elemente schaltet der erste Button neben dem Namen die Sichtbarkeit um. Der zweite sperrt Verschiebung und Skalierung. **×** entfernt den Eintrag. Türkis markiert die Auswahl, Gold weitere aktive Einträge, Rot fehlende Inhalte.
3. **Einpassen** zentriert und verkleinert die Auswahl bei Bedarf. **100 %** stellt die native Größe in UI-Einheiten wieder her. Die globale UI-Skala bleibt unverändert. **Umschalt + Ziehen** bewegt das Element. **Alt + Ziehen** skaliert es. Wiederholte Klicks wechseln zwischen überlappenden Teilregionen.
4. **Pixelmessung** zeigt Lineale und Anker. **Soll/Ist** vergleicht eine feste Variante mit dem passenden Original. Magenta umrandet die native Gesamtfläche. Rot markiert zuordenbare Abweichungen. **Details** und JSON enthalten Differenzen. Bei gleicher Zuordnungswahrscheinlichkeit bleibt die Region offen. **Neu vermessen** aktualisiert dynamische Daten.
5. **Screenshot** nimmt nach drei Sekunden die sichtbare Zusammenstellung ohne Bedienung, Messung und Rückkehrbutton auf. Der standardmäßig aktive Schutz blendet Texte auf der Arbeitsfläche aus und deckt den Hintergrund ab. Die Druck-Taste allein aktiviert diesen Schutz nicht. Bei aktivem Schutz bestätigst du die unmaskierte Messung vorab. **Alpha-Paar S/W** isoliert die Auswahl automatisch und stellt danach Hintergrund und Sichtbarkeit wieder her. Bei Beschnitt oder aktiven modularen Cooldowns zuerst einpassen bzw. nach Ablauf neu vermessen.
6. **JSON kopieren** öffnet den markierten Profiltext. **In DB speichern** und **Alle Varianten exportieren** schreiben in `ForeverUIStudioDB.profiles`. Pro Profil-ID bleibt der letzte Stand erhalten. Das Messprofil zum letzten erfolgreichen Schwarz-Weiß-Paar liegt separat in `ForeverUIStudioDB.alphaPairs`.

Bei einer fehlgeschlagenen Messung bleibt die letzte erfolgreiche Vorschau verfügbar. Ein ungültiger Frame-Name erscheint rot im Eingabefeld. Freie Frame-Pfade wie `HUD.Test` und `HUD_Test` bekommen beim Speichern unterschiedliche Profil-IDs. Bereits gespeicherte Profile behalten ihre bisherigen IDs.

### Design-Modus

- Suche über das Textfeld und öffne darunter die paginierte Quellenauswahl. **+ Element** fügt die gesamte Referenz hinzu. **+ Sub-Element** verwendet eine einzelne Teilregion. **Sub-Element auskoppeln** übernimmt zugehörige Verbindungen.
- Für die modulare Leiste im Inspektor **Aktionsleisten → ActionBar-Module** wählen, die Variante erneut anklicken und die Module auswählen. **+ Element** übernimmt die Auswahl für die modulare Quelle. **Module** ändert sie pro Ebene. Ist ein Anker von einem abzuschaltenden Modul abhängig, löse zuerst diese Verbindung.
- Teilregionen behalten ihre Originalgröße, ihre Masken und die Position verbundener Elemente. Bei einer unvollständigen Kopie zeigen die Details die ausgelassenen Regionen. Der Design-Export speichert sie als `nodes[].omissions`.
- Wähle Ebenen in der hierarchischen Liste oder direkt auf der Bühne. Umschalt überspringt einzelne Teilregionen. **Strg + Klick** erweitert die Auswahl. **Gruppieren / lösen** verbindet Ebenen für gemeinsames Ziehen und Umschalten der Sichtbarkeit. **Magnet** rastet beim Ziehen an Kanten, Mittelpunkten und Regionsankern ein. Das optionale Raster hat 4, 8 oder 16 UI-Einheiten Abstand.
- Verbinde ein Element über seine neun Anker mit der Bühne, einer anderen Ebene oder einer Teilregion. Die Verbindung darf keinen Kreis bilden. X wächst nach rechts, Y nach oben. **Verbindung lösen** bewahrt die Position. **Vor** und **Zurück** ändern die Reihenfolge.
- Die letzten 40 Bearbeitungsschritte bleiben in der Sitzung verfügbar. Rückgängig und Wiederholen verwenden vorhandene Kopien weiter. Fehlt beim Wiederherstellen einer gelöschten Ebene die Quelle, zeigt das Studio einen Platzhalter in der gespeicherten Größe. Öffne das betroffene Spielfenster und lade den Entwurf erneut, um die Quelle wieder zu erfassen.
- **Entwurf laden** holt den letzten nichtleeren Zwischenstand aus den SavedVariables. Der Client schreibt diese beim Ausloggen bzw. bei `/reload` auf die Festplatte.
- **Sichern** speichert unter dem Layoutnamen. **Kopie sichern** erzeugt einen freien Namen. **Layout vergleichen** listet Änderungen zu einem gespeicherten Layout. **Eigene Komponenten** speichert die Auswahl unter einem eigenen Namen. Beim Einfügen erhalten ihre Ebenen neue IDs und behalten interne Verbindungen.
- **Design JSON** enthält Quellen, Anker, Gruppen, Ebenen und berechnete Geometrie. Beim Import wird der Entwurf erst nach erfolgreichem Aufbau aller Ebenen ersetzt. Der **Lua-Code** gibt die Funktion `ApplyForeverUIDesign(root, resolver)` zurück. Der Resolver muss private Frames bzw. Teilregionen für die übergebenen IDs liefern. Verwende dafür eigene UI-Objekte. Importe führen keinen fremden Lua-Code aus.

## Offline-Werkzeuge

Die Werkzeuge laufen mit Python 3 im Projektordner. Die Beispiele verwenden einen privaten Nachbarordner `../FUI-private/` für Eingaben und Ergebnisse. Die Installations-ZIP enthält ausschließlich das Addon.

```sh
python3 tools/extract_savedvariables.py ../FUI-private/ForeverUIStudio.lua --out ../FUI-private/profiles.json --split-dir ../FUI-private/out --alpha-pairs-dir ../FUI-private/pairs --designs-dir ../FUI-private/designs
python3 tools/alpha_contour.py --black ../FUI-private/schwarz.png --white ../FUI-private/weiss.png --profile ../FUI-private/pairs/player.full.json --out ../FUI-private/kontur.json
python3 tools/compare_reference.py --profile ../FUI-private/out/player.full.json --native ../FUI-private/original.png --studio ../FUI-private/studio.png --build 71346 --native-origin 120 90 --out ../FUI-private/vergleich.json
```

`--alpha-pairs-dir` exportiert die Messwerte zum Aufnahmezeitpunkt, auch wenn du das Profil später in einer anderen Skalierung gespeichert hast. Verwende für jedes Bildpaar die zugehörige Datei aus diesem Verzeichnis. Ein weiteres Bildpaar derselben Profil-ID ersetzt den früheren Stand in den SavedVariables.

Der Export überschreibt keine Dateien. Bei Namenskollisionen erhalten zusammengehörige JSON- und Lua-Dateien denselben Zusatz, etwa `-2`. Verwende für `--out` einen neuen Dateinamen und für jeden Durchlauf möglichst leere Zielordner.

Verwende verlustfreie PNG-, TGA- oder BMP-Dateien. Die Alpha-Messung benötigt zwei identisch positionierte Aufnahmen mit freiem schwarzem bzw. weißem Hintergrund an mindestens zwei Bildecken. Sie prüft Reihenfolge, Kanalabweichungen, leere Bereiche und Beschnitt. Teilregionen beschreiben das zusammengesetzte Bild innerhalb des jeweiligen Rechtecks. Für eine Einzelkontur muss das Motiv isoliert sein.

Für den Originalvergleich zwei gleich große Vollbilder desselben Builds, derselben UI-Skala und desselben Zustands bei identischem Hintergrund verwenden. `--native-origin` gibt die linke obere Ecke der nativen Referenzbox in physischen Bildschirm-Pixeln an. Ersetze die Beispielwerte durch die gemessene Position. Der Bericht enthält Bildprüfsummen, Anzahl und Umrissrechteck der abweichenden Pixel sowie die maximale Kanalabweichung. Die manuelle Freigabe bleibt offen. Synthetische Beispielprofile und simulierte Auflösungen sind für diesen Vergleich ausgeschlossen.

## AddonGazette

**[AddonGazette](https://github.com/simonjacknine/addongazette)** ist optional. Öffne mit `/gazette` den Katalog und abonniere **Forever UI Studio** über den Stern, wenn du neue Versionshinweise in den **Daily News** lesen möchtest.

Der Eintrag für 1.0.1 enthält zusätzlich einen englischen Rückblick auf 1.0.0. Mit AddonGazette ab 1.0.0 kannst du die Hinweise ab Studio 1.0.0 nach neuen Funktionen, Verbesserungen und Fehlerbehebungen filtern. Suche beispielsweise nach `F8` mit dem Filter für neue Funktionen. Bei deutscher Spielsprache liefert das Studio deutsche Texte, sonst englische. Beim Sprachwechsel aktualisiert Gazette die archivierten Hinweise und behält den Lesestatus bei.

Mit `/gazette check ForeverUIStudio` prüfst du nach dem Laden beider Addons die Registrierung. Die Integration verwendet weiterhin API v1 (`## X-AddonGazette: 1`) und liefert für ältere Versionen auch Markdown und Klartext. Ohne AddonGazette bleiben alle Studio-Funktionen verfügbar.

## Spielfenster und HUD durchsuchen

Suche links nach einem Fensternamen wie **Charakterfenster**, **Zauberbuch**, **Talente**, **Berufe**, **Weltkarte** oder **Einstellungen**. Auch Blizzard-Frame- und Modulnamen sind durchsuchbar. Die Pfeile unter den Treffern blättern durch den Katalog. **Vorschau laden** lädt das zugehörige Blizzard-Modul auf Wunsch. Der Inspektor fügt nur messbare Vorschauen zu **Aktive Elemente** hinzu. Bei einer fehlgeschlagenen Messung bleibt die bisherige Ansicht erhalten. Über **Frame und Quelldatei** kannst du den Namen und den Link zur Definition kopieren.

**Original öffnen** wechselt direkt aus der Trefferliste ins Spiel. Öffne dort bei Bedarf den passenden Dialog und klicke auf **Zurück ins Studio**. Das Studio prüft den Eintrag erneut. Ausgegraute Einträge sind geschützt, enthalten keine lesbare Grafik oder benötigen einen anderen Spielzustand. Die Suche selbst öffnet keine Fenster.

**Original im Spiel** wechselt zur interaktiven Blizzard-Oberfläche. Öffne dort bei Bedarf den gewünschten Zustand, etwa die Bank beim Bankier. **Zurück ins Studio** erfasst die aktuell gezeigten Regionen mit ihren Texturen, Texten, Masken und Positionen. 3D-Szenen sowie geschützte oder erst bei einer Interaktion erzeugte Inhalte sind im Original sichtbar, soweit der Spielclient sie freigibt. Der JSON-Export führt ausgelassene Regionen unter `sample.omissions` auf, wenn die Erfassung ein Profil erzeugen konnte.

Mit `/foreverui hier` kannst du im Spiel den Blizzard-Frame unter dem Mauszeiger auswählen. Bei einem unbenannten Steuerelement sucht das Studio den nächsten zuordenbaren Elternframe. Die Verfügbarkeit von Fenstern und Inhalten richtet sich nach Charakter, Spielzustand und geladenen Modulen.

## Mehrere Elemente in der Vorschau

Ein Klick auf einen Elementnamen fügt ihn zur Ansicht hinzu oder wählt ihn aus. In der linken Menüleiste zeigt **Aktive Elemente** die Liste unabhängig vom Suchfilter. Scrolle für weitere Einträge, klicke zum Auswählen auf einen Namen oder entferne das jeweilige Element mit **×**. Ein Linksklick wählt ein sichtbares Element oder eine Teilregion aus. Umschalt + Ziehen verschiebt das ganze Element. Alt + Ziehen skaliert das ausgewählte Element (5–200 %). Position, Skalierung und Variante gelten pro Element. Messwerte und JSON beziehen sich auf die Auswahl, der Screenshot zeigt alle aktiven Elemente.

Mit **`/foreverui gamepad`** oder **Aktionsleisten → Variante → Gamepad · Nativer Gesamtzustand** lädst du die sichtbaren Gamepad-Leisten mitsamt Tastensymbolen und Seitenanzeige als ein Element. Aktiviere dafür die Gamepad-UI in WoW und schließe die Tastenbelegung. Der Befehl funktioniert außerhalb des Kampfes und ändert keine Eingabeeinstellungen. Wenn nur die Gamepad-Leiste sichtbar ist, wählt auch **Nativer Gesamtzustand** diese Ansicht. Über **Frame-Baum** untersuchst du die einzelnen Leisten, mit **Neu vermessen** aktualisierst du die Ansicht.

Wähle **Aktionsleisten → Variante → ActionBar-Module**. Die bisherigen isolierten ActionBar-Varianten bleiben auswählbar. Jedes Häkchen schaltet einen Baustein unabhängig ein oder aus. In der Startansicht folgen auf zwölf Aktionsplätze das Mikromenü, der Schlüsselbund und die Taschen mit Rucksack. Die XP-Leiste liegt über dieser Reihe, sofern der Client Erfahrung anzeigt. Bei Maximalstufe oder gesperrtem XP-Gewinn entfällt sie. Feste XP-Beispiele bleiben unabhängig davon abrufbar. Die beiden Greifen schließen sie links und rechts ab. ActionBar 2 und 3 liegen bei zugeschalteten Modulen nebeneinander über der XP-Leiste. Die Seitenumschaltung sitzt links der Hauptleiste. Beim Entfernen eines Bausteins rücken die übrigen zusammen. Das Studio zeichnet die Menü- und Taschensymbole aus den installierten WoW-Texturen. Das Charakterporträt, die angelegten Taschen und die Aktionssymbole kommen aus den Client-APIs. **Neu vermessen** aktualisiert diese Ansicht. Der JSON-Export enthält die Schalter unter `sample.modules`.

Die Menütransparenz startet bei 0 %. **Menütransparenz** und **Hintergrundtransparenz** lassen sich unabhängig zwischen 0 und 100 % einstellen. Das vollständig transparente Menü lässt sich mit Esc, F8 oder dem halbtransparenten Button zurückholen.

## Auflösung simulieren

Unter **Auflösung** stehen **Nativ** (Startwert), **1080p** (1920 × 1080), **1440p** (2560 × 1440) und **4K UHD** (3840 × 2160) zur Wahl. Die Simulation passt die 16:9-Fläche mittig in den verfügbaren Vorschauplatz ein. Raster, Messwerte und JSON verwenden die Pixel der Zielauflösung mit dem Ursprung oben links auf dieser Fläche. Bei gleicher UI-Skala belegt ein Element denselben Anteil der simulierten Bildhöhe. Seine Pixelmaße verdoppeln sich von 1080p zu 4K.

Im JSON enthält `simulation` den gewählten Modus, `previewResolution` die Messfläche und `screenResolution` die tatsächliche Clientauflösung. Die Screenshot-Funktion nimmt das laufende WoW-Fenster in dessen tatsächlicher Auflösung auf. Bei Simulation enthalten `captureViewport` und `captureRange` die physische Fläche bzw. die halboffenen Bildschirmgrenzen. Die Alpha-Auswertung verwendet dann `screenPx`. `previewOriginPx` bezeichnet stets den physischen Vorschauursprung.

## Karten

| Element | Enthaltene Referenz und Zustände |
| --- | --- |
| PlayerFrame | Volle und teilgefüllte Balken, Wut, Energie, Fokus, Runenmacht, Allianz- und Horde-PvP, Kampf, Bedrohung, Ausruhen, Leitung und Guide sowie Prozent- und Zahlenwerte. |
| TargetFrame | Angetappt, Elite, freundlich, neutral, feindlich, selten, Boss, Ziel des Ziels, unbekannte Stufe, leichtes Ziel, schwacher Gegner ohne Mana, beide PvP-Fraktionen, Gruppenleitung und Balkentexte. Reaktionsfarben fester Zustände sind Beispielwerte. Die native Erfassung liest die tatsächliche Einfärbung. |
| Minimap | Gesamtansicht, Kompassrahmen, Drehmodus bei 0°, Post und Beispielkoordinaten, Zoomtasten und Kopfzeile unten. Die Karte selbst bleibt ortsabhängig und kann bei nur einem erlaubten Kartenwidget fehlen. |
| Quest Tracker | Eingeklappt, eine Zielzeile oder zwei Quests mit langem deutschem Beispieltext und Fortschrittsbalken. |
| Action Bars | Horizontal und vertikal mit 6 oder 12 Plätzen, Angriffssymbol, 6 × 2 und 4 × 3 sowie Module mit verfügbaren Tastenkürzeln, aktiven Aktionen, Nutzbarkeit, Ladungen, Aktionsnamen, Ausrüstungsmarkierung und normalen Cooldowns. |
| XP-Leiste | Tastatur, Gamepad, Erholungsbereich, Ruf, Maximalstufe mit verfolgtem Ruf und Ruf über XP. Fehlen beide Leisten im Spiel, meldet die native Ansicht dies ohne Ersatzgrafik. |

**Nativer Gesamtzustand** ist bei PlayerFrame, TargetFrame, Minimap, Quest Tracker, Action Bars und XP-Leiste zusätzlich wählbar. Das Studio liest außerhalb des Kampfes die sichtbaren Blizzard-Kinder und Bildregionen des Originalelements und baut sie als passive Kopie im Studio auf. **Neu vermessen** erfasst den aktuellen Zustand erneut. Der TargetFrame wird bei Zielwechsel neu erfasst. Zum Vermessen eines ausgeblendeten Elements stehen die festen Beispielvarianten zur Verfügung.

Die Pixelwerte beziehen sich bei der Gesamtansicht auf die kopierbaren Regionen. Gesperrte Werte, aktive Cooldown-Effekte und andere fehlende Inhalte erscheinen unter `sample.omissions`. Das native Kartenwidget zeigt den aktuellen Ort. Ein reproduzierbarer Vergleich des Karteninhalts erfordert dieselbe Spielposition und Blickrichtung. Verwende für einen Vergleich mit Blizzards Standardlayout ein unverändertes HUD.

Alle Karten tragen **Nicht verifiziert**, bis ein direkter Aufnahmevergleich im passenden Client vorliegt. Die Studio-Objekte besitzen einen eigenen Elternframe. Die festen Einheitenbeispiele verwenden eigene Regionen und reproduzierbare Werte. Die modulare Aktionsleiste liest zusätzlich verfügbare Clientdaten. Im Kampf pausiert das Studio die Vorschau und stellt sie nach Kampfende wieder her.

## Koordinaten und JSON

Der Ursprung (0, 0) liegt oben links auf der Vorschaufläche. Das Pixelraster endet an deren gegenüberliegender Ecke. X wächst nach rechts und Y nach unten. Die Referenzbox umfasst die gezeichneten Teilregions-Rechtecke einschließlich ihrer transparenten Ränder. Separate Layout- und Maskenregionen sind messbar. Ihre Überstände vergrößern die Referenzbox nicht. `nativeFrameBounds` enthält zusätzlich die ursprüngliche Framefläche, beim PlayerFrame beispielsweise 232 × 100 UI-Einheiten.

Der Export enthält drei getrennte Darstellungen je Teilregion.

- `localUI` gibt die Geometrie relativ zur Referenzbox in unskalierten UI-Einheiten an.
- `normalized` setzt Breite und Höhe der Referenzbox auf eins. Für einen Anker ab WoW-TOPLEFT gilt `dx = u × widthUI` und `dy = −v × heightUI`. Außen liegende Anker behalten ihre Werte.
- `previewPx` enthält ungerundete geometrische Pixelkoordinaten relativ zur Vorschau. `pixelRange` umschließt sie als halboffenen Bereich mit abgerundetem Minimum und aufgerundetem Maximum. Breite und Höhe sind die Differenzen der jeweiligen Grenzen.

Die Umrechnung nutzt die physische Client-Auflösung, Forevers 768 Basis-Einheiten in Y und die effektive Skala jeder Region. Beide Achsen werden gegen UIParent geprüft. Fällt die Prüfung aus, bleiben die lokalen Maße verfügbar. Beim Ein- oder Ausblenden des Gitters wird keine Geometrie verschoben. Die Einzelpixelstriche ab 150 % liegen am ausgewählten Anker. Sie liegen im gleichen physischen Raster wie die Lineale.

`anchors` enthält die Boxpunkte, `regions[].frameAnchors` die vom Client gemeldeten Anker. `layoutAnchor` liefert den Hauptanker, `layoutAnchors` bei mehrseitiger Verankerung die vollständige Anordnung der Trackertexte und des mittleren Fortschrittsrahmens. `maskOwner` bezeichnet das maskierte Element. `protection` beschreibt rechteckige Reservierungsflächen. Ob ein Pixel innerhalb einer Textur sichtbar ist, lässt sich an der nativen Aufnahme überprüfen. Das Addon liest keine Bilddateien.

## Nachweise

Die [Quellen- und Build-Liste](SOURCES.md) dokumentiert die Adapter und den Stand der Abnahme. [Beispiel-JSON für alle Varianten](examples/profiles.json) zeigt das Exportformat mit ausdrücklich gekennzeichneten simulierten Layouts. Für Maße aus deiner eigenen Sitzung verwende den Export im Spiel.

## Offline-Lua-Testsuite

Die vollständige Offline-Prüfung (TOC-/XML-Validierung, `luac5.1`-Syntaxprüfung, Lua-5.1-Unit- & Integrationstests sowie Python-Tool-Tests) läuft lokal ohne WoW-Client:

- **Lua 5.1 installieren:**
  - Debian/Ubuntu: `sudo apt-get update && sudo apt-get install -y lua5.1`
  - macOS (Homebrew): `brew install lua@5.1`
  - Windows (Scoop): `scoop install lua51`
- **Komplette Testsuite starten:** `python3 tools/run_tests.py` (mit `--examples` werden zusätzlich die Beispielprofile in `examples/profiles.json` neu erzeugt).
- **Direkte Lua-Aufrufe:** `lua5.1 tests/unit.lua`, `lua5.1 tests/run.lua`, `lua5.1 tests/workspace.lua` und `lua5.1 tests/localization.lua`.

### Erneuter Quellenabgleich

Mit lokalen Checkouts der in SOURCES.md genannten Forever-Stände prüft dieser Aufruf den generierten Katalog, die Profilquellen, die Vorlagennamen und die Atlas-Testdaten. Der Bericht listet auch die Differenz zu Kethos Frame-Namen auf.

```sh
python3 tools/check_sources.py /pfad/wow-ui-source/Interface/AddOns /pfad/BlizzardInterfaceResources/Resources
```

## Releases

Der [Release-Ablauf](RELEASE.md) beschreibt den automatischen ZIP-Build für GitHub und den Upload für WoW Forever auf CurseForge.
