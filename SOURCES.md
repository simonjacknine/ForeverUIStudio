# Quellen und Abnahme

| Quelle | Build | Verwendeter Stand |
| --- | --- | --- |
| FrameXML und Lua, Branch forever | 1.60.1.71139 | [Gethe, d9c22e3](https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59) |
| Atlanten, Ressourcen, Templates, APIs und Interface-Nr. | 1.60.1.71139 · Interface 16001 | [Ketho, bac2728](https://github.com/Ketho/BlizzardInterfaceResources/tree/bac27281b3eefc8d1cce526c96ad63a2039d41ad) |
| Vergleich der verwendeten UI-Quellen auf forever | 1.60.1.71346 | [Gethe, 733304d](https://github.com/Gethe/wow-ui-source/tree/733304ddcbc8d5253be566457fd2e95f59985d76) |

Die Modul-TOCs im Forever-Zweig laden in Camelot (Projekt-ID 18) teils gemeinsam genutzte Familien-Dateien aus Verzeichnissen namens `Mainline`, teils eigene Überschreibungen aus `Camelot`. Maßgeblich sind die Ladedirektiven in diesem Zweig. Zwischen den beiden aufgeführten Gethe-Commits blieben die für die Karten verwendeten XML- und Lua-Dateien identisch. Für 71346 liegt hier kein eigener Atlas-Dump vor. Das Addon prüft Projekt (18), Interface (16001), referenzierte Vorlagen und Atlanten im laufenden Client. Ein anderer Client oder eine abweichende Interface-Nummer erhält den Status „Nicht verfügbar“; ein unbekannter Build innerhalb von Forever 1.60.1 bleibt nutzbar und wird im Hinweis sowie im JSON-Export als unbestätigter Build markiert.

## Zuordnung

Alle Pfade der folgenden Tabelle beginnen unter `Interface/AddOns/` im Gethe-Stand. Jeder JSON-Export enthält die Commit-Links und die zugehörigen Adapterpfade. Die Atlasauflösung erfolgt bei der Anzeige durch `C_Texture.GetAtlasInfo`. Das vermeidet eine Verwechslung der generischen, C60- und hochauflösenden Blätter mit gleichnamigen Einträgen. Im Dump stehen die Ressourcen unter `Resources/AtlasInfo.lua`, die verfügbaren Vorlagen unter `Resources/Templates.lua`.

| Referenz | Maßgebliche Dateien und Befund |
| --- | --- |
| PlayerFrame | `Blizzard_UnitFrame/Mainline/PlayerFrame.xml`, `Camelot/PlayerFrame.lua` und `Camelot/PlayerFrameTemplates.xml`. Native Framefläche 232 × 100, Porträt 60 × 60 bei (24,19), Gesundheit 124 × 20 bei (87,43), Mana 124 × 10 bei (87,61). Kreis und Leveltext nutzen die nativen Teilvorlagen. Der Hauptframe erbt SecureUnitButtonTemplate. |
| TargetFrame | `Blizzard_UnitFrame/Mainline/TargetFrame.xml` und `TargetFrame.lua`, `Camelot/TargetFrame.lua`, `TargetFrameTemplates.xml` und `TargetFrameUtils.lua`. Porträt 58 × 58, Zielressourcen und Masken mit eigenen Ankern. Elite verwendet den Gold-Atlas bei TOPRIGHT (0,+1). Der angetappte Zustand färbt Porträt und Reaktionsfläche grau. |
| Porträt-Beispieldaten | `Blizzard_CharacterCreate/Camelot/Blizzard_CharacterCreate.lua`, Funktion `GetDruidCatModelInfo`. Beide Beispiele verwenden die dort belegte Display-ID 892. Name und Zahlen sind feste Testdaten. Quest 182, Kreatur 706 und der Angriff mit Zauber-ID 6603 stehen in Blizzard_NewPlayerExperience/Camelot/Blizzard_TutorialData.lua. Der Zähler ist ein fester Beispielwert. Ein Wowhead-/WoWHated-MCP stand für diesen Auftrag nicht zur Verfügung. |
| Minimap | `Blizzard_Minimap/Mainline/Minimap.xml`, `Camelot/Minimap.lua`. Der Modus „fixed“ setzt den Kompassrahmen auf seine tatsächlich aufgelöste Atlasgröße. Das getrennte Kartenfenster misst 198 × 198. Gebietskopf, Tracking, Kalender und Addon-Zähler folgen den Camelot-Templates. Der Renderer wird nur an einer neuen privaten Karteninstanz konfiguriert. |
| Quest Tracker | `Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerModule.xml`, `Blizzard_ObjectiveTrackerModule.lua`, `Blizzard_ObjectiveTrackerBlock.lua`, `Blizzard_ObjectiveTrackerShared.xml` und `Blizzard_ObjectiveTrackerFonts.xml`. Hauptkopf, Modulkopf und Zielzeile verwenden die nativen Templates. Die erste Modulposition liegt bei 38 UI-Einheiten unter dem oberen Rand (BASE_TOP_PADDING in Blizzard_ObjectiveTrackerContainer.lua). Die lokale Kopie deaktiviert Klicks und Hyperlinkaktionen. |
| Action Bars | `Blizzard_ActionBar/Shared/ActionBar.lua`, `Shared/MultiActionBars.xml`, `Mainline/ActionButtonTemplate.xml` und `Mainline/ActionButtonOverrides.lua`. 45 × 45 pro Slot. Ohne Leistenverzierung stehen Hintergrund und der 51 × 51 große normale Rahmen separat am Slot. |
| XP-Leiste | `Blizzard_StatusTrackingBar/Camelot/StatusTrackingBarConstants.lua`, `Mainline/StatusTrackingManagerOverrides.lua`, `ExpBarOverrides.lua`, `StatusTrackingBar.xml` und `StatusTrackingBarTemplate.xml`. Container 1192 × 17 bzw. 596 × 17, innere Leiste jeweils drei Einheiten kleiner. Die Trenner verwenden StatusBarDividerTemplate und PixelUtil.SetPoint. |
| Messung | `Blizzard_SharedXML/PixelUtil.lua`, `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua` und `SimpleRegionAPIDocumentation.lua`. Erst Umrechnung der Region in den gemeinsamen Koordinatenraum, dann Subtraktion des Vorschauursprungs. |

## Abnahmestand

**Statisch geprüft.** Die geladenen Quellen, Build-Zuordnung, Ressourcen der Atlas-Testdaten, Manifestreihenfolge und das XML der isolierten XP-Regionen wurden geprüft. Das Addon enthält keine externen Bilddateien. Die sicherheitsrelevanten Original-HUD- und Button-Templates werden für die Vorschau nicht instanziiert.

**Automatisiert getestet.** Der Test lädt die Lua-Dateien in TOC-Reihenfolge. Er führt alle 21 Varianten (15 definierte Beispiele und sechs Erfassungen modellierter nativer Bäume), Messung und Export über ein lokales Modell der WoW-Regions-API aus. Die 126 Geometriefälle kombinieren 75/100/150 % mit globalen Skalen von 1 und 0,72. Geprüft werden unter anderem Zentrierung, Vorzeichen, Skalierung, halboffene Grenzen und stabile normalisierte Koordinaten nach Positionswechsel. Weitere Prüfungen betreffen den Slash-Einstieg, Farbumschaltung, Screenshot ohne Bedienelemente und Gitter, Kampfwechsel, ungültige Kalibrierung, fehlenden Atlas, nicht erstellbaren zweiten Kartenrenderer und unbekannten Build. Für die sechs nativen Ansichten werden erneute Erfassung, Wiederverwendung privater Widgets und der isolierte Ausfall eines gesperrten Kindes geprüft. Schriftmaße, implizite XML-Anker und die Rasterung nativer Trenner im Modell sind vereinfachte Testdaten.

**Offene Client-Abnahme.** In der Cloud standen weder ein spielbarer Forever-Client noch passende Referenzaufnahmen zur Verfügung. Für keine Karte liegen ein Ingame-Ladetest, ein Vergleich der sichtbaren Kontur, eine gemessene Pixelabweichung oder eine visuelle Freigabe vor.

Für die Abnahme je Karte im Zielbuild:

1. Build, Bildschirmauflösung, UI-Skala, Sprache, Variante und relevante HUD-Einstellungen festhalten. Das unveränderte native Element im entsprechenden Zustand aufnehmen.
2. Das Studio bei 100 % aufnehmen. Denselben Hintergrund und soweit möglich dieselben Beispielwerte verwenden. Rahmen, Masken, Schrift, Ebenen und Ausrichtung vergleichen. Abweichende Porträtinhalte getrennt bewerten.
3. Die halboffenen Pixelbereiche im Export an der nativen Bilddatei nachmessen. Transparente Atlasränder, runde Ausschnitte und maskierte Balken können die sichtbare Kontur gegenüber dem Rechteck verkleinern. Die tatsächliche Differenz pro Kante mit dem Bild dokumentieren.
4. Bei 75 % und 150 % sowie einer zweiten globalen UI-Skala wiederholen. Normalisierte Geometrie, Farbwechsel, Screenshotmodus und die unveränderte Position der echten HUD-Frames kontrollieren. Für XP-Trenner die native Rundung durch PixelUtil separat protokollieren.
