# Update-Protokoll – MinekralexHubUi

Alle wichtigen Änderungen am Hub. Neueste Version oben.

## v1.6

### Neu
- Hex-Eingabefeld in jedem Farbwähler (`#RRGGBB` oder `R,G,B`)
- Versionsnummer an einer einzigen Stelle: `HUB_VERSION` am Anfang des Scripts

### Geändert
- Updater: keine `version.txt` mehr nötig. Die Version wird direkt aus dem Script gelesen, das unter `ScriptUrl` liegt (`VersionUrl` ist optional)
- Erststart-Dialog: kleinere Vorlagen-Karten und mehr Platz für die Farbwähler bei „Benutzerdefiniert“

### Behoben
- Farbschema „Benutzerdefiniert“ konnte hängen bleiben, wenn zwei abgeleitete Farben gleich waren. Abgeleitete Farben werden jetzt auf 8 Bit gerundet und sind immer paarweise verschieden

## v1.5

### Neu
- Farbschemata: 3 Vorlagen und „Benutzerdefiniert“ (je 3 Farben), Auswahl beim ersten Start
- Alle Daten (Farbschema, GitHub-Links, Einstellungen, Waypoints) in `minekralexhub.json`
- Ordner `modules/`: jedes Modul hat eine eigene Datei `modules/[Modulname].json`
- Modul-API: `api.Version`, `api.SchemeColor1..3`, `api.SaveData(t)`, `api.LoadData()`

### Geändert
- Module brauchen jetzt einen Namen (`Module.Name`) und eine Init-Funktion (`Module.Init`)

## v1.4

### Neu
- WalkSpeed/JumpPower werden gegen Resets der Spiele gehalten
- Rejoin in denselben Server (mit Fallback auf neuen Server)
- ColorPicker (Akzentfarbe live änderbar, wird gespeichert)
- Dropdown: `Refresh()`, Multi-Select, Spieler-Dropdown
- Separator und Paragraph (wächst automatisch), `AddLabel` wächst jetzt auch
- Einklappbare Sections
- Suchfeld über der Tab-Liste (ab 6 Modul-Tabs)
- Waypoints mit eigenen Namen, einzeln löschbar
- Fenster-Animation beim Öffnen/Schließen
- Hub-Updater (Version von GitHub prüfen)
- Open-Button verschiebbar (Position wird gespeichert)
