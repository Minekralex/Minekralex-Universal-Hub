# MinekralexHubUi

Modulares Hub-UI für Roblox-Executor (getestet auf Delta-Basis, mobil und PC). Das Hub ist **ein einziges Script** mit den Tabs **Main** und **Universal**. Weitere Tabs kommen über Module, die per GitHub-Raw-Link nachgeladen werden.

## Inhalt

| Datei | Beschreibung |
|---|---|
| `MinekralexHubUi.lua` | Das Hub (UI, Modul-Loader, Universal-Tab) |
| `Modules/Grab.lua` | Modul: Teile greifen, werfen und um den Charakter kreisen lassen (Orbit), inkl. „Alle losen Teile auswählen" |
| `Modules/Players.lua` | Modul: ESP, Spectate, Teleport zu Spielern |
| `Modules/EventTrigger.lua` | Modul: Touch-Parts (`TouchInterest`) und RemoteEvents auslösen |
| `Modules/Combat.lua` | Modul: Aimbot, Autoshoot, Auto-Dodge und weitere Kampf-Werkzeuge |
| `Modules/CameraTools.lua` | Modul: FOV, Freecam, Click-Teleport, FPS-/Ping-Anzeige, FPS-Boost |
| `Modules/GameExploits.lua` | Modul: lädt spielspezifische Scripts aus `SpecificGameExploits/` |

## Schnellstart

1. Lade die Dateien in dein Repository hoch (z. B. Branch `main`). Das Hub liegt im Hauptordner, die Module im Ordner `Modules/`.
2. Führe das Hub im Executor aus:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/MinekralexHubUi.lua"))()
```

3. Öffne im Hub den Tab **Main**, füge einen Raw-Link ein und tippe auf **Modul laden**:

```
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Modules/Grab.lua
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Modules/Players.lua
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Modules/EventTrigger.lua
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Modules/Combat.lua
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Modules/CameraTools.lua
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Modules/GameExploits.lua
```

Normale GitHub-Links (`github.com/.../blob/...`) werden automatisch in Raw-Links umgewandelt. Geladene Module werden gespeichert (Ordner `MinekralexHub/modules.json`, falls der Executor `writefile` unterstützt) und beim nächsten Start automatisch wieder geladen.

> Hinweis: `GameExploits.lua` lädt seine Scripts von einer festen URL im Repository (`SpecificGameExploits/`). Wenn du das Repository forkst, passe die Konstante `BASE` am Anfang der Datei an.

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
- **Bewegung:** WalkSpeed- und JumpPower-Slider (bleiben nach dem Respawn erhalten), Infinite Jump, Noclip
- **Fly:** Toggle plus Speed-Slider (10–300). PC: WASD, `Space`/`E` hoch, `Ctrl`/`Q` runter. Mobile: Thumbstick plus ▲/▼-Buttons am Bildschirmrand. Es wird in Blickrichtung der Kamera geflogen, und Fly bleibt nach dem Respawn aktiv.
- **Custom Gravity:** Toggle plus Slider
- **Waypoints:** 4 Slots zum Speichern und Teleportieren, pro Spiel (PlaceId) lokal gespeichert, falls der Executor `writefile` unterstützt
- **Welt:** Fullbright
- **Sonstiges:** Anti-AFK, Charakter zurücksetzen, Rejoin

## Module

### Grab

Teile (ungeankert) greifen, werfen oder im Orbit um den Charakter kreisen lassen.

- **Aktion:** `Greifen` oder `Orbit`
- **Modus:** `Tippen (Touch)` für Mobile, `Halten (Maus+Tool)` für PC
- **Touch-HUD** am rechten Bildrand: Distanz bzw. Radius ändern, Wurf, Ablegen, Stopp und **Alle**
- **Alle losen Teile auswählen** (Button im Tab und HUD-Button „Alle"): nimmt alle losen Teile in Reichweite ins Orbit auf, die nächsten zuerst, bis das Limit „Max. Teile" erreicht ist. Charaktere von Spielern werden übersprungen. Die Aktion wechselt dabei automatisch auf `Orbit`.
- Greifen: Distanz, Wurfkraft, Reichweite, optional Rotation folgt Kamera
- Orbit: Radius, Geschwindigkeit, Höhe, maximale Teilezahl, gleichmäßige Verteilung
- Beim Unload werden Tool, Constraints und Teile-Eigenschaften zurückgesetzt

### Players

- **ESP:** Highlight und Namensschild mit Distanz, Teamfarben, maximale Entfernung
- **Ziel wählen:** vorheriger / nächster / nächster in der Nähe
- **Spectate:** Kamera folgt dem Ziel (auch nach dessen Respawn)
- **Teleport:** zum Ziel und zurück zur alten Position

### EventTrigger

- **Touch-Trigger:** Parts oder ganze Models auswählen und deren `TouchInterest` feuern (Fire! oder Loop mit einstellbarem Intervall)
- **Ziel:** einzelner Part oder ganzes Model, per Tippen (Touch) oder Doppelklick (PC)
- **Filter:** Namensfilter (Standard `kill,slap,rainbow`) für den Modus „Ganzes Model"
- **Remote Events:** RemoteEvents per Namensfilter suchen, durchschalten und mit eigenen Argumenten feuern (Zahlen, `true`/`false`/`nil`, Text, `@player`, `@char`, `@root`), auch als Loop
- Touch-HUD für Mobile

### Combat

Kampf-Werkzeuge für Spiele mit Schusswaffen und Nahkampf. Alle Funktionen sind einzeln schaltbar.

- **Aimbot** mit Aktivierung per Halten oder Dauerbetrieb, FOV-Kreis, Smoothing, Prediction, Zielteil und Priorität, Wall-Check, Sticky Target
- **Filter:** Team, Freunde, ForceField-Spieler und Namen ignorieren
- **Rage-Modus** mit Auto-Fire und einstellbarer Schussrate
- **Autoshoot (Triggerbot)** mit Radius, Reaktionszeit und Schussrate
- **Visuals:** Zielmarkierung, Snapline, Crosshair
- **Fling:** Walk-Fling mit Stärke und Näheprüfung, optional Anti-Fling
- **Sonstiges:** Spinbot, Godmode (clientseitig), Hitbox Expander, Tool-Reach
- **Auto-Dodge:** weicht Projektilen und optional Nahkampf aus, mit Blickwinkel-Modus
- **Full-Auto-Modus** mit Flughöhe, Geschwindigkeiten und Stopp-Taste
- **Klick-Position:** eigene Position für `mouse1click` wählen und testen
- **Tasten (PC):** frei belegbare Tasten für Aimbot und Rage

### CameraTools

- **Info:** FPS- und Ping-Anzeige
- **Kamera:** FOV überschreiben, Zoom-Limit aufheben
- **Freecam:** PC mit WASD, `Space`/`E` hoch, `Ctrl`/`Q` runter und Rechtsklick zum Umsehen; Mobile mit Stick, ▲/▼-Buttons und Wischen. Der Charakter bleibt stehen.
- **Click-Teleport:** per Tippen (Touch) oder Klick (PC)
- **Performance:** FPS-Boost (Schatten und Effekte aus)
- Touch-HUD für Mobile

### GameExploits

- Zeigt PlaceId und GameId des aktuellen Spiels und ob dafür ein Script hinterlegt ist
- **Script für dieses Spiel laden** oder **Automatisch laden**
- Liste der unterstützten Spiele (aktuell: War Tycoon)
- Ein geladenes Script lässt sich nicht entladen. Zum Beenden hilft nur ein Rejoin.
- Neue Spiele trägst du in `PLACE_SCRIPTS` (Schlüssel: `game.PlaceId`) oder `UNIVERSE_SCRIPTS` (Schlüssel: `game.GameId`) ein.

## Eigene Module schreiben

Ein Modul ist ein normales ModuleScript-Format: Es gibt eine Tabelle zurück und besitzt eine `Init`-Funktion. Das Hub übergibt dabei die standardisierte Schnittstelle.

```lua
local Example = {}
Example.Name = "Example"               -- optional, sonst der Dateiname

