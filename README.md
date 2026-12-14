# MinekralexHubUi

Modulares Hub-UI für Roblox-Executor (getestet auf Delta-Basis, mobil und PC). Das Hub ist **ein einziges Script** mit den Tabs **Main** und **Universal**. Weitere Tabs kommen über Module, die per GitHub-Raw-Link nachgeladen werden.

## Inhalt

| Datei | Beschreibung |
|---|---|
| `MinekralexHubUi.lua` | Das Hub (UI, Modul-Loader, Universal-Tab) |
| `Grab.lua` | Modul: Teile greifen und um den Charakter kreisen lassen (Orbit) |
| `Players.lua` | Modul: ESP, Spectate, Teleport zu Spielern |
| `EventTrigger.lua` | Modul: Interaktive Parts feuern |
| `Combat.lua` | Modul: Interaktive Parts feuern |
| `CameraTools.lua` | Modul: Interaktive Parts feuern |

## Schnellstart

1. Lade die sechs Dateien in dein Repository hoch (z. B. Branch `main`).
2. Führe das Hub im Executor aus:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/MinekralexHubUi.lua"))()
```

3. Öffne im Hub den Tab **Main**, füge einen Raw-Link ein und tippe auf **Modul laden**:

```
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Grab.lua
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Players.lua
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/EventTrigger.lua
```

Normale GitHub-Links (`github.com/.../blob/...`) werden automatisch in Raw-Links umgewandelt. Geladene Module werden gespeichert (Ordner `MinekralexHub/modules.json`, falls der Executor `writefile` unterstützt) und beim nächsten Start automatisch wieder geladen.

## Das Hub

**Bedienung**
- Fenster verschieben: Titelleiste ziehen
- Ein-/Ausblenden: `RightShift` (PC) oder der runde **M**-Button (nach dem Minimieren, mobil)
- Schließen (X) entlädt das Hub samt aller Module

**Tab Main**
- URL-Feld und Button zum Laden von Modulen
- Liste der geladenen Module mit **Reload** und **Unload**
- Button zum kompletten Entladen des Hubs

**Tab Universal**
- WalkSpeed- und JumpPower-Slider (bleiben nach dem Respawn erhalten)
- Infinite Jump, Noclip, Fullbright, Anti-AFK
- Charakter zurücksetzen, Rejoin

## Module

### Grab

Teile (ungeankert) greifen, werfen oder im Orbit um den Charakter kreisen lassen.

- **Aktion:** `Greifen` oder `Orbit`
- **Modus:** `Tippen (Touch)` für Mobile, `Halten (Maus+Tool)` für PC
- **Touch-HUD** am rechten Bildrand: Distanz bzw. Radius ändern, Wurf, Ablegen, Stopp
- Greifen: Distanz, Wurfkraft, Reichweite, optional Rotation folgt Kamera
- Orbit: Radius, Geschwindigkeit, Höhe, maximale Teilezahl, gleichmäßige Verteilung
- Beim Unload werden Tool, Constraints und Teile-Eigenschaften zurückgesetzt

### Players

- **ESP:** Highlight und Namensschild mit Distanz, Teamfarben, maximale Entfernung
- **Ziel wählen:** vorheriger / nächster / nächster in der Nähe
- **Spectate:** Kamera folgt dem Ziel (auch nach dessen Respawn)
- **Teleport:** zum Ziel und zurück zur alten Position

## Eigene Module schreiben

Ein Modul ist ein normales ModuleScript-Format: Es gibt eine Tabelle zurück und besitzt eine `Init`-Funktion. Das Hub übergibt dabei die standardisierte Schnittstelle.

```lua
local Combat = {}
Combat.Name = "Combat"                 -- optional, sonst der Dateiname

function Combat.Init(Hub)              -- auch Load oder Build werden erkannt
    local tab = Hub:CreateTab("Combat")

    tab:AddSection("Einstellungen")
    tab:AddToggle("Aktiv", false, function(state) print("Aktiv:", state) end)
    tab:AddSlider("Reichweite", 5, 50, 15, function(v) print(v) end)
    tab:AddDropdown("Ziel", {"Nächster", "Niedrigste HP"}, "Nächster", function(o) print(o) end)

    -- Wird beim Unload automatisch getrennt:
    Hub:Connect(game:GetService("RunService").Heartbeat, function() end)

    -- Eigenes Aufräumen:
    Hub:OnUnload(function() end)
end

function Combat.Unload() end           -- optional

return Combat
```

Beide Schreibweisen funktionieren: `Combat.Init(Hub)` und `Combat:Init(Hub)`.

### Hub-Schnittstelle

| Funktion | Beschreibung |
|---|---|
| `Hub:CreateTab(name)` | Erstellt einen Tab (existiert er schon, wird er erweitert) |
| `Hub:Notify(text, dauer)` | Zeigt eine kurze Meldung |
| `Hub:Connect(signal, fn)` | Verbindung, die beim Unload automatisch getrennt wird |
| `Hub:OnUnload(fn)` | Cleanup-Callback beim Unload |
| `Hub:LoadModule(url)` | Lädt ein Modul von einer URL |
| `Hub:RegisterModule(tabelle, name)` | Registriert ein Modul direkt aus einer Tabelle |
| `Hub.Gui` | Das ScreenGui des Hubs (z. B. für eigene HUD-Elemente) |

### Tab-Elemente

| Funktion | Rückgabe |
|---|---|
| `tab:AddSection(text)` | – |
| `tab:AddLabel(text)` | `{Set(text)}` |
| `tab:AddButton(text, callback)` | – |
| `tab:AddToggle(text, default, callback)` | `{Set(bool), Get()}` |
| `tab:AddSlider(text, min, max, default, callback, step)` | `{Set(v), Get()}` |
| `tab:AddTextbox(text, placeholder, callback(text, enter))` | `{Set(t), Get()}` |
| `tab:AddDropdown(text, optionen, default, callback)` | `{Set(v), Get()}` |

Tipp: `Set(wert, true)` setzt den Wert, ohne den Callback auszulösen.

## Voraussetzungen

- Executor mit `loadstring` und `game:HttpGet` (z. B. Delta)
- Optional: `writefile`, `readfile`, `isfile`, `makefolder` für das automatische Laden gespeicherter Module
- Optional: `gethui` für ein besser geschütztes ScreenGui

## Hinweise

- Lade nur Module aus Quellen, deren Code du gelesen hast. Ein Modul läuft mit vollen Rechten im Executor.
- Die Nutzung von Script-Executors verstößt gegen die Roblox-Nutzungsbedingungen und kann zur Sperrung des Accounts führen. Nutzung auf eigene Gefahr.
- Das Projekt steht in keiner Verbindung zu Roblox Corporation.
