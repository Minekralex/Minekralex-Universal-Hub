# MinekralexHubUi

Modulares Hub-UI für Roblox-Executor (getestet auf Delta-Basis, mobil und PC). Das Hub ist **ein einziges Script** mit den Tabs **Main** und **Universal**. Weitere Tabs kommen über Module, die per GitHub-Raw-Link nachgeladen werden.

Aktuelle Version: **1.7** (siehe [UPDATE-PROTOKOLL.md](UPDATE-PROTOKOLL.md))

## Inhalt

| Datei | Beschreibung |
|---|---|
| `MinekralexHubUi.lua` | Das Hub (UI, Modul-Loader, Farbschemata, Updater, Universal-Tab) |
| `UPDATE-PROTOKOLL.md` | Änderungen pro Version |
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

3. Beim ersten Start wählst du ein **Farbschema** (siehe [Farbschemata](#farbschemata)).
4. Öffne im Hub den Tab **Main**, füge einen Raw-Link ein und tippe auf **Modul laden**:

```
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Modules/Grab.lua
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Modules/Players.lua
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Modules/EventTrigger.lua
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Modules/Combat.lua
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Modules/CameraTools.lua
https://raw.githubusercontent.com/DEIN_USER/DEIN_REPO/refs/heads/main/Modules/GameExploits.lua
```

Normale GitHub-Links (`github.com/.../blob/...`) werden automatisch in Raw-Links umgewandelt. Geladene Module werden gespeichert und beim nächsten Start automatisch wieder geladen (nur wenn der Executor `writefile` unterstützt).

> Hinweis: `GameExploits.lua` lädt seine Scripts von einer festen URL im Repository (`SpecificGameExploits/`). Wenn du das Repository forkst, passe die Konstante `BASE` am Anfang der Datei an.

## Das Hub

### Bedienung

- **Fenster verschieben** (PC und Mobile): an der Titelleiste ziehen. Die Position wird gespeichert, und das Fenster bleibt immer im Bildschirm erreichbar. Auf kleinen Bildschirmen passt sich die Größe automatisch an.
- **Ein-/Ausblenden:** `RightShift` (PC) oder Minimieren (–) und danach der runde **M**-Button.
- **M-Button** (PC und Mobile): ziehen = verschieben, tippen = Hub öffnen. Die Position wird gespeichert.
- **Fenster zurücksetzen:** Button im Tab Main setzt Fenster und M-Button auf die Standardposition.
- **Schließen (X)** entlädt das Hub samt aller Module.

### Tab Main

- **Modul laden:** URL-Feld und Button zum Laden von Modulen
- **Geladene Module:** Liste mit **Reload** und **Unload**
- **Farbschema:** Vorlagen oder „Benutzerdefiniert" mit drei Farbwählern
- **Fenster:** Position zurücksetzen
- **Hub:** Updater (**Nach Updates suchen**, **Update installieren**) und **Hub komplett entladen**

### Tab Universal

- **Bewegung:** WalkSpeed- und JumpPower-Slider (werden gegen Resets der Spiele gehalten und bleiben nach dem Respawn erhalten), Infinite Jump, Noclip
- **Click TP:** Toggle. PC: `Strg` + Linksklick, Mobile: auf die Spielwelt tippen
- **Fly:** Toggle plus Speed-Slider (10–300). PC: WASD, `Space`/`E` hoch, `Shift`/`Q` runter. Mobile: Thumbstick plus ▲/▼-Buttons am Bildschirmrand. Es wird in Blickrichtung der Kamera geflogen, und Fly bleibt nach dem Respawn aktiv.
- **Custom Gravity:** Toggle plus Slider
- **Spieler:** Zu einem Spieler teleportieren (Dropdown mit Spielerliste)
- **Waypoints:** eigene Namen, einzeln löschbar, pro Spiel (PlaceId) gespeichert
- **Welt:** Fullbright
- **Part-Inspector:** Objekt anklicken (PC) bzw. antippen (Mobile) und Name, Klasse und Lua-Pfad anzeigen, mit Buttons zum Kopieren
- **Sonstiges:** Anti-AFK, Charakter zurücksetzen, Rejoin (gleicher Server, mit Fallback auf neuen Server) und Rejoin (neuer Server)

Die Tab-Liste links hat **Main** und **Universal** oben angeheftet. Darunter scrollen die Modul-Tabs, ab 6 Modul-Tabs mit Suchfeld.

## Farbschemata

Jedes Schema besteht aus **3 Farben**: Akzent, Hintergrund und Oberfläche. Alle weiteren Farben (Topbar, Sidebar, Text usw.) werden daraus abgeleitet.

- **Vorlagen:** Grün (Standard), Ozean, Sunset, Galaxy, Lava, Aurora
- **Benutzerdefiniert:** drei Farbwähler (HSV-Feld, Farbbalken und Hex-Eingabe `#RRGGBB` oder `R,G,B`). Die Änderung wird live angewendet und funktioniert auf PC und Mobile.
- Die Auswahl erfolgt beim ersten Start und kann jederzeit im Tab Main geändert werden.
- Module können das Schema auslesen und auf Änderungen reagieren (siehe [Modul-API](#hub-schnittstelle-api)).

## Gespeicherte Daten

Alles liegt im Executor-Workspace, sofern der Executor `writefile` unterstützt:

| Datei | Inhalt |
|---|---|
| `minekralexhub.json` | Farbschema, Modul-Links (Autoload), Fenster- und M-Button-Position, Waypoints |
| `modules/[Modulname].json` | Daten des jeweiligen Moduls (`api.SaveData` / `api.LoadData`) |

Daten aus älteren Versionen (Ordner `MinekralexHub/`) werden beim ersten Start übernommen.

## Updater

- Das Hub liest die Version direkt aus dem Script, das unter `ScriptUrl` liegt (am Anfang von `MinekralexHubUi.lua`, Tabelle `UPDATE`). Eine `version.txt` ist nicht nötig, `VersionUrl` ist optional.
- Mit `AutoCheck = true` wird beim Start automatisch geprüft.
- **Update installieren** lädt das neue Hub und startet es neu.
- Die Versionsnummer steht an genau einer Stelle: `HUB_VERSION` am Anfang des Scripts.
- Wenn du das Repository forkst, passe `ScriptUrl` an.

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
- Liste der unterstützten Spiele (aktuell: War Tycoon, $1000 Glass Bridge, Counterfeit Tycoon)
- Ein geladenes Script lässt sich nicht entladen. Zum Beenden hilft nur ein Rejoin.
- Neue Spiele trägst du in `PLACE_SCRIPTS` (Schlüssel: `game.PlaceId`) oder `UNIVERSE_SCRIPTS` (Schlüssel: `game.GameId`) ein.

## Eigene Module schreiben

Ein Modul gibt eine Tabelle zurück. **Pflicht** sind ein Name (`Module.Name`) und eine `Init`-Funktion. Das Hub übergibt dabei die Modul-Schnittstelle `api`.

```lua
local Example = {Name = "Example"}         -- Pflicht

function Example.Init(api)                 -- Pflicht (auch Load oder Build werden erkannt)
    local data = api.LoadData()            -- gespeicherte Daten (leere Tabelle, falls noch nichts da ist)
    local tab = api:CreateTab("Example")

    tab:AddSection("Einstellungen")
    tab:AddToggle("Aktiv", data.Aktiv or false, function(state)
        data.Aktiv = state
        api.SaveData(data)
    end)
    tab:AddSlider("Reichweite", 5, 50, 15, function(v) print(v) end)
    tab:AddDropdown("Ziel", {"Nächster", "Niedrigste HP"}, "Nächster", function(o) print(o) end)

    -- Wird beim Unload automatisch getrennt:
    api:Connect(game:GetService("RunService").Heartbeat, function() end)

    -- Auf Farbschema-Änderungen reagieren:
    api:OnSchemeChanged(function(c1, c2, c3, schemeName) end)

    -- Eigenes Aufräumen:
    api:OnUnload(function() end)
end

function Example.Unload() end              -- optional

return Example
```

Beide Schreibweisen funktionieren: `Example.Init(api)` und `Example:Init(api)`.

### Hub-Schnittstelle (api)

`api` erbt alles vom Hub und liefert immer den aktuellen Wert.

| Funktion / Feld | Beschreibung |
|---|---|
| `api:CreateTab(name)` | Erstellt einen Tab (existiert er schon, wird er erweitert) |
| `api:Notify(text, dauer)` | Zeigt eine kurze Meldung |
| `api:Connect(signal, fn)` | Verbindung, die beim Unload automatisch getrennt wird |
| `api:OnUnload(fn)` | Cleanup-Callback beim Unload |
| `api:OnSchemeChanged(fn)` | `fn(farbe1, farbe2, farbe3, schemaName)` bei jedem Schemawechsel |
| `api.SaveData(tabelle)` | Speichert die Tabelle in `modules/[Modulname].json` |
| `api.LoadData(default)` | Liest die Daten (immer eine Tabelle, leer bzw. Kopie von `default`) |
| `api:AccentProp(obj, "Eigenschaft")` | Färbt die Eigenschaft in der Akzentfarbe und hält sie live aktuell |
| `api:BindAccent(obj, fn)` | Ruft `fn(farbe)` bei jeder Änderung der Akzentfarbe auf |
| `api:LoadModule(url)` | Lädt ein Modul von einer URL |
| `api:RegisterModule(tabelle, name)` | Registriert ein Modul direkt aus einer Tabelle |
| `api.Version` | Hub-Version (z. B. `"1.7"`) |
| `api.SchemeColor1`, `api.SchemeColor2`, `api.SchemeColor3` | Die drei Farben des aktuellen Schemas |
| `api.SchemeName` | Name des aktuellen Schemas |
| `api.Theme` | Abgeleitete Farben (`Accent`, `Background`, `Element`, `Text` usw.) |
| `api.Gui` | Das ScreenGui des Hubs (z. B. für eigene HUD-Elemente) |

### Tab-Elemente

| Funktion | Rückgabe |
|---|---|
| `tab:AddSection(text, startCollapsed)` | – (Sections sind einklappbar) |
| `tab:AddSeparator(text)` | – |
| `tab:AddLabel(text)` | `{Set(text)}` (wächst automatisch) |
| `tab:AddParagraph(titel, text)` | `{Set(text)}` (wächst automatisch) |
| `tab:AddButton(text, callback)` | – |
| `tab:AddToggle(text, default, callback)` | `{Set(bool), Get()}` |
| `tab:AddSlider(text, min, max, default, callback, step)` | `{Set(v), Get()}` |
| `tab:AddTextbox(text, placeholder, callback(text, enter))` | `{Set(t), Get()}` |
| `tab:AddDropdown(text, optionen, default, callback)` | `{Set(v), Get(), Refresh(optionen)}` |
| `tab:AddMultiDropdown(text, optionen, defaults, callback)` | wie Dropdown, der Callback erhält eine Liste der gewählten Werte |
| `tab:AddPlayerDropdown(text, callback, multi)` | Dropdown mit automatisch aktualisierter Spielerliste (ohne dich selbst) |
| `tab:AddColorPicker(text, default, callback(farbe))` | `{Set(farbe), Get()}` |

Tipp: `Set(wert, true)` setzt den Wert, ohne den Callback auszulösen.

## Voraussetzungen

- Executor mit `loadstring` und `game:HttpGet` (z. B. Delta)
- Optional: `writefile`, `readfile`, `isfile`, `makefolder` für das Speichern von Einstellungen, Farbschema, Modulen, Modul-Daten und Waypoints
- Optional: `gethui` für ein besser geschütztes ScreenGui
- Optional: `setclipboard` für die Kopier-Buttons des Part-Inspectors
- Für EventTrigger: `firetouchinterest`

## Hinweise

- Lade nur Module aus Quellen, deren Code du gelesen hast. Ein Modul läuft mit vollen Rechten im Executor.
- Die Nutzung von Script-Executors verstößt gegen die Roblox-Nutzungsbedingungen und kann zur Sperrung des Accounts führen. Nutzung auf eigene Gefahr.
- Das Projekt steht in keiner Verbindung zu Roblox Corporation.