function Example.Init(Hub)             -- auch Load oder Build werden erkannt
    local tab = Hub:CreateTab("Example")

    tab:AddSection("Einstellungen")
    tab:AddToggle("Aktiv", false, function(state) print("Aktiv:", state) end)
    tab:AddSlider("Reichweite", 5, 50, 15, function(v) print(v) end)
    tab:AddDropdown("Ziel", {"Nächster", "Niedrigste HP"}, "Nächster", function(o) print(o) end)

    -- Wird beim Unload automatisch getrennt:
    Hub:Connect(game:GetService("RunService").Heartbeat, function() end)

    -- Eigenes Aufräumen:
    Hub:OnUnload(function() end)
end

function Example.Unload() end          -- optional

return Example
```

Beide Schreibweisen funktionieren: `Example.Init(Hub)` und `Example:Init(Hub)`.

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
- Optional: `writefile`, `readfile`, `isfile`, `makefolder` für das automatische Laden gespeicherter Module und das Speichern der Waypoints
- Optional: `gethui` für ein besser geschütztes ScreenGui
- Für EventTrigger: `firetouchinterest`

## Hinweise

- Lade nur Module aus Quellen, deren Code du gelesen hast. Ein Modul läuft mit vollen Rechten im Executor.
- Die Nutzung von Script-Executors verstößt gegen die Roblox-Nutzungsbedingungen und kann zur Sperrung des Accounts führen. Nutzung auf eigene Gefahr.
- Das Projekt steht in keiner Verbindung zu Roblox Corporation.
