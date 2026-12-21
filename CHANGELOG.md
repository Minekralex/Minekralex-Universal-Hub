# Update-Protokoll – MinekralexHubUi

Alle wichtigen Änderungen am Hub. Neueste Version oben.

## v1.8

### Neu
- Globale Suche: durchsucht nicht mehr nur Tab-Namen, sondern alle Toggles, Slider, Dropdowns, Buttons, Labels und Sections über alle Tabs hinweg. Ein Treffer springt direkt zur Stelle (öffnet den Tab, klappt eingeklappte Sections auf, scrollt hin und hebt das Element kurz farblich hervor)

### Geändert
- Suchfeld ist jetzt immer sichtbar (vorher erst ab 6 Modul-Tabs)

### Behoben
- Fenster- und M-Button-Ziehen deutlich glatter: Ruckeln beim Start und das Zurückspringen beim Loslassen behoben, dazu ein sanftes Nachlaufen der Position statt direkter 1:1-Übernahme der Touch-Events

## v1.7

### Neu
- Hub-Fenster verschiebbar (PC und Mobile): an der Titelleiste ziehen, die Position wird gespeichert
- Eingeklappter Open-Button „M“ ist jetzt auf PC und Mobile verschiebbar, bleibt im Bildschirm und merkt sich seine Position (Ziehen = verschieben, Tippen = öffnen)
- Button „Fenster zurücksetzen (Position)“ im Main-Tab setzt Fenster und „M“-Button zurück

### Geändert
- Das Fenster passt sich kleinen Bildschirmen an und bleibt immer erreichbar (die Titelleiste kann nicht mehr aus dem Bild gezogen werden)
- Robusteres Touch-Ziehen: Die Bewegung wird als Differenz berechnet und funktioniert auch, wenn der Executor Touch-`InputObject`s neu erzeugt
- Beim Ziehen eines Farbwählers wird die UI gedrosselt umgefärbt (etwa 16-mal pro Sekunde), was auf Mobile das Ruckeln beseitigt

### Behoben
- Benutzerdefinierte Farben funktionierten auf Mobile nicht zuverlässig. Die Touch-Koordinaten (mit oder ohne GUI-Inset) werden jetzt beim ersten Antippen automatisch kalibriert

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

#### Modul-Vorlage

```lua
local Module = {Name = "MeinModul"}

function Module.Init(api)
    local data = api.LoadData()      -- Tabelle (leer, falls noch nichts gespeichert)
    local tab = api:CreateTab("Mein Tab")
    -- ...
    api.SaveData(data)
end

return Module
```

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
