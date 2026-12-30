# Datenschutz in Forever UI Studio

[English](PRIVACY.md) · [Anleitung](README.md)

Diese Hinweise beschreiben den Entwicklungsstand. Die neuen Schutzfunktionen sind im veröffentlichten Paket 1.2.0 noch nicht enthalten.

Öffne **Ansicht → Datenschutz und Daten** oder gib `/foreverui datenschutz` ein. Die Einstellungen gelten kontoweit. Das Studio sendet keine Telemetrie, Messprofile oder Bilder an die Entwickler. Das Kopieren oder Hochladen von Dateien entscheidest du selbst.

## Einen Fehler melden

1. Nenne zunächst Version, Spiel-Build und die Schritte mit einer Beispielansicht.
2. Falls Geometrie benötigt wird, öffne **Support-JSON prüfen** im Inspektor oder Designer. Die Vorschau zeigt den gesamten Text, den du mit Strg+A und Strg+C kopieren kannst. Er enthält Build, Interface, Art der Ansicht, lokale Maße und Anker mit neutralen IDs wie `e1`. Auch ein ungewöhnliches Layout kann wiedererkennbar sein. Dieses Format ist für den Support bestimmt und lässt sich nicht als Design importieren.
3. **Geschützte Vorschau** zeigt die maskierte Ansicht, ohne eine Datei anzulegen. Esc oder ein Klick beendet sie. Prüfe vor dem Teilen die gesamte Bildfläche und die Metadaten der tatsächlichen Datei.
4. Verwende für ein öffentliches GitHub-Issue nur die benötigten Ausschnitte. Behalte Kontopfade, die Datei `ForeverUIStudio.lua`, vollständige Exporte und Skycode-Pakete für dich. Bereits veröffentlichte Anhänge können von anderen kopiert worden sein.

## Bildschirm und Dateien

**Screenshots schützen** ist standardmäßig aktiv. Beim Studio-Button **Screenshot** deckt das Addon den Spielhintergrund ab und blendet kopierte Texte einschließlich Spieler- und Zielnamen, erkannte Porträts und die Minikarte aus. Die Originalframes bleiben unberührt. Andere Einblendungen und in Texturen eingebettete Schrift können sichtbar sein. Die Druck-Taste, externe Aufnahmeprogramme und das Ausblenden der Bedienung mit F8 haben keinen eigenen Schutz durch das Studio.

**Alpha-Paar S/W** und **Skycode** brauchen unveränderte Pixel. Bei aktivem Schutz erfordern sie vor jeder Aufnahmefolge eine einmalige Freigabe. Die Originalbilder können Namen enthalten. WoW speichert sie im Screenshot-Ordner. Das Offline-Werkzeug erzeugt für das lokale Paket neue PNG-Dateien aus den RGB-Werten, auch für das optionale Vergleichsbild. Eingebettete Autorenfelder und Quelldateinamen werden dabei nicht übernommen. Sichtbare Inhalte bleiben erhalten. Die Prüfsummen im Bericht beziehen sich auf die neuen Dateien.

**JSON kopieren**, **Design JSON**, Lua-Code und die Offline-Extraktion enthalten vollständige Daten. Dazu können Namen, Ressourcenpfade, Zeitstempel, Bildschirmauflösung, installierte Addons, Aktionszustände und angezeigte Tastenbelegungen gehören. Die Dateinamen exportierter Designs beruhen auf den Layoutnamen.

## Lokale Daten verwalten

WoW schreibt `ForeverUIStudioDB` beim Ausloggen oder nach `/reload` für alle Charaktere des Kontos in die SavedVariables. Andere lokal aktive Addons können auf globale Lua-Tabellen zugreifen.

- Das Studio merkt sich Ansicht, Favoriten, bis zu 24 zuletzt verwendete Elemente, Hilfslinien und Kürzel. Geladene Quellen inklusive eigener Frame-Pfade sind für die Wiederherstellung von Projekten und Layouts nötig. **Suchtexte und Frame-Eingabe merken** ist anfangs aus. Einschalten speichert zusätzlich die Eingabefelder im Projekt und den zuletzt geladenen Frame-Pfad in den Einstellungen.
- Der letzte nichtleere Entwurf und der vorige Arbeitsstand beim Laden eines Projekts werden standardmäßig gesichert. Schalte die automatische Sicherung aus, um neue Kopien zu verhindern. Bestehende Daten bleiben separat löschbar. Ältere Projekte behalten ihre bisherigen Inhalte bis zum Überschreiben oder Löschen.
- Unter **Kontoweite Daten** wählst du Kategorie und Eintrag. **Eintrag löschen** oder **Kategorie leeren** erfordert einen zweiten Klick. Die Kategorien bleiben getrennt. Prüfe bei Bedarf auch Schnappschüsse, S/W-Paare, Skycode-Serien, Komponenten, Entwurf und vorigen Arbeitsstand. Es gibt keine automatische Löschfrist. Neue Bearbeitungen können erneut einen Entwurf erzeugen.
- Für einen vollständigen lokalen Reset WoW schließen und nur `ForeverUIStudio.lua` und ggf. `ForeverUIStudio.lua.bak` aus `WTF/Account/<Konto>/SavedVariables/` in einen privaten Sicherungsordner verschieben. Entferne nicht mehr benötigte Sicherungen, Screenshots und Exporte separat.

## Andere Dienste

Addon Gazette erhält lokal Versionshinweise. Bei aktiviertem BetterBlizzFrames kann das Studio Darstellungseinstellungen, Version und sichtbare Spieler- oder Zielansichten verwenden. GitHub und CurseForge verarbeiten bei der Bereitstellung des Addons Paket und Versionsdaten. Für Downloads und öffentliche Beiträge gelten die jeweiligen Hinweise von [GitHub](https://docs.github.com/de/site-policy/privacy-policies/github-general-privacy-statement) und [CurseForge](https://www.curseforge.com/).
