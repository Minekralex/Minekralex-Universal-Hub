--[[
    ╔══════════════════════════════════════════════╗
    ║                 MinekralexHubUi v1.8                 ║
    ║      Modulares Hub-UI  |  1 Script  |  Delta OK      ║
    ╚══════════════════════════════════════════════╝
]]

local HUB_VERSION = "1.8" -- einzige Stelle für die Versionsnummer (der Updater liest sie aus dem Script auf GitHub)

--------------------------------------------------------------------
-- KONFIGURATION (Updater)
--------------------------------------------------------------------
local UPDATE = {
    -- Optional. Nicht nötig: ohne VersionUrl wird die Version direkt aus ScriptUrl gelesen.
    VersionUrl = "",
    ScriptUrl  = "https://raw.githubusercontent.com/Minekralex/Minekralex-Universal-Hub/refs/heads/main/MinekralexHubUi.lua",
    AutoCheck  = true, -- beim Start automatisch prüfen (nur wenn eine URL gesetzt ist)
}

-- Doppel-Ausführung verhindern
local genv = (getgenv and getgenv()) or _G
if genv.MinekralexHub and genv.MinekralexHub.Destroy then
    pcall(function() genv.MinekralexHub:Destroy() end)
end

--------------------------------------------------------------------
-- Services
--------------------------------------------------------------------
local Players         = game:GetService("Players")
local UIS             = game:GetService("UserInputService")
local TweenService    = game:GetService("TweenService")
local RunService      = game:GetService("RunService")
local HttpService     = game:GetService("HttpService")
local Lighting        = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local GuiService      = game:GetService("GuiService")
local Workspace       = game:GetService("Workspace")
local LocalPlayer     = Players.LocalPlayer

--------------------------------------------------------------------
-- Theme
--------------------------------------------------------------------
local Theme = {
    Background = Color3.fromRGB(20, 21, 28),
    Topbar     = Color3.fromRGB(28, 30, 40),
    Sidebar    = Color3.fromRGB(24, 25, 34),
    Element    = Color3.fromRGB(34, 36, 48),
    ElementHi  = Color3.fromRGB(46, 49, 64),
    Accent     = Color3.fromRGB(84, 200, 110),
    Text       = Color3.fromRGB(235, 237, 245),
    SubText    = Color3.fromRGB(150, 155, 175),
    Danger     = Color3.fromRGB(220, 80, 80),
    Font       = Enum.Font.GothamMedium,
    FontBold   = Enum.Font.GothamBold,
}

local Scheme = {
    CustomName = "Benutzerdefiniert",
    Keys = {"Background", "Topbar", "Sidebar", "Element", "ElementHi", "Text", "SubText"},
    Presets = {
        {Name = "Grün",   Colors = {Color3.fromRGB(84, 200, 110), Color3.fromRGB(20, 21, 28), Color3.fromRGB(34, 36, 48)}},
        {Name = "Ozean",  Colors = {Color3.fromRGB(64, 156, 255), Color3.fromRGB(14, 22, 36), Color3.fromRGB(26, 40, 62)}},
        {Name = "Sunset", Colors = {Color3.fromRGB(255, 140, 66), Color3.fromRGB(28, 18, 20), Color3.fromRGB(54, 34, 36)}},
        {Name = "Galaxy", Colors = {Color3.fromRGB(168, 112, 255), Color3.fromRGB(22, 18, 32), Color3.fromRGB(40, 33, 60)}},
        {Name = "Lava",   Colors = {Color3.fromRGB(255, 82, 64),   Color3.fromRGB(26, 15, 15), Color3.fromRGB(52, 30, 28)}},
        {Name = "Aurora", Colors = {Color3.fromRGB(0, 220, 190),   Color3.fromRGB(12, 24, 28), Color3.fromRGB(24, 46, 52)}},
    },
}

function Scheme.Find(name)
    for _, p in ipairs(Scheme.Presets) do
        if p.Name == name then return p end
    end
end

-- Kopie mit auf 8 Bit gerundeten Farben (verhindert Float-Drift beim Speichern/Vergleichen)
function Scheme.Copy(colors)
    local out = {}
    for i = 1, 3 do
        local c = colors[i]
        out[i] = Color3.fromRGB(math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
    end
    return out
end

function Scheme.ToTable(colors)
    local t = {}
    for i = 1, 3 do
        local c = colors[i]
        t[i] = {math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)}
    end
    return t
end

function Scheme.FromTable(t)
    if type(t) ~= "table" then return nil end
    local out = {}
    for i = 1, 3 do
        local c = t[i]
        if type(c) ~= "table" or type(c[1]) ~= "number" or type(c[2]) ~= "number" or type(c[3]) ~= "number" then
            return nil
        end
        out[i] = Color3.fromRGB(math.clamp(c[1], 0, 255), math.clamp(c[2], 0, 255), math.clamp(c[3], 0, 255))
    end
    return out
end

local function q8(c)
    return Color3.fromRGB(math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

-- Alle abgeleiteten Farben sind auf 8 Bit gerundet und paarweise verschieden.
-- Das ist nötig, weil das Umfärben der UI Farben per Wertevergleich zuordnet:
-- zwei gleiche Farben würden sonst vertauscht und das Schema "klemmt".
function Scheme.Derive(colors)
    local acc, bg, surf = q8(colors[1]), q8(colors[2]), q8(colors[3])
    local dark = (0.299 * bg.R + 0.587 * bg.G + 0.114 * bg.B) < 0.5
    local pole = dark and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
    local out = {
        Accent     = acc,
        Background = bg,
        Sidebar    = q8(bg:Lerp(surf, 0.3)),
        Topbar     = q8(bg:Lerp(surf, 0.6)),
        Element    = surf,
        ElementHi  = q8(surf:Lerp(pole, 0.08)),
        Text       = dark and Color3.fromRGB(235, 237, 245) or Color3.fromRGB(25, 27, 35),
        SubText    = dark and Color3.fromRGB(150, 155, 175) or Color3.fromRGB(95, 100, 120),
    }
    local taken = {[Theme.Danger] = true}
    local order = {"Accent", "Background", "Element", "Text", "SubText", "ElementHi", "Topbar", "Sidebar"}
    for _, k in ipairs(order) do
        local c = out[k]
        local n = 0
        while taken[c] and n < 40 do
            n += 1
            local r, g, b = math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)
            c = Color3.fromRGB(r, g, b < 255 and b + 1 or b - 1)
        end
        taken[c] = true
        out[k] = c
    end
    return out
end

--------------------------------------------------------------------
-- Helfer
--------------------------------------------------------------------
local Hub = {
    Name        = "MinekralexHubUi",
    Version     = HUB_VERSION,
    SchemeName  = "",   -- wird beim Laden der Config gesetzt
    SchemeColor1 = Color3.new(), SchemeColor2 = Color3.new(), SchemeColor3 = Color3.new(),
    _schemeListeners = {},
    Tabs        = {},   -- [name] = Tab
    TabOrder    = {},
    Modules     = {},   -- [name] = Record
    Theme       = Theme,
    _conns      = {},
    _stoppers   = {},   -- Aufräum-Funktionen für Destroy()
    _tabCounter = 0,
    _noSave     = false,
}

local function Create(class, props, children)
    local obj = Instance.new(class)
    local parent
    for k, v in pairs(props or {}) do
        if k == "Parent" then parent = v else obj[k] = v end
    end
    for _, c in ipairs(children or {}) do c.Parent = obj end
    if parent then obj.Parent = parent end
    return obj
end

local function Corner(r) return Create("UICorner", {CornerRadius = UDim.new(0, r or 6)}) end
local function Padding(p)
    return Create("UIPadding", {
        PaddingTop = UDim.new(0, p), PaddingBottom = UDim.new(0, p),
        PaddingLeft = UDim.new(0, p), PaddingRight = UDim.new(0, p),
    })
end
local function Stroke(color, thickness)
    return Create("UIStroke", {
        Color = color, Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

local function Tween(obj, props, t, style, dir)
    TweenService:Create(obj, TweenInfo.new(t or 0.15, style or Enum.EasingStyle.Quad,
        dir or Enum.EasingDirection.Out), props):Play()
end

local function Safe(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, err = pcall(fn, ...)
    if not ok then warn("[MinekralexHub] Fehler: " .. tostring(err)) end
    return ok, err
end

Hub.Create, Hub.Tween, Hub.Safe = Create, Tween, Safe

function Hub:Connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(self._conns, c)
    return c
end

local function hasFS()
    return type(writefile) == "function" and type(readfile) == "function"
        and type(isfile) == "function"
end

local function toHex(c)
    return string.format("#%02X%02X%02X",
        math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end
local function toRgbString(c)
    return string.format("rgb(%d,%d,%d)",
        math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

--------------------------------------------------------------------
-- Akzentfarben-Registry (für Live-Änderung per ColorPicker)
--------------------------------------------------------------------
local AccentBinds = {}
local function BindAccent(obj, fn)
    table.insert(AccentBinds, {Obj = obj, Fn = fn})
end
local function AccentProp(obj, prop)
    obj[prop] = Theme.Accent
    BindAccent(obj, function(c) obj[prop] = c end)
    return obj
end
-- auch für Module nutzbar: api:AccentProp(obj, "BackgroundColor3")
function Hub:BindAccent(obj, fn) BindAccent(obj, fn) end
function Hub:AccentProp(obj, prop) return AccentProp(obj, prop) end

--------------------------------------------------------------------
-- Konfiguration
--   /MinekralexHub/data.json                 -> Farbschema, GitHub-Links, Einstellungen, Waypoints
--   /MinekralexHub/modules/[Modulname].json  -> Daten der einzelnen Module (api.SaveData / api.LoadData)
--------------------------------------------------------------------
local HUB_DIR         = "MinekralexHub"
local CONFIG_FILE     = HUB_DIR .. "/data.json"
local MODULES_DIR     = HUB_DIR .. "/modules"
local OLD_CONFIG_FILE = "minekralexhub.json" -- alt, nur zur Übernahme
local OLD_MODULES_DIR = "modules"            -- alt, nur zur Übernahme
local LEGACY_DIR      = HUB_DIR              -- v1.4-Dateien liegen im selben Ordner
local Config      = {}
local FirstRun    = true            -- true, solange noch kein Farbschema gespeichert wurde

local function readJson(path)
    if not hasFS() then return nil end
    local ok, data = pcall(function()
        if isfile(path) then return HttpService:JSONDecode(readfile(path)) end
    end)
    if ok and type(data) == "table" then return data end
end

local function ensureFolder(path)
    if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder(path) then
        pcall(makefolder, path)
    end
end

local function ensureFolders()
    ensureFolder(HUB_DIR)     -- zuerst der Hauptordner
    ensureFolder(MODULES_DIR) -- dann der Unterordner
end

local function saveConfig()
    if not hasFS() then return end
    pcall(function()
        ensureFolders()
        writefile(CONFIG_FILE, HttpService:JSONEncode(Config))
    end)
end

do
    ensureFolders()
    local data = readJson(CONFIG_FILE) or readJson(OLD_CONFIG_FILE)
    if data then
        Config = data
    else
        -- Daten aus v1.4 übernehmen (settings.json / modules.json)
        local oldSettings = readJson(LEGACY_DIR .. "/settings.json")
        if oldSettings and oldSettings.OpenBtn then Config.OpenBtn = oldSettings.OpenBtn end
        local oldMods = readJson(LEGACY_DIR .. "/modules.json")
        if oldMods then Config.Modules = oldMods end
    end

    -- Gespeichertes Farbschema laden, sonst Standard (Grün) + Auswahl-Dialog beim Start
    local preset = Scheme.Presets[1]
    local name, cols = preset.Name, Scheme.Copy(preset.Colors)
    local saved = type(Config.Scheme) == "table" and Config.Scheme or nil
    local savedCols = saved and Scheme.FromTable(saved.Colors)
    if savedCols then
        cols = Scheme.Copy(savedCols)
        name = (type(saved.Name) == "string" and Scheme.Find(saved.Name)) and saved.Name or Scheme.CustomName
        FirstRun = false
    end
    Scheme.Custom = Scheme.Copy(Scheme.FromTable(Config.Custom) or cols)

    for k, v in pairs(Scheme.Derive(cols)) do Theme[k] = v end
    Hub.SchemeName = name
    Hub.SchemeColor1, Hub.SchemeColor2, Hub.SchemeColor3 = cols[1], cols[2], cols[3]

    Config.Version = Hub.Version
    saveConfig()
end

--------------------------------------------------------------------
-- GUI Root
--------------------------------------------------------------------
local function getGuiParent()
    if type(gethui) == "function" then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    local ok, core = pcall(function() return game:GetService("CoreGui") end)
    if ok and core then return core end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local Gui = Create("ScreenGui", {
    Name = "MinekralexHubUi",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
})
if syn and syn.protect_gui then pcall(syn.protect_gui, Gui) end
Gui.Parent = getGuiParent()
Hub.Gui = Gui

-- Akzentfarbe (Farbe 1) live anwenden
local function applyAccent(color)
    Theme.Accent = color
    for i = #AccentBinds, 1, -1 do
        local b = AccentBinds[i]
        if not b.Obj or not b.Obj:IsDescendantOf(Gui) then
            table.remove(AccentBinds, i) -- Objekt wurde zerstört
        else
            local ok, err = pcall(b.Fn, color)
            if not ok then warn("[MinekralexHub] Accent-Fehler: " .. tostring(err)) end
        end
    end
    if Hub.CurrentTab then Hub:SelectTab(Hub.CurrentTab) end
end

-- Alle abgeleiteten Theme-Farben im vorhandenen GUI auf die neuen Werte umstellen.
-- Objekte mit dem Attribut "NoRecolor" (z.B. Farbvorschauen) werden übersprungen.
local function recolorGui(old, new)
    local list = {}
    for _, k in ipairs(Scheme.Keys) do
        if old[k] ~= new[k] then table.insert(list, {old[k], new[k]}) end
    end
    if #list == 0 then return end
    local function map(c)
        for _, p in ipairs(list) do
            if p[1] == c then return p[2] end
        end
    end
    for _, o in ipairs(Gui:GetDescendants()) do
        if not o:GetAttribute("NoRecolor") then
            local n
            if o:IsA("GuiObject") then
                n = map(o.BackgroundColor3)
                if n then o.BackgroundColor3 = n end
                if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
                    n = map(o.TextColor3)
                    if n then o.TextColor3 = n end
                    if o:IsA("TextBox") then
                        n = map(o.PlaceholderColor3)
                        if n then o.PlaceholderColor3 = n end
                    end
                elseif o:IsA("ScrollingFrame") then
                    n = map(o.ScrollBarImageColor3)
                    if n then o.ScrollBarImageColor3 = n end
                end
            elseif o:IsA("UIStroke") then
                n = map(o.Color)
                if n then o.Color = n end
            end
        end
    end
end

-- Farbschema setzen: colors = {Akzent, Hintergrund, Oberfläche}
local schemeSaveToken = 0
function Hub:SetScheme(name, colors, noSave)
    local cols = Scheme.Copy(colors)
    local old = {}
    for _, k in ipairs(Scheme.Keys) do old[k] = Theme[k] end
    local derived = Scheme.Derive(cols)
    for _, k in ipairs(Scheme.Keys) do Theme[k] = derived[k] end
    recolorGui(old, derived)
    applyAccent(cols[1])

    Hub.SchemeName = name
    Hub.SchemeColor1, Hub.SchemeColor2, Hub.SchemeColor3 = cols[1], cols[2], cols[3]
    Config.Scheme = {Name = name, Colors = Scheme.ToTable(cols)}
    if name == Scheme.CustomName then
        Scheme.Custom = Scheme.Copy(cols)
        Config.Custom = Scheme.ToTable(cols)
    end

    for _, fn in ipairs(table.clone(Hub._schemeListeners)) do
        Safe(fn, cols[1], cols[2], cols[3], name)
    end

    if not noSave then
        schemeSaveToken += 1
        local t = schemeSaveToken
        task.delay(0.6, function()
            if t == schemeSaveToken then saveConfig() end
        end)
    end
end

-- Wie SetScheme, aber gedrosselt: für Farbwähler, die beim Ziehen viele Änderungen pro Sekunde melden.
-- Das Umfärben der ganzen UI ist teuer (v.a. auf Mobile) -> höchstens ca. 16x pro Sekunde.
local livePending, liveScheduled = nil, false
function Hub:SetSchemeLive(name, colors)
    livePending = {name, colors}
    if liveScheduled then return end
    liveScheduled = true
    task.delay(0.06, function()
        liveScheduled = false
        local p = livePending
        livePending = nil
        if p and Gui.Parent then Hub:SetScheme(p[1], p[2]) end
    end)
end

-- Nur die Akzentfarbe ändern (wird zum benutzerdefinierten Schema)
function Hub:SetAccent(color, noSave)
    Hub:SetScheme(Scheme.CustomName, {color, Hub.SchemeColor2, Hub.SchemeColor3}, noSave)
end

--------------------------------------------------------------------
-- Zentrales Drag-System (ein Listener für Slider, Fenster, ColorPicker, Open-Button)
--------------------------------------------------------------------
local activeDrag

local function endDrag()
    local d = activeDrag
    if not d then return end
    activeDrag = nil
    if d.Scroller then pcall(function() d.Scroller.ScrollingEnabled = true end) end
    if d.OnEnd then Safe(d.OnEnd) end
end

-- Position (Scale+Offset) direkt in Pixel umrechnen, OHNE AbsolutePosition zu lesen.
-- AbsolutePosition/AbsoluteSize werden von der Engine erst einen Frame NACH einer
-- Positionsänderung aktualisiert - wer sie sofort danach ausliest, bekommt den alten
-- Wert. Genau das verursachte das Ruckeln beim Ziehen-Start und das Zurückspringen
-- beim Loslassen. Position selbst ist dagegen immer sofort aktuell.
local function udim2ToPx(u, vp)
    return Vector2.new(u.X.Scale * vp.X + u.X.Offset, u.Y.Scale * vp.Y + u.Y.Offset)
end

-- Sanftes Ziehen für große UI-Elemente (Fenster, M-Button): Input-Events setzen nur ein
-- Ziel, die sichtbare Position nähert sich ihm jeden Frame an. Das gleicht unregelmäßig
-- eintreffende Touch-Events aus (kein Ruckeln mehr beim Start) und sorgt dafür, dass beim
-- Loslassen exakt an der letzten gezogenen Stelle aufgehört wird (kein Zurückspringen).
local smoothTarget, smoothGoal -- GuiObject, Vector2 (Ziel in Pixel-Offset)

local function startSmoothDrag(obj, initial)
    smoothTarget, smoothGoal = obj, initial
end
local function setSmoothGoal(x, y)
    smoothGoal = Vector2.new(x, y)
end
local function stopSmoothDrag()
    smoothTarget, smoothGoal = nil, nil
end

Hub:Connect(RunService.RenderStepped, function(dt)
    if not (smoothTarget and smoothGoal) then return end
    local pos = smoothTarget.Position
    local cx, cy = pos.X.Offset, pos.Y.Offset
    local gx, gy = math.floor(smoothGoal.X + 0.5), math.floor(smoothGoal.Y + 0.5)
    local dx, dy = gx - cx, gy - cy
    if dx == 0 and dy == 0 then return end -- nichts zu tun: KEIN Position-Write

    local alpha = 1 - math.exp(-dt * 28)
    local nx = cx + dx * alpha
    local ny = cy + dy * alpha
    -- nahe genug am Ziel: einrasten statt ewig anzunähern
    if math.abs(gx - nx) < 1 then nx = gx end
    if math.abs(gy - ny) < 1 then ny = gy end
    nx, ny = math.floor(nx + 0.5), math.floor(ny + 0.5)
    if nx ~= cx or ny ~= cy then
        smoothTarget.Position = UDim2.fromOffset(nx, ny)
    end
end)

-- Sichtbarer Bereich (passt zu AbsolutePosition, da IgnoreGuiInset = true)
local function viewport()
    if Gui and Gui.AbsoluteSize.X > 0 and Gui.AbsoluteSize.Y > 0 then return Gui.AbsoluteSize end
    local cam = Workspace.CurrentCamera
    return (cam and cam.ViewportSize) or Vector2.new(1280, 720)
end

-- Touch-Positionen können je nach Gerät/Executor mit oder ohne GUI-Inset (Topbar) geliefert werden.
-- Beim Antippen eines Elements prüfen wir, welche Variante zu dessen AbsolutePosition passt,
-- und merken uns das Ergebnis. (Behebt falsche Farbwähler-Positionen auf Mobile.)
local touchOffset -- Vector2 | nil (nil = noch unbekannt)

local function inRect(p, obj)
    local a, sz = obj.AbsolutePosition, obj.AbsoluteSize
    return p.X >= a.X - 2 and p.X <= a.X + sz.X + 2 and p.Y >= a.Y - 2 and p.Y <= a.Y + sz.Y + 2
end

local function calibrateTouch(input, obj)
    if input.UserInputType ~= Enum.UserInputType.Touch or not obj then return end
    local inset = GuiService:GetGuiInset()
    local p = Vector2.new(input.Position.X, input.Position.Y)
    local a, b = inRect(p, obj), inRect(p + inset, obj)
    if a and not b then
        touchOffset = Vector2.new(0, 0)
    elseif b and not a then
        touchOffset = inset
    elseif not a and not b then
        -- Gerät mit untypischem Inset: Versatz direkt aus der Elementmitte schätzen
        local c = obj.AbsolutePosition + obj.AbsoluteSize / 2
        local dy = c.Y - p.Y
        if math.abs(dy) < 120 then touchOffset = Vector2.new(0, math.max(dy, 0)) end
    end
end

-- Position in Bildschirm-Koordinaten (passt zu AbsolutePosition bei IgnoreGuiInset = true)
local function screenPoint(input, pos)
    if input.UserInputType == Enum.UserInputType.Touch then
        return Vector2.new(pos.X, pos.Y) + (touchOffset or GuiService:GetGuiInset())
    end
    return UIS:GetMouseLocation()
end

-- onMove(pos, screenPos) | scroller = ScrollingFrame, das während des Drags nicht scrollen soll
-- hitObj (optional): angetipptes Element, dient zum Kalibrieren der Touch-Koordinaten
local function beginDrag(input, onMove, scroller, onEnd, hitObj)
    endDrag()
    calibrateTouch(input, hitObj)
    activeDrag = {Input = input, Move = onMove, Scroller = scroller, OnEnd = onEnd, Last = input.Position}
    if scroller then scroller.ScrollingEnabled = false end
    Safe(onMove, input.Position, screenPoint(input, input.Position))
end

-- Gehört dieses Event zum laufenden Drag? Bei Touch zuerst über das InputObject,
-- sonst (falls der Executor es neu erzeugt) über die Nähe zur letzten Position.
local function sameTouch(d, i)
    if i == d.Input then return true end
    if i.UserInputType ~= Enum.UserInputType.Touch then return false end
    local a, b = i.Position, d.Last
    return Vector2.new(a.X - b.X, a.Y - b.Y).Magnitude < 80
end

Hub:Connect(UIS.InputChanged, function(i)
    local d = activeDrag
    if not d then return end
    local isTouch = d.Input.UserInputType == Enum.UserInputType.Touch
    if (isTouch and sameTouch(d, i))
    or (not isTouch and i.UserInputType == Enum.UserInputType.MouseMovement) then
        d.Last = i.Position
        Safe(d.Move, i.Position, screenPoint(d.Input, i.Position))
    end
end)

Hub:Connect(UIS.InputEnded, function(i)
    local d = activeDrag
    if not d then return end
    local isTouch = d.Input.UserInputType == Enum.UserInputType.Touch
    if (isTouch and (sameTouch(d, i) or d.Input.UserInputState == Enum.UserInputState.End))
    or (not isTouch and i.UserInputType == Enum.UserInputType.MouseButton1) then
        endDrag()
    end
end)

local function isPointerStart(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch
end

--------------------------------------------------------------------
-- Fenster (CanvasGroup -> ganze UI lässt sich ein-/ausblenden)
--------------------------------------------------------------------
local WIN_W, WIN_H = 580, 370
local Window = Create("CanvasGroup", {
    Name = "Window",
    Size = UDim2.fromOffset(WIN_W, WIN_H),
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    BackgroundColor3 = Theme.Background,
    BorderSizePixel = 0,
    Parent = Gui,
}, { Corner(10) })

local WinScale = Create("UIScale", {Scale = 1, Parent = Window})

-- Fenstergröße an den Bildschirm anpassen (kleine Handys)
local function fitWindow()
    local vp = viewport()
    Window.Size = UDim2.fromOffset(
        math.min(WIN_W, math.max(vp.X - 24, 320)),
        math.min(WIN_H, math.max(vp.Y - 24, 250)))
end
fitWindow()
Hub:Connect(Gui:GetPropertyChangedSignal("AbsoluteSize"), fitWindow)

do -- gespeicherte Fensterposition (Mittelpunkt, relativ zum Bildschirm) wiederherstellen
    local p = Config.Window
    if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" then
        Window.Position = UDim2.fromScale(math.clamp(p.x, 0.05, 0.95), math.clamp(p.y, 0.05, 0.95))
    end
end

local winStroke = Stroke(Theme.ElementHi, 1)
winStroke.Parent = Window

-- Topbar
local Topbar = Create("Frame", {
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundColor3 = Theme.Topbar,
    BorderSizePixel = 0,
    Parent = Window,
}, { Corner(10) })
Create("Frame", { -- untere Ecken glätten
    Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 1, -10),
    BackgroundColor3 = Theme.Topbar, BorderSizePixel = 0, Parent = Topbar,
})
AccentProp(Create("Frame", {
    Size = UDim2.fromOffset(4, 18), Position = UDim2.fromOffset(12, 10),
    BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Parent = Topbar,
}, { Corner(2) }), "BackgroundColor3")

local TitleLabel = Create("TextLabel", {
    Text = "Minekralex<font color='" .. toRgbString(Theme.Accent) .. "'>Hub</font>",
    RichText = true,
    Font = Theme.FontBold, TextSize = 16, TextColor3 = Theme.Text,
    TextXAlignment = Enum.TextXAlignment.Left,
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(24, 0), Size = UDim2.new(0.5, 0, 1, 0),
    Parent = Topbar,
})
BindAccent(TitleLabel, function(c)
    TitleLabel.Text = "Minekralex<font color='" .. toRgbString(c) .. "'>Hub</font>"
end)

local function TopButton(text, xOffset, color)
    return Create("TextButton", {
        Text = text, Font = Theme.FontBold, TextSize = 14,
        TextColor3 = Theme.Text, BackgroundColor3 = color,
        Size = UDim2.fromOffset(26, 22),
        Position = UDim2.new(1, xOffset, 0, 8),
        AutoButtonColor = true, BorderSizePixel = 0, Parent = Topbar,
    }, { Corner(5) })
end
local CloseBtn = TopButton("X", -34, Theme.Danger)
local MinBtn   = TopButton("–", -66, Theme.Element)

-- Body
local Body = Create("Frame", {
    Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 1, -38),
    BackgroundTransparency = 1, Parent = Window,
})
local PINNED_H = 80 -- Höhe des angehefteten Bereichs (2 Tabs)

local Sidebar = Create("Frame", {
    Size = UDim2.new(0, 130, 1, 0),
    BackgroundColor3 = Theme.Sidebar, BorderSizePixel = 0,
    Parent = Body,
})

-- Oben fest: Main + Universal
local PinnedList = Create("Frame", {
    Size = UDim2.new(1, 0, 0, PINNED_H),
    BackgroundTransparency = 1, Parent = Sidebar,
}, {
    Padding(6),
    Create("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}),
})

-- Trennlinie
Create("Frame", {
    Size = UDim2.new(1, -12, 0, 1), Position = UDim2.fromOffset(6, PINNED_H),
    BackgroundColor3 = Theme.ElementHi, BorderSizePixel = 0, Parent = Sidebar,
})

-- Globale Suche: immer sichtbares Suchfeld, durchsucht Tab-Namen UND alle Einstellungen
-- (Toggles, Slider, Dropdowns, Buttons, Sections, ...) über alle Tabs hinweg.
local SEARCH_H = 32
local SearchWrap = Create("Frame", {
    Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(6, PINNED_H + 6),
    BackgroundColor3 = Theme.Element, BorderSizePixel = 0, Parent = Sidebar,
}, { Corner(6) })
local SearchBox = Create("TextBox", {
    Text = "", PlaceholderText = "Suche (Tabs & Einstellungen)...", ClearTextOnFocus = false,
    Font = Theme.Font, TextSize = 13, TextColor3 = Theme.Text,
    PlaceholderColor3 = Theme.SubText, BackgroundTransparency = 1,
    TextXAlignment = Enum.TextXAlignment.Left,
    Size = UDim2.new(1, -34, 1, 0), Position = UDim2.fromOffset(8, 0),
    Parent = SearchWrap,
})
local SearchClear = Create("TextButton", {
    Text = "✕", Font = Theme.FontBold, TextSize = 12, TextColor3 = Theme.SubText,
    BackgroundTransparency = 1, Size = UDim2.fromOffset(24, 26),
    Position = UDim2.new(1, -26, 0, 0), Visible = false, Parent = SearchWrap,
})

local SEARCH_TOP = PINNED_H + 2 + SEARCH_H

-- Darunter scrollbar: alle Modul-Tabs (normale Ansicht, wenn nicht gesucht wird)
local ModuleTabList = Create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -SEARCH_TOP),
    Position = UDim2.fromOffset(0, SEARCH_TOP),
    BackgroundTransparency = 1, BorderSizePixel = 0,
    ScrollBarThickness = 2,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    Parent = Sidebar,
}, {
    Padding(6),
    Create("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}),
})
AccentProp(ModuleTabList, "ScrollBarImageColor3")

-- Treffer-Liste (Suchergebnisse über alle Tabs), liegt an derselben Stelle wie ModuleTabList
local SearchResults = Create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -SEARCH_TOP),
    Position = UDim2.fromOffset(0, SEARCH_TOP),
    BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
    ScrollBarThickness = 2,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    Parent = Sidebar,
}, {
    Padding(6),
    Create("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}),
})
AccentProp(SearchResults, "ScrollBarImageColor3")
local SearchEmptyLbl = Create("TextLabel", {
    Text = "Keine Treffer", Font = Theme.Font, TextSize = 12, TextColor3 = Theme.SubText,
    BackgroundTransparency = 1, Size = UDim2.new(1, -12, 0, 24), Visible = false,
    LayoutOrder = 9999, Parent = SearchResults,
})

local PINNED_TABS = {Main = true, Universal = true}

-- Springt zu einem Treffer: Tab aktivieren, ggf. eingeklappte Section öffnen,
-- zur Stelle scrollen und das Element kurz farblich hervorheben.
local function jumpToResult(entry)
    if not (entry.Instance and entry.Instance.Parent) then return end -- Element existiert nicht mehr
    Hub:SelectTab(entry.Tab)
    local sec = entry.Container and Hub._SectionByContainer[entry.Container]
    if sec and sec:IsCollapsed() then sec:Set(false) end
    SearchBox.Text = "" -- Suche schließen, normale Tab-Ansicht zeigen
    task.defer(function()
        RunService.Heartbeat:Wait() -- Layout nach Tab-Wechsel/Aufklappen aktualisieren lassen
        local page, inst = entry.Tab.Page, entry.Instance
        if inst.Parent and page then
            local y = inst.AbsolutePosition.Y - page.AbsolutePosition.Y + page.CanvasPosition.Y - 14
            page.CanvasPosition = Vector2.new(0, math.max(y, 0))
            local hl = Create("UIStroke", {Thickness = 2, Parent = inst})
            AccentProp(hl, "Color")
            Tween(hl, {Transparency = 1}, 0.9)
            task.delay(0.9, function() hl:Destroy() end)
        end
    end)
end

local function makeResultRow(entry, order)
    local row = Create("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Sidebar,
        Size = UDim2.new(1, 0, 0, 36), LayoutOrder = order, Parent = SearchResults,
    }, { Corner(6) })
    Create("TextLabel", {
        Text = entry.Tab.Name, Font = Theme.FontBold, TextSize = 10, TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -16, 0, 14), Position = UDim2.fromOffset(8, 3), Parent = row,
    })
    local lbl = Create("TextLabel", {
        Text = (entry.Kind == "section" and "▾ " or "") .. entry.Text,
        Font = Theme.Font, TextSize = 13, TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1, Size = UDim2.new(1, -16, 0, 16),
        Position = UDim2.fromOffset(8, 17), Parent = row,
    })
    Hub:Connect(row.MouseEnter, function() Tween(row, {BackgroundColor3 = Theme.ElementHi}) end)
    Hub:Connect(row.MouseLeave, function() Tween(row, {BackgroundColor3 = Theme.Sidebar}) end)
    Hub:Connect(row.Activated, function() jumpToResult(entry) end)
end

local function runSearch(q)
    for _, c in ipairs(SearchResults:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
    local matches = {}
    for _, entry in ipairs(Hub._SearchIndex) do
        if entry.Instance and entry.Instance.Parent then
            local hay = string.lower(entry.Text)
            local tabHay = string.lower(entry.Tab.Name)
            if string.find(hay, q, 1, true) or string.find(tabHay, q, 1, true) then
                table.insert(matches, entry)
            end
        end
    end
    table.sort(matches, function(a, b)
        if a.Tab.Name ~= b.Tab.Name then return a.Tab.Name < b.Tab.Name end
        return a.Seq < b.Seq
    end)
    local MAX_RESULTS = 60
    for i, entry in ipairs(matches) do
        if i > MAX_RESULTS then break end
        makeResultRow(entry, i)
    end
    SearchEmptyLbl.Visible = (#matches == 0)
end

-- Suchfeld -> Treffer-Liste ein-/ausblenden + Filter anwenden
local function refreshTabList()
    local q = string.lower(SearchBox.Text)
    local searching = q ~= ""
    SearchClear.Visible = searching
    ModuleTabList.Visible = not searching
    SearchResults.Visible = searching
    if searching then runSearch(q) end
end
Hub:Connect(SearchBox:GetPropertyChangedSignal("Text"), refreshTabList)
Hub:Connect(SearchClear.Activated, function() SearchBox.Text = "" end)

local Content = Create("Frame", {
    Position = UDim2.fromOffset(130, 0), Size = UDim2.new(1, -130, 1, 0),
    BackgroundTransparency = 1, ClipsDescendants = true, Parent = Body,
})

-- Fenster verschieben (PC: Maus, Mobile: Finger) - ziehen an der Titelleiste.
-- Eigene, unsichtbare Ziehfläche über der Titelleiste (ohne X/– Buttons), damit Touch sicher ankommt.
local DragHandle = Create("TextButton", {
    Name = "DragHandle", Text = "", BackgroundTransparency = 1, AutoButtonColor = false,
    Size = UDim2.new(1, -76, 1, 0), ZIndex = 5, Parent = Topbar,
})

local function saveWindowPos(centerX, centerY)
    local vp = viewport()
    local cx, cy = centerX / vp.X, centerY / vp.Y
    Window.Position = UDim2.fromScale(cx, cy) -- Offsets in Skalierung umwandeln
    Config.Window = {x = cx, y = cy}
    saveConfig()
end

local function MakeDraggable(handle, target)
    Hub:Connect(handle.InputBegan, function(i)
        if not isPointerStart(i) then return end
        local vp = viewport()
        -- Pixelgenaue Startposition direkt aus Position berechnen (siehe udim2ToPx oben)
        local startCenter = udim2ToPx(target.Position, vp)
        target.Position = UDim2.fromOffset(startCenter.X, startCenter.Y) -- gleiche Stelle, jetzt in Offset-Form
        local startIn = i.Position
        local halfW, halfH = target.AbsoluteSize.X / 2, target.AbsoluteSize.Y / 2
        local minVis = 70 -- so viel von der Titelleiste bleibt mindestens sichtbar
        local goalX, goalY = startCenter.X, startCenter.Y
        startSmoothDrag(target, Vector2.new(goalX, goalY))
        beginDrag(i, function(pos)
            local d = pos - startIn
            local vp2 = viewport()
            -- im Bildschirm halten: Titelleiste bleibt immer greifbar
            goalX = math.clamp(startCenter.X + d.X, minVis - halfW, vp2.X - minVis + halfW)
            goalY = math.clamp(startCenter.Y + d.Y, halfH, vp2.Y - 44 + halfH)
            setSmoothGoal(goalX, goalY)
        end, nil, function()
            stopSmoothDrag()
            target.Position = UDim2.fromOffset(math.floor(goalX + 0.5), math.floor(goalY + 0.5)) -- exakt am letzten Ziel anhalten
            saveWindowPos(goalX, goalY)
        end, handle)
    end)
end
MakeDraggable(DragHandle, Window)

--------------------------------------------------------------------
-- Öffnen/Schließen mit Animation + verschiebbarer Open-Button
--------------------------------------------------------------------
local OpenBtn = Create("TextButton", {
    Text = "M", Font = Theme.FontBold, TextSize = 18, TextColor3 = Theme.Background,
    BackgroundColor3 = Theme.Accent, Size = UDim2.fromOffset(42, 42),
    Position = UDim2.new(0, 12, 0.5, -21), Visible = false,
    AutoButtonColor = false, BorderSizePixel = 0, Parent = Gui,
}, { Corner(21) })
AccentProp(OpenBtn, "BackgroundColor3")

do -- gespeicherte Position wiederherstellen
    local p = Config.OpenBtn
    if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" then
        OpenBtn.Position = UDim2.fromScale(math.clamp(p.x, 0, 0.93), math.clamp(p.y, 0, 0.9))
    end
end

local isOpen, openToken = true, 0
local function SetOpen(open)
    isOpen = open
    openToken += 1
    local token = openToken
    if open then
        OpenBtn.Visible = false
        Window.Visible = true
        Tween(Window, {GroupTransparency = 0}, 0.2)
        Tween(WinScale, {Scale = 1}, 0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    else
        Tween(Window, {GroupTransparency = 1}, 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        Tween(WinScale, {Scale = 0.9}, 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        task.delay(0.17, function()
            if openToken == token then
                Window.Visible = false
                OpenBtn.Visible = true
            end
        end)
    end
end

Hub:Connect(MinBtn.Activated, function() SetOpen(false) end)
Hub:Connect(UIS.InputBegan, function(i, gpe)
    if not gpe and i.KeyCode == Enum.KeyCode.RightShift then
        SetOpen(not isOpen)
    end
end)

-- Open-Button: ziehen = verschieben, kurzer Klick/Tipp = öffnen
Hub:Connect(OpenBtn.InputBegan, function(i)
    if not isPointerStart(i) then return end
    -- Pixelgenaue Startposition direkt aus Position berechnen (siehe udim2ToPx oben)
    local base = udim2ToPx(OpenBtn.Position, viewport())
    local startIn = i.Position
    local moved, lastX, lastY = false, base.X, base.Y
    beginDrag(i, function(pos)
        local d = pos - startIn
        if not moved and d.Magnitude > 8 then
            moved = true
            OpenBtn.Position = UDim2.fromOffset(base.X, base.Y) -- gleiche Stelle, jetzt in Offset-Form
            startSmoothDrag(OpenBtn, Vector2.new(base.X, base.Y))
        end
        if moved then
            local vp, sz = viewport(), OpenBtn.AbsoluteSize
            lastX = math.clamp(base.X + d.X, 0, math.max(vp.X - sz.X, 0))
            lastY = math.clamp(base.Y + d.Y, 0, math.max(vp.Y - sz.Y, 0))
            setSmoothGoal(lastX, lastY)
        end
    end, nil, function()
        if moved then
            stopSmoothDrag()
            OpenBtn.Position = UDim2.fromOffset(math.floor(lastX + 0.5), math.floor(lastY + 0.5)) -- exakt am letzten Ziel anhalten
            local vp = viewport()
            Config.OpenBtn = {x = lastX / vp.X, y = lastY / vp.Y}
            saveConfig()
        else
            SetOpen(true)
        end
    end, OpenBtn)
end)

--------------------------------------------------------------------
-- Notifications
--------------------------------------------------------------------
local NotifyHolder = Create("Frame", {
    Size = UDim2.new(0, 260, 1, -20), Position = UDim2.new(1, -270, 0, 10),
    BackgroundTransparency = 1, Parent = Gui,
}, {
    Create("UIListLayout", {
        Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Bottom,
        SortOrder = Enum.SortOrder.LayoutOrder,
    }),
})

function Hub:Notify(text, duration)
    local n = Create("TextLabel", {
        Text = tostring(text), Font = Theme.Font, TextSize = 13,
        TextColor3 = Theme.Text, TextWrapped = true,
        BackgroundColor3 = Theme.Topbar, BackgroundTransparency = 1,
        TextTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0,
        Parent = NotifyHolder,
    }, { Corner(6), Padding(8), Stroke(Theme.Accent, 1) })
    Tween(n, {BackgroundTransparency = 0.05, TextTransparency = 0}, 0.2)
    task.delay(duration or 3, function()
        if n.Parent then
            Tween(n, {BackgroundTransparency = 1, TextTransparency = 1}, 0.2)
            task.wait(0.25)
            n:Destroy()
        end
    end)
end

--------------------------------------------------------------------
-- Tab-Klasse
--------------------------------------------------------------------
local Tab = {}
Tab.__index = Tab

-- Globale Suche: jedes Element mit sichtbarem Text trägt sich hier ein, tab-übergreifend.
Hub._SearchIndex = {}        -- Liste: {Tab=, Text=, Instance=, Container=, Seq=, Kind=}
Hub._SectionByContainer = {} -- [Container-Frame] = Section-Objekt (zum Aufklappen beim Springen)
local _searchSeq = 0

-- Elemente landen im aktuellen Section-Container (oder direkt auf der Seite)
function Tab:_Parent() return self._container or self.Page end
function Tab:_Next()
    self._order = (self._order or 0) + 1
    return self._order
end

-- Element für die globale Suche eintragen. inst = Frame/Instance, zu dem gesprungen wird.
function Tab:_Index(text, inst, kind)
    if not inst or not text or text == "" then return end
    _searchSeq += 1
    table.insert(Hub._SearchIndex, {
        Tab = self, Text = tostring(text), Instance = inst,
        Container = self._container, Seq = _searchSeq, Kind = kind,
    })
end

function Tab:_Row(height)
    return Create("Frame", {
        Size = UDim2.new(1, 0, 0, height or 34),
        BackgroundColor3 = Theme.Element, BorderSizePixel = 0,
        LayoutOrder = self:_Next(), Parent = self:_Parent(),
    }, { Corner(6) })
end

-- Zeile, die mit ihrem Inhalt mitwächst (Mindesthöhe minH)
function Tab:_AutoRow(minH)
    return Create("Frame", {
        Size = UDim2.new(1, 0, 0, minH or 30), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Element, BorderSizePixel = 0,
        LayoutOrder = self:_Next(), Parent = self:_Parent(),
    }, {
        Corner(6),
        Create("UIPadding", {
            PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7),
            PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
        }),
    })
end

-- Leerer Container mit Listenlayout (für dynamische Listen)
function Tab:AddHolder(padding)
    return Create("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, LayoutOrder = self:_Next(), Parent = self:_Parent(),
    }, { Create("UIListLayout", {Padding = UDim.new(0, padding or 4), SortOrder = Enum.SortOrder.LayoutOrder}) })
end

-- Einklappbare Section: alle folgenden Elemente gehören dazu (bis zur nächsten Section / EndSection)
function Tab:AddSection(text, startCollapsed)
    local header = Create("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 22), LayoutOrder = self:_Next(), Parent = self.Page,
    })
    local arrow = Create("TextLabel", {
        Text = "▾", Font = Theme.FontBold, TextSize = 14, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(16, 22), Parent = header,
    })
    AccentProp(arrow, "TextColor3")
    local title = Create("TextLabel", {
        Text = string.upper(text), Font = Theme.FontBold, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(20, 0), Parent = header,
    })
    AccentProp(title, "TextColor3")
    self:_Index(text, header, "section") -- vor dem Wechsel des Containers eintragen

    local container = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, LayoutOrder = self:_Next(), Parent = self.Page,
    }, { Create("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}) })
    self._container = container

    local collapsed = false
    local obj = {Instance = header, Container = container}
    function obj:Set(c)
        collapsed = c and true or false
        container.Visible = not collapsed
        Tween(arrow, {Rotation = collapsed and -90 or 0}, 0.15)
    end
    function obj:Toggle() obj:Set(not collapsed) end
    function obj:IsCollapsed() return collapsed end
    Hub._SectionByContainer[container] = obj

    Hub:Connect(header.Activated, function() obj:Toggle() end)
    if startCollapsed then obj:Set(true) end
    return obj
end

-- Elemente wieder direkt auf die Seite setzen (außerhalb einer Section)
function Tab:EndSection() self._container = nil end

function Tab:AddSeparator(text)
    local f = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 14), BackgroundTransparency = 1,
        LayoutOrder = self:_Next(), Parent = self:_Parent(),
    })
    Create("Frame", {
        Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 0.5, 0),
        BackgroundColor3 = Theme.ElementHi, BorderSizePixel = 0, Parent = f,
    })
    if text and text ~= "" then
        Create("TextLabel", {
            Text = text, Font = Theme.Font, TextSize = 11, TextColor3 = Theme.SubText,
            BackgroundColor3 = Theme.Background, BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), Parent = f,
        }, { Create("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}) })
    end
    self:_Index(text, f)
    return {Instance = f}
end

-- AddParagraph(text)  oder  AddParagraph(titel, text)
function Tab:AddParagraph(title, text)
    if text == nil then title, text = nil, title end
    local row = self:_AutoRow(30)
    Create("UIListLayout", {Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row})
    local titleLbl = Create("TextLabel", {
        Text = title or "", Font = Theme.FontBold, TextSize = 14, TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        Visible = (title ~= nil and title ~= ""), LayoutOrder = 0, Parent = row,
    })
    local body = Create("TextLabel", {
        Text = tostring(text), Font = Theme.Font, TextSize = 13, TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true, BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 1, Parent = row,
    })
    local obj = {Instance = row, Title = titleLbl, Body = body}
    function obj:Set(t, newTitle)
        body.Text = tostring(t)
        if newTitle ~= nil then
            titleLbl.Text = newTitle
            titleLbl.Visible = newTitle ~= ""
        end
    end
    self:_Index(title and title ~= "" and title or text, row)
    return obj
end

function Tab:AddLabel(text)
    local row = self:_AutoRow(30)
    local lbl = Create("TextLabel", {
        Text = tostring(text), Font = Theme.Font, TextSize = 13,
        TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true, BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        Parent = row,
    })
    self:_Index(text, row)
    return { Set = function(_, t) lbl.Text = tostring(t) end, Instance = row, Label = lbl }
end

function Tab:AddButton(text, callback)
    local row = self:_Row(34)
    local btn = Create("TextButton", {
        Text = text, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        AutoButtonColor = false, Parent = row,
    })
    Hub:Connect(btn.MouseEnter, function() Tween(row, {BackgroundColor3 = Theme.ElementHi}) end)
    Hub:Connect(btn.MouseLeave, function() Tween(row, {BackgroundColor3 = Theme.Element}) end)
    Hub:Connect(btn.Activated, function() Safe(callback) end)
    self:_Index(text, row)
    return { Instance = row, SetText = function(_, t) btn.Text = tostring(t) end }
end

function Tab:AddToggle(text, default, callback)
    local row = self:_Row(34)
    local state = default and true or false
    Create("TextLabel", {
        Text = text, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -70, 1, 0), Position = UDim2.fromOffset(10, 0), Parent = row,
    })
    local track = Create("Frame", {
        Size = UDim2.fromOffset(38, 18), Position = UDim2.new(1, -48, 0.5, -9),
        BackgroundColor3 = Theme.ElementHi, BorderSizePixel = 0, Parent = row,
    }, { Corner(9) })
    local knob = Create("Frame", {
        Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(2, 2),
        BackgroundColor3 = Theme.Text, BorderSizePixel = 0, Parent = track,
    }, { Corner(7) })
    local click = Create("TextButton", {
        Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = row,
    })
    local obj = {Instance = row}
    local function render()
        Tween(track, {BackgroundColor3 = state and Theme.Accent or Theme.ElementHi})
        Tween(knob, {Position = state and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2)})
    end
    function obj:Set(v, silent)
        state = v and true or false
        render()
        if not silent then Safe(callback, state) end
    end
    function obj:Get() return state end
    Hub:Connect(click.Activated, function() obj:Set(not state) end)
    BindAccent(track, render)
    render()
    if state then Safe(callback, state) end
    self:_Index(text, row)
    return obj
end

function Tab:AddSlider(text, min, max, default, callback, step)
    step = step or 1
    local row = self:_Row(46)
    Create("TextLabel", {
        Text = text, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -70, 0, 24), Position = UDim2.fromOffset(10, 2), Parent = row,
    })
    local valLbl = Create("TextLabel", {
        Font = Theme.FontBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(56, 24), Position = UDim2.new(1, -66, 0, 2), Parent = row,
    })
    AccentProp(valLbl, "TextColor3")
    local bar = Create("Frame", {
        Size = UDim2.new(1, -20, 0, 6), Position = UDim2.new(0, 10, 1, -14),
        BackgroundColor3 = Theme.ElementHi, BorderSizePixel = 0, Parent = row,
    }, { Corner(3) })
    local fill = Create("Frame", {
        Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0, Parent = bar,
    }, { Corner(3) })
    AccentProp(fill, "BackgroundColor3")
    -- Größere, unsichtbare Trefferfläche (gut für Mobile)
    local hit = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 1, -26),
        BackgroundTransparency = 1, BorderSizePixel = 0, Parent = row,
    })

    local value = default or min
    local obj = {Instance = row}
    function obj:Set(v, silent)
        v = math.clamp(v, min, max)
        v = math.floor(v / step + 0.5) * step
        v = tonumber(string.format("%.3f", v))
        value = v
        fill.Size = UDim2.fromScale((max == min) and 0 or (v - min) / (max - min), 1)
        valLbl.Text = tostring(v)
        if not silent then Safe(callback, v) end
    end
    function obj:Get() return value end

    local function fromX(x)
        local rel = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
        obj:Set(min + (max - min) * rel)
    end
    local page = self.Page
    Hub:Connect(hit.InputBegan, function(i)
        if isPointerStart(i) then
            beginDrag(i, function(pos) fromX(pos.X) end, page) -- Seite scrollt beim Ziehen nicht mit
        end
    end)
    obj:Set(value, true)
    self:_Index(text, row)
    return obj
end

function Tab:AddTextbox(text, placeholder, callback)
    local row = self:_Row(34)
    Create("TextLabel", {
        Text = text, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(0.35, 0, 1, 0), Position = UDim2.fromOffset(10, 0), Parent = row,
    })
    local box = Create("TextBox", {
        Text = "", PlaceholderText = placeholder or "", ClearTextOnFocus = false,
        Font = Theme.Font, TextSize = 13, TextColor3 = Theme.Text,
        PlaceholderColor3 = Theme.SubText, BackgroundColor3 = Theme.Background,
        Size = UDim2.new(0.65, -16, 0, 24), Position = UDim2.new(0.35, 6, 0.5, -12),
        BorderSizePixel = 0, TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = row,
    }, { Corner(5), Create("UIPadding", {PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6)}) })
    Hub:Connect(box.FocusLost, function(enter) Safe(callback, box.Text, enter) end)
    self:_Index(text, row)
    return {
        Set = function(_, t) box.Text = tostring(t) end,
        Get = function() return box.Text end,
        Instance = box,
    }
end

--------------------------------------------------------------------
-- Dropdown (Single + Multi) mit Refresh
--------------------------------------------------------------------
local function inArray(v, arr)
    for _, x in ipairs(arr) do if x == v then return true end end
    return false
end

function Tab:_BuildDropdown(text, options, default, callback, multi)
    local holder = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 34), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Element, BorderSizePixel = 0,
        LayoutOrder = self:_Next(), Parent = self:_Parent(),
    }, { Corner(6), Create("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder}) })

    local opts = {}
    for _, o in ipairs(options or {}) do table.insert(opts, o) end

    local selected, set = nil, {}
    if multi then
        if type(default) == "table" then
            for _, v in ipairs(default) do set[v] = true end
        end
    else
        selected = default
        if selected == nil then selected = opts[1] end
    end
    local open = false

    local header = Create("TextButton", {
        Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34),
        LayoutOrder = 0, Parent = holder,
    })
    Create("TextLabel", {
        Text = text, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(0.4, 0, 1, 0), Position = UDim2.fromOffset(10, 0), Parent = header,
    })
    local valLbl = Create("TextLabel", {
        Text = "", Font = Theme.FontBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1, Size = UDim2.new(0.6, -10, 1, 0),
        Position = UDim2.new(0.4, 0, 0, 0), Parent = header,
    })
    AccentProp(valLbl, "TextColor3")

    local list = Create("ScrollingFrame", {
        Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
        Visible = false, ScrollBarThickness = 2,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        LayoutOrder = 1, Parent = holder,
    }, { Create("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder}) })
    AccentProp(list, "ScrollBarImageColor3")

    local btns = {}
    local obj = {Instance = holder}

    local function getValue()
        if multi then
            local out = {}
            for _, o in ipairs(opts) do
                if set[o] then table.insert(out, o) end
            end
            return out
        end
        return selected
    end

    local function displayText()
        if multi then
            local names = {}
            for _, o in ipairs(opts) do
                if set[o] then table.insert(names, tostring(o)) end
            end
            if #names == 0 then return "Keine  ▾" end
            if #names <= 2 then return table.concat(names, ", ") .. "  ▾" end
            return #names .. " gewählt  ▾"
        end
        return (selected ~= nil and tostring(selected) or "–") .. "  ▾"
    end

    local function render()
        valLbl.Text = displayText()
        for _, e in ipairs(btns) do
            local on
            if multi then on = set[e.Opt] and true or false else on = (selected == e.Opt) end
            e.Btn.TextColor3 = on and Theme.Accent or Theme.SubText
            e.Btn.BackgroundTransparency = on and 0.2 or 0.5
        end
    end

    local function layoutList()
        list.Size = UDim2.new(1, 0, 0, math.min(#opts * 26, 130))
        list.Visible = open and #opts > 0
    end

    local function fire() Safe(callback, getValue()) end

    local function build()
        for _, e in ipairs(btns) do e.Btn:Destroy() end
        table.clear(btns)
        for idx, opt in ipairs(opts) do
            local b = Create("TextButton", {
                Text = tostring(opt), Font = Theme.Font, TextSize = 13,
                TextColor3 = Theme.SubText, BackgroundColor3 = Theme.ElementHi,
                BackgroundTransparency = 0.5, Size = UDim2.new(1, 0, 0, 26),
                AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = idx, Parent = list,
            })
            b.Activated:Connect(function()
                if multi then
                    set[opt] = (not set[opt]) or nil
                    render(); fire()
                else
                    selected = opt
                    open = false
                    layoutList(); render(); fire()
                end
            end)
            table.insert(btns, {Opt = opt, Btn = b})
        end
        layoutList()
        render()
    end

    function obj:Get() return getValue() end
    function obj:GetOptions() return table.clone(opts) end

    function obj:Set(v, silent)
        if multi then
            set = {}
            if type(v) == "table" then
                for _, x in ipairs(v) do set[x] = true end
            end
        else
            selected = v
            open = false
            layoutList()
        end
        render()
        if not silent then fire() end
    end

    -- Optionen austauschen; gültige Auswahl bleibt erhalten
    function obj:Refresh(newOptions, silent)
        opts = {}
        for _, o in ipairs(newOptions or {}) do table.insert(opts, o) end
        local changed = false
        if multi then
            for k in pairs(set) do
                if not inArray(k, opts) then set[k] = nil; changed = true end
            end
        else
            if selected == nil or not inArray(selected, opts) then
                local new = opts[1]
                if new ~= selected then changed = true end
                selected = new
            end
        end
        build()
        if changed and not silent then fire() end
    end

    Hub:Connect(header.Activated, function()
        open = not open
        layoutList()
    end)
    BindAccent(holder, render)
    build()
    self:_Index(text, holder)
    return obj
end

function Tab:AddDropdown(text, options, default, callback)
    return self:_BuildDropdown(text, options, default, callback, false)
end

-- Callback bekommt eine Liste der gewählten Werte; defaults = Liste vorgewählter Werte
function Tab:AddMultiDropdown(text, options, defaults, callback)
    return self:_BuildDropdown(text, options, defaults, callback, true)
end

-- Dropdown mit automatisch aktualisierter Spielerliste (ohne dich selbst)
function Tab:AddPlayerDropdown(text, callback, multi)
    local function names(exclude)
        local t = {}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p ~= exclude then table.insert(t, p.Name) end
        end
        table.sort(t)
        return t
    end
    local dd = self:_BuildDropdown(text, names(), nil, callback, multi)
    local c1 = Hub:Connect(Players.PlayerAdded, function()
        task.defer(function() dd:Refresh(names()) end)
    end)
    local c2 = Hub:Connect(Players.PlayerRemoving, function(p)
        dd:Refresh(names(p))
    end)
    dd.Instance.Destroying:Connect(function()
        c1:Disconnect(); c2:Disconnect()
    end)
    return dd
end

--------------------------------------------------------------------
-- ColorPicker (HSV-Feld + Farbbalken)
--------------------------------------------------------------------
function Tab:AddColorPicker(text, default, callback)
    default = default or Color3.fromRGB(255, 255, 255)
    local h, s, v = default:ToHSV()

    local holder = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 34), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Element, BorderSizePixel = 0,
        LayoutOrder = self:_Next(), Parent = self:_Parent(),
    }, { Corner(6), Create("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder}) })

    local header = Create("TextButton", {
        Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34),
        LayoutOrder = 0, Parent = holder,
    })
    Create("TextLabel", {
        Text = text, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromOffset(10, 0), Parent = header,
    })
    local preview = Create("Frame", {
        Size = UDim2.fromOffset(30, 16), Position = UDim2.new(1, -40, 0.5, -8),
        BackgroundColor3 = default, BorderSizePixel = 0, Parent = header,
    }, { Corner(4), Stroke(Theme.ElementHi, 1) })
    preview:SetAttribute("NoRecolor", true) -- zeigt eine echte Farbe, nicht eine Theme-Farbe
    local hexLbl = Create("TextLabel", {
        Text = "", Font = Theme.FontBold, TextSize = 12, TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1,
        Size = UDim2.new(0.5, -52, 1, 0), Position = UDim2.new(0.5, 0, 0, 0), Parent = header,
    })

    local panel = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 148), BackgroundTransparency = 1,
        Visible = false, LayoutOrder = 1, Parent = holder,
    })

    -- Sättigung (links→rechts) / Helligkeit (oben→unten)
    local sv = Create("Frame", {
        Size = UDim2.new(1, -54, 0, 100), Position = UDim2.fromOffset(10, 8),
        BackgroundColor3 = Color3.fromHSV(h, 1, 1), BorderSizePixel = 0, Parent = panel,
    }, { Corner(4) })
    Create("Frame", {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0, Parent = sv,
    }, {
        Corner(4),
        Create("UIGradient", {Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1),
        })}),
    })
    Create("Frame", {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
        BorderSizePixel = 0, Parent = sv,
    }, {
        Corner(4),
        Create("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0),
        })}),
    })
    local svCursor = Create("Frame", {
        Size = UDim2.fromOffset(10, 10), AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1, ZIndex = 3, Parent = sv,
    }, { Corner(5), Stroke(Color3.new(1, 1, 1), 2) })
    local svHit = Create("TextButton", {
        Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        AutoButtonColor = false, ZIndex = 4, Parent = sv,
    })

    -- Farbton
    local hue = Create("Frame", {
        Size = UDim2.fromOffset(24, 100), Position = UDim2.new(1, -34, 0, 8),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = panel,
    }, {
        Corner(4),
        Create("UIGradient", {Rotation = 90, Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0,     Color3.fromHSV(0, 1, 1)),
            ColorSequenceKeypoint.new(1 / 6, Color3.fromHSV(1 / 6, 1, 1)),
            ColorSequenceKeypoint.new(2 / 6, Color3.fromHSV(2 / 6, 1, 1)),
            ColorSequenceKeypoint.new(3 / 6, Color3.fromHSV(3 / 6, 1, 1)),
            ColorSequenceKeypoint.new(4 / 6, Color3.fromHSV(4 / 6, 1, 1)),
            ColorSequenceKeypoint.new(5 / 6, Color3.fromHSV(5 / 6, 1, 1)),
            ColorSequenceKeypoint.new(1,     Color3.fromHSV(0, 1, 1)),
        })}),
    })
    local hueCursor = Create("Frame", {
        Size = UDim2.new(1, 4, 0, 4), AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 3, Parent = hue,
    }, { Corner(2), Stroke(Color3.new(0, 0, 0), 1) })
    local hueHit = Create("TextButton", {
        Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        AutoButtonColor = false, ZIndex = 4, Parent = hue,
    })

    local hexBox = Create("TextBox", {
        Text = "", PlaceholderText = "#RRGGBB oder R,G,B", ClearTextOnFocus = false,
        Font = Theme.Font, TextSize = 13, TextColor3 = Theme.Text,
        PlaceholderColor3 = Theme.SubText, BackgroundColor3 = Theme.Background,
        Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 114),
        BorderSizePixel = 0, TextXAlignment = Enum.TextXAlignment.Left, Parent = panel,
    }, { Corner(5), Create("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}) })

    local function parseColor(txt)
        txt = tostring(txt):gsub("%s", "")
        local hx = txt:match("^#?(%x%x%x%x%x%x)$")
        if hx then
            return Color3.fromRGB(tonumber(hx:sub(1, 2), 16), tonumber(hx:sub(3, 4), 16), tonumber(hx:sub(5, 6), 16))
        end
        local r, g, b = txt:match("^(%d+),(%d+),(%d+)$")
        if r then
            return Color3.fromRGB(math.clamp(tonumber(r), 0, 255), math.clamp(tonumber(g), 0, 255), math.clamp(tonumber(b), 0, 255))
        end
    end

    local function apply(silent)
        local c = Color3.fromHSV(h, s, v)
        hexBox.Text = toHex(c)
        sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        svCursor.Position = UDim2.fromScale(s, 1 - v)
        hueCursor.Position = UDim2.fromScale(0.5, h)
        preview.BackgroundColor3 = c
        hexLbl.Text = toHex(c)
        if not silent then Safe(callback, c) end
    end

    local page = self.Page
    Hub:Connect(svHit.InputBegan, function(i)
        if isPointerStart(i) then
            beginDrag(i, function(_, sp)
                s = math.clamp((sp.X - sv.AbsolutePosition.X) / math.max(sv.AbsoluteSize.X, 1), 0, 1)
                v = 1 - math.clamp((sp.Y - sv.AbsolutePosition.Y) / math.max(sv.AbsoluteSize.Y, 1), 0, 1)
                apply()
            end, page, nil, svHit)
        end
    end)
    Hub:Connect(hueHit.InputBegan, function(i)
        if isPointerStart(i) then
            beginDrag(i, function(_, sp)
                h = math.clamp((sp.Y - hue.AbsolutePosition.Y) / math.max(hue.AbsoluteSize.Y, 1), 0, 1)
                apply()
            end, page, nil, hueHit)
        end
    end)
    Hub:Connect(header.Activated, function() panel.Visible = not panel.Visible end)
    Hub:Connect(hexBox.FocusLost, function()
        local c = parseColor(hexBox.Text)
        if c then
            h, s, v = c:ToHSV()
            apply()
        else
            hexBox.Text = toHex(Color3.fromHSV(h, s, v))
        end
    end)

    local obj = {Instance = holder}
    function obj:Get() return Color3.fromHSV(h, s, v) end
    function obj:Set(c, silent)
        h, s, v = c:ToHSV()
        apply(silent)
    end
    apply(true)
    self:_Index(text, holder)
    return obj
end

function Tab:Destroy()
    Hub:RemoveTab(self.Name)
end

--------------------------------------------------------------------
-- Tabs verwalten
--------------------------------------------------------------------
function Hub:SelectTab(tab)
    for _, t in pairs(self.Tabs) do
        local active = (t == tab)
        t.Page.Visible = active
        Tween(t.Button, {BackgroundColor3 = active and Theme.Element or Theme.Sidebar})
        t.Button.TextColor3 = active and Theme.Accent or Theme.SubText
        t.Indicator.Visible = active
    end
    self.CurrentTab = tab
end

function Hub:CreateTab(name)
    if self.Tabs[name] then return self.Tabs[name] end -- erweitern statt duplizieren

    self._tabCounter += 1
    local btn = Create("TextButton", {
        Text = "  " .. name, Font = Theme.Font, TextSize = 14,
        TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundColor3 = Theme.Sidebar, Size = UDim2.new(1, 0, 0, 32),
        AutoButtonColor = false, BorderSizePixel = 0,
        LayoutOrder = self._tabCounter,
        Parent = PINNED_TABS[name] and PinnedList or ModuleTabList,
    }, { Corner(6) })
    local indicator = Create("Frame", {
        Size = UDim2.fromOffset(3, 16), Position = UDim2.new(0, 0, 0.5, -8),
        BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Visible = false, Parent = btn,
    }, { Corner(2) })
    AccentProp(indicator, "BackgroundColor3")

    local page = Create("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false,
        ScrollBarThickness = 3,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        BorderSizePixel = 0, Parent = Content,
    }, {
        Padding(10),
        Create("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}),
    })
    AccentProp(page, "ScrollBarImageColor3")

    local tab = setmetatable({
        Name = name, Button = btn, Page = page, Indicator = indicator, _order = 0,
    }, Tab)
    self.Tabs[name] = tab
    table.insert(self.TabOrder, name)
    Hub:Connect(btn.Activated, function() Hub:SelectTab(tab) end)
    if not self.CurrentTab then self:SelectTab(tab) end
    refreshTabList()
    return tab
end

function Hub:RemoveTab(name)
    local tab = self.Tabs[name]
    if not tab then return end
    local wasCurrent = (self.CurrentTab == tab)
    tab.Button:Destroy()
    tab.Page:Destroy()
    self.Tabs[name] = nil
    for i, n in ipairs(self.TabOrder) do
        if n == name then table.remove(self.TabOrder, i) break end
    end
    if wasCurrent then
        self.CurrentTab = nil
        local first = self.Tabs[self.TabOrder[1]]
        if first then self:SelectTab(first) end
    end
    refreshTabList()
end

--------------------------------------------------------------------
-- Modul-System
--------------------------------------------------------------------
local function normalizeUrl(url)
    url = tostring(url or "")
    url = (url:gsub("^%s+", ""))
    url = (url:gsub("%s+$", ""))
    -- github.com/user/repo/blob/branch/file -> raw.githubusercontent.com/user/repo/branch/file
    url = (url:gsub("^https?://github%.com/([^/]+)/([^/]+)/blob/",
        "https://raw.githubusercontent.com/%1/%2/"))
    return url
end

-- GitHub-Links der geladenen Module stehen in minekralexhub.json (Config.Modules)
local function saveModuleList()
    if Hub._noSave then return end
    local urls = {}
    for _, rec in pairs(Hub.Modules) do
        if rec.Url then table.insert(urls, rec.Url) end
    end
    table.sort(urls)
    Config.Modules = urls
    saveConfig()
end

local function readModuleList()
    return type(Config.Modules) == "table" and Config.Modules or {}
end

-- Pro Modul eigene Schnittstelle (trackt Tabs, Connections, Cleanups)
local function safeFileName(name)
    return (tostring(name):gsub("[^%w_%-%. ]", "_"))
end

-- api erbt alles vom Hub: api.Version, api.SchemeColor1..3, api.SchemeName, api.Theme, ...
-- (immer der aktuelle Wert). Dazu: api.SaveData / api.LoadData (modules/[Name].json)
function Hub:_MakeApi(rec)
    local api = setmetatable({}, {__index = Hub})
    api.Module = rec
    local fileName = safeFileName(rec.Name) .. ".json"
    local dataPath = MODULES_DIR .. "/" .. fileName
    function api:CreateTab(name)
        local tab = Hub:CreateTab(name)
        if not PINNED_TABS[name] then rec.Tabs[name] = true end
        return tab
    end
    function api:Connect(signal, fn)
        local c = signal:Connect(fn)
        table.insert(rec.Conns, c)
        return c
    end
    function api:OnUnload(fn) table.insert(rec.Cleanups, fn) end

    -- fn(color1, color2, color3, schemeName) wird bei jedem Schemawechsel aufgerufen
    function api:OnSchemeChanged(fn)
        table.insert(Hub._schemeListeners, fn)
        table.insert(rec.Cleanups, function()
            local i = table.find(Hub._schemeListeners, fn)
            if i then table.remove(Hub._schemeListeners, i) end
        end)
    end

    -- Speichert eine Tabelle in modules/[Modulname].json. Aufruf: api.SaveData(t) oder api:SaveData(t)
    function api.SaveData(a, b)
        local data = (a == api) and b or a
        if type(data) ~= "table" or not hasFS() then return false end
        local ok = pcall(function()
            ensureFolders()
            writefile(dataPath, HttpService:JSONEncode(data))
        end)
        return ok
    end

    -- Liest modules/[Modulname].json. Gibt immer eine Tabelle zurück
    -- (leer bzw. Kopie von default, wenn noch nichts gespeichert wurde).
    -- Aufruf: local data = api.LoadData()  |  api.LoadData(default)  |  api:LoadData()
    function api.LoadData(a, b)
        local default = (a == api) and b or a
        local data = readJson(dataPath) or readJson(OLD_MODULES_DIR .. "/" .. fileName)
        if data then return data end
        if type(default) == "table" then return table.clone(default) end
        return {}
    end
    api.savedata, api.loaddata = api.SaveData, api.LoadData -- Kleinschreibung

    return api
end

function Hub:UnloadModule(name)
    local rec = self.Modules[name]
    if not rec then return end
    if type(rec.Module) == "table" and type(rec.Module.Unload) == "function" then
        Safe(rec.Module.Unload)
    end
    for _, fn in ipairs(rec.Cleanups) do Safe(fn) end
    for _, c in ipairs(rec.Conns) do pcall(function() c:Disconnect() end) end
    for tabName in pairs(rec.Tabs) do
        if not PINNED_TABS[tabName] then self:RemoveTab(tabName) end
    end
    self.Modules[name] = nil
    saveModuleList()
    if self._RefreshList then self:_RefreshList() end
end

function Hub:RegisterModule(mod, hint)
    local url = (type(hint) == "string" and hint:find("^https?://")) and hint or nil
    local label = url or (type(hint) == "string" and hint) or "Modul"

    -- Pflicht: table mit Name (Module.Name) und Init-Funktion (Module.Init)
    if type(mod) ~= "table" then
        self:Notify(label .. ": Modul muss eine table mit Name und Init zurückgeben", 6)
        return false
    end
    local name = mod.Name or mod.name
    if type(name) ~= "string" or not name:match("%S") then
        self:Notify(label .. ": Modul braucht ein Feld 'Name' (z.B. Module.Name = \"MeinModul\")", 6)
        return false
    end
    local init = mod.Init or mod.init or mod.Load or mod.Build
    if type(init) ~= "function" then
        self:Notify(name .. ": Modul braucht eine Funktion 'Init'", 6)
        return false
    end
    if self.Modules[name] then self:UnloadModule(name) end

    local rec = {Name = name, Module = mod, Tabs = {}, Conns = {}, Cleanups = {}, Url = url}
    self.Modules[name] = rec
    local api = self:_MakeApi(rec)
    -- api wird doppelt übergeben: funktioniert für Mod.Init(Hub) UND Mod:Init(Hub)
    local ok, err = pcall(init, api, api)
    if not ok then
        warn("[MinekralexHub] Init-Fehler in " .. name .. ": " .. tostring(err))
        self:UnloadModule(name)
        self:Notify(name .. " Init-Fehler: " .. tostring(err), 5)
        return false
    end
    saveModuleList()
    if self._RefreshList then self:_RefreshList() end
    self:Notify("Modul geladen: " .. name)
    return true
end

function Hub:LoadModule(url)
    url = normalizeUrl(url)
    if url == "" then self:Notify("Bitte URL eingeben") return false end
    local ok, src = pcall(function() return game:HttpGet(url) end)
    if not ok or type(src) ~= "string" or #src == 0 then
        self:Notify("Download fehlgeschlagen: " .. url, 4)
        return false
    end
    if src:sub(1, 3) == "404" then
        self:Notify("404 – Datei nicht gefunden", 4)
        return false
    end
    local fn, cerr = loadstring(src, "=" .. url)
    if not fn then
        self:Notify("Syntaxfehler: " .. tostring(cerr), 6)
        return false
    end
    local ok2, mod = pcall(fn)
    if not ok2 then
        self:Notify("Laufzeitfehler: " .. tostring(mod), 6)
        return false
    end
    return self:RegisterModule(mod, url)
end

--------------------------------------------------------------------
-- Hub-Updater
--------------------------------------------------------------------
local function httpGetFresh(url)
    url = normalizeUrl(url)
    url = url .. (url:find("?", 1, true) and "&" or "?") .. "t=" .. tostring(os.time()) -- Cache umgehen
    local ok, res = pcall(function() return game:HttpGet(url) end)
    if ok and type(res) == "string" and #res > 0 and res:sub(1, 3) ~= "404" then return res end
    return nil
end

local function parseVersion(src)
    src = tostring(src or "")
    -- 1) Script-Datei: local HUB_VERSION = "1.7"
    local v = src:match('HUB_VERSION%s*=%s*["\']([%d%.]+)["\']')
    -- 1b) ältere Script-Versionen: Version = "1.5"
    if not v then v = src:match('Version%s*=%s*["\']([%d%.]+)["\']') end
    -- 2) reine Versionsdatei: "1.5"
    if not v then v = src:match("^%s*[vV]?(%d+[%d%.]*)%s*$") end
    return v
end

local function versionNewer(remote, current)
    local function parts(x)
        local t = {}
        for n in tostring(x):gmatch("%d+") do t[#t + 1] = tonumber(n) end
        return t
    end
    local a, b = parts(remote), parts(current)
    for i = 1, math.max(#a, #b) do
        local x, y = a[i] or 0, b[i] or 0
        if x ~= y then return x > y end
    end
    return false
end

function Hub:CheckUpdate(silent)
    local function status(msg)
        if self._onUpdateStatus then self._onUpdateStatus(msg) end
    end
    local url = (UPDATE.VersionUrl ~= "" and UPDATE.VersionUrl) or UPDATE.ScriptUrl
    if url == "" then
        status("nicht eingerichtet (UPDATE-Tabelle oben im Script)")
        if not silent then self:Notify("Update-Check: keine URL gesetzt", 4) end
        return false
    end
    local src = httpGetFresh(url)
    if not src then
        status("Prüfung fehlgeschlagen")
        if not silent then self:Notify("Update-Check fehlgeschlagen", 4) end
        return false
    end
    local remote = parseVersion(src)
    if not remote then
        status("Version konnte nicht gelesen werden")
        if not silent then self:Notify("Update-Check: keine Version gefunden", 4) end
        return false
    end
    self.LatestVersion = remote
    if versionNewer(remote, self.Version) then
        self.UpdateAvailable = true
        status("Neue Version v" .. remote .. " verfügbar (installiert: v" .. self.Version .. ")")
        self:Notify("Update verfügbar: v" .. remote, 5)
        return true
    end
    self.UpdateAvailable = false
    status("Aktuell (v" .. self.Version .. ")")
    if not silent then self:Notify("Du hast die neueste Version (v" .. self.Version .. ")") end
    return false
end

function Hub:InstallUpdate()
    if UPDATE.ScriptUrl == "" then
        self:Notify("Keine ScriptUrl gesetzt (UPDATE-Tabelle oben im Script)", 4)
        return
    end
    local src = httpGetFresh(UPDATE.ScriptUrl)
    if not src then self:Notify("Download fehlgeschlagen", 4) return end
    local fn, err = loadstring(src, "=MinekralexHubUi")
    if not fn then self:Notify("Syntaxfehler im Update: " .. tostring(err), 6) return end
    self:Notify("Update wird installiert...")
    task.wait(0.3)
    self:Destroy() -- Modulliste bleibt gespeichert und wird vom neuen Hub wieder geladen
    task.spawn(fn)
end

--------------------------------------------------------------------
-- Tab: MAIN
--------------------------------------------------------------------
local Main = Hub:CreateTab("Main")
Main:AddSection("Modul laden (GitHub Raw)")

local urlBox = Main:AddTextbox("URL", "https://raw.githubusercontent.com/...", function() end)
Main:AddButton("Modul laden", function()
    local u = urlBox:Get()
    task.spawn(function() Hub:LoadModule(u) end)
end)

Main:AddSection("Geladene Module")
local ModuleList = Main:AddHolder(4)

function Hub:_RefreshList()
    for _, c in ipairs(ModuleList:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end -- Verbindungen werden mit zerstört
    end
    local count = 0
    for name, rec in pairs(self.Modules) do
        count += 1
        local row = Create("Frame", {
            Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Theme.Element,
            BorderSizePixel = 0, LayoutOrder = count, Parent = ModuleList,
        }, { Corner(6) })
        Create("TextLabel", {
            Text = name, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
            TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
            Size = UDim2.new(1, -130, 1, 0), Position = UDim2.fromOffset(10, 0),
            TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
        })
        local function small(text, x, color)
            return Create("TextButton", {
                Text = text, Font = Theme.FontBold, TextSize = 12, TextColor3 = Theme.Text,
                BackgroundColor3 = color, Size = UDim2.fromOffset(56, 22),
                Position = UDim2.new(1, x, 0.5, -11), BorderSizePixel = 0, Parent = row,
            }, { Corner(5) })
        end
        local reload = small("Reload", -124, Theme.ElementHi)
        local unload = small("Unload", -64, Theme.Danger)
        unload.Activated:Connect(function()
            task.defer(function() Hub:UnloadModule(name) end)
        end)
        reload.Activated:Connect(function()
            if rec.Url then
                task.spawn(function() Hub:LoadModule(rec.Url) end)
            else
                Hub:Notify("Reload nur für URL-Module")
            end
        end)
    end
    if count == 0 then
        Create("TextLabel", {
            Text = "Noch keine Module geladen.", Font = Theme.Font, TextSize = 13,
            TextColor3 = Theme.SubText, BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 24), Parent = ModuleList,
        })
    end
end
Hub:_RefreshList()

Main:AddSection("Farbschema")
do
    local labels = {"Farbe 1 – Akzent", "Farbe 2 – Hintergrund", "Farbe 3 – Oberfläche"}
    local names = {}
    for _, p in ipairs(Scheme.Presets) do table.insert(names, p.Name) end
    table.insert(names, Scheme.CustomName)

    local pickers = {}
    local schemeDd

    -- Vorlage oder zuletzt benutzerdefiniertes Schema anwenden
    local function choose(name)
        local preset = Scheme.Find(name)
        local cols = Scheme.Copy(preset and preset.Colors or Scheme.Custom)
        Hub:SetScheme(preset and preset.Name or Scheme.CustomName, cols)
        for i = 1, 3 do pickers[i]:Set(cols[i], true) end
    end

    schemeDd = Main:AddDropdown("Schema", names, Hub.SchemeName, choose)

    local start = {Hub.SchemeColor1, Hub.SchemeColor2, Hub.SchemeColor3}
    for i = 1, 3 do
        pickers[i] = Main:AddColorPicker(labels[i], start[i], function(c)
            local cols = {}
            for j = 1, 3 do cols[j] = (j == i) and c or pickers[j]:Get() end
            Hub:SetSchemeLive(Scheme.CustomName, cols)
            schemeDd:Set(Scheme.CustomName, true)
        end)
    end
    Main:AddButton("Zurück zu Standard (Grün)", function()
        local p = Scheme.Presets[1]
        schemeDd:Set(p.Name, true)
        choose(p.Name)
    end)

    ----------------------------------------------------------------
    -- Erststart-Dialog: Farbschema wählen (3 Vorlagen + Benutzerdefiniert)
    ----------------------------------------------------------------
    local function showDialog()
        local dlg = Create("Frame", {
            Name = "SchemeDialog", Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 1, -38),
            BackgroundColor3 = Theme.Background, BorderSizePixel = 0,
            Active = true, ZIndex = 20, Parent = Window, -- Active: blockiert Klicks auf das Fenster darunter
        })
        Create("TextLabel", {
            Text = "Willkommen! Wähle dein Farbschema", Font = Theme.FontBold, TextSize = 18,
            TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
            BackgroundTransparency = 1, Size = UDim2.new(1, -32, 0, 24),
            Position = UDim2.fromOffset(16, 12), Parent = dlg,
        })
        Create("TextLabel", {
            Text = "Jedes Schema besteht aus 3 Farben. Du kannst es später im Main-Tab ändern.",
            Font = Theme.Font, TextSize = 12, TextColor3 = Theme.SubText,
            TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
            Size = UDim2.new(1, -32, 0, 16), Position = UDim2.fromOffset(16, 38), Parent = dlg,
        })

        local row = Create("Frame", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 64),
            Size = UDim2.new(1, -32, 0, 78), Parent = dlg,
        }, {
            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
            }),
        })

        local panel = Create("ScrollingFrame", { -- Farbwähler für "Benutzerdefiniert"
            BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
            Position = UDim2.fromOffset(16, 150), Size = UDim2.new(1, -32, 1, -198),
            ScrollBarThickness = 3, CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = dlg,
        }, {
            Create("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}),
        })
        AccentProp(panel, "ScrollBarImageColor3")

        local cards, selected, pick, customCard = {}, Hub.SchemeName, nil, nil

        local function refresh()
            for _, c in ipairs(cards) do c.Stroke.Enabled = (c.Name == selected) end
            panel.Visible = (selected == Scheme.CustomName)
        end
        local function setSwatches(card, colors)
            for i = 1, 3 do card.Swatches[i].BackgroundColor3 = colors[i] end
        end

        local function makeCard(name, colors)
            local card = Create("Frame", {
                BackgroundColor3 = Theme.Element, BorderSizePixel = 0,
                Size = UDim2.new(0.25, -6, 1, 0), LayoutOrder = #cards + 1, Parent = row,
            }, { Corner(8) })
            local st = Stroke(Theme.Accent, 2)
            st.Enabled = false
            st.Parent = card
            BindAccent(st, function(c) st.Color = c end)

            local sw = Create("Frame", {
                BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 8),
                Size = UDim2.new(1, -16, 0, 36), Parent = card,
            }, {
                Create("UIListLayout", {
                    FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4),
                    SortOrder = Enum.SortOrder.LayoutOrder,
                }),
            })
            local entry = {Name = name, Stroke = st, Swatches = {}}
            for i = 1, 3 do
                local s = Create("Frame", {
                    Size = UDim2.new(1 / 3, -3, 1, 0), BorderSizePixel = 0,
                    BackgroundColor3 = colors[i], LayoutOrder = i, Parent = sw,
                }, { Corner(5) })
                s:SetAttribute("NoRecolor", true) -- echte Farbe, nicht mit dem Theme umfärben
                entry.Swatches[i] = s
            end
            Create("TextLabel", {
                Text = name, Font = Theme.FontBold, TextSize = 13, TextColor3 = Theme.Text,
                TextWrapped = true, BackgroundTransparency = 1,
                Position = UDim2.fromOffset(4, 46), Size = UDim2.new(1, -8, 0, 26), Parent = card,
            })
            local hit = Create("TextButton", {
                Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = card,
            })
            hit.Activated:Connect(function() pick(name) end)
            table.insert(cards, entry)
            return entry
        end

        for _, p in ipairs(Scheme.Presets) do makeCard(p.Name, p.Colors) end
        customCard = makeCard(Scheme.CustomName, Scheme.Custom)

        -- Farbwähler im Custom-Panel (nutzt die normalen Tab-Elemente)
        local pt = setmetatable({Page = panel, _order = 0}, Tab)
        local dpick = {}
        for i = 1, 3 do
            dpick[i] = pt:AddColorPicker(labels[i], Scheme.Custom[i], function(c)
                local cols = {}
                for j = 1, 3 do cols[j] = (j == i) and c or dpick[j]:Get() end
                Hub:SetSchemeLive(Scheme.CustomName, cols)
                setSwatches(customCard, cols)
            end)
        end

        pick = function(name)
            selected = name
            local preset = Scheme.Find(name)
            local cols = Scheme.Copy(preset and preset.Colors or Scheme.Custom)
            Hub:SetScheme(preset and preset.Name or Scheme.CustomName, cols)
            if not preset then
                for i = 1, 3 do dpick[i]:Set(cols[i], true) end
                setSwatches(customCard, cols)
            end
            refresh()
        end

        local ok = Create("TextButton", {
            Text = "Übernehmen", Font = Theme.FontBold, TextSize = 14, TextColor3 = Theme.Background,
            BackgroundColor3 = Theme.Accent, Size = UDim2.fromOffset(140, 32),
            AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -12),
            AutoButtonColor = false, BorderSizePixel = 0, Parent = dlg,
        }, { Corner(6) })
        AccentProp(ok, "BackgroundColor3")
        ok.Activated:Connect(function()
            local cols = {Hub.SchemeColor1, Hub.SchemeColor2, Hub.SchemeColor3}
            for i = 1, 3 do pickers[i]:Set(cols[i], true) end -- Main-Tab angleichen
            schemeDd:Set(Hub.SchemeName, true)
            saveConfig()
            dlg:Destroy()
        end)

        refresh()
    end

    if FirstRun then showDialog() end
end

Main:AddSection("Fenster")
Main:AddButton("Fenster zurücksetzen (Position)", function()
    Window.Position = UDim2.fromScale(0.5, 0.5)
    OpenBtn.Position = UDim2.new(0, 12, 0.5, -21)
    Config.Window, Config.OpenBtn = nil, nil
    saveConfig()
    Hub:Notify("Fenster- und M-Button-Position zurückgesetzt")
end)
Main:AddLabel("Fenster verschieben: Titelleiste ziehen (PC + Mobile)")
Main:AddLabel("Tipp: Das Suchfeld oben in der Tab-Leiste durchsucht auch alle Einstellungen in allen Tabs, nicht nur Tab-Namen.")

Main:AddSection("Hub")
local updPara = Main:AddParagraph("MinekralexHub v" .. Hub.Version, "Update-Status: noch nicht geprüft.")
Hub._onUpdateStatus = function(msg) updPara:Set("Update-Status: " .. msg) end
Main:AddButton("Nach Updates suchen", function()
    task.spawn(function() Hub:CheckUpdate(false) end)
end)
Main:AddButton("Update installieren", function()
    task.spawn(function() Hub:InstallUpdate() end)
end)
Main:AddSeparator()
Main:AddLabel("Ein-/Ausblenden: RightShift  |  Button 'M' (PC + Mobile): ziehen = verschieben, tippen = öffnen")
Main:AddButton("Hub komplett entladen", function() Hub:Destroy() end)

--------------------------------------------------------------------
-- Tab: UNIVERSAL
--------------------------------------------------------------------
local Uni = Hub:CreateTab("Universal")

local function getHum()
    local c = LocalPlayer.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function getRoot()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

--------------------------------------------------------------------
-- Bewegung (WalkSpeed/JumpPower werden gegen Resets gehalten)
--------------------------------------------------------------------
Uni:AddSection("Bewegung")

local wantSpeed, wantJump
local origSpeed, origJump
local lockStats = true
local statConns = {}

local function clearStatConns()
    for _, c in ipairs(statConns) do pcall(function() c:Disconnect() end) end
    table.clear(statConns)
end

local function applyStats(h)
    if wantSpeed and h.WalkSpeed ~= wantSpeed then h.WalkSpeed = wantSpeed end
    if wantJump then
        if not h.UseJumpPower then h.UseJumpPower = true end
        if h.JumpPower ~= wantJump then h.JumpPower = wantJump end
    end
end

local function hookHumanoid(h)
    clearStatConns()
    if not h then return end
    local function onChange()
        if lockStats then applyStats(h) end
    end
    table.insert(statConns, h:GetPropertyChangedSignal("WalkSpeed"):Connect(onChange))
    table.insert(statConns, h:GetPropertyChangedSignal("JumpPower"):Connect(onChange))
    table.insert(statConns, h:GetPropertyChangedSignal("UseJumpPower"):Connect(onChange))
end

Uni:AddSlider("WalkSpeed", 16, 200, 16, function(v)
    wantSpeed = v
    local h = getHum()
    if h then
        if not origSpeed then origSpeed = h.WalkSpeed end
        h.WalkSpeed = v
    end
end)
Uni:AddSlider("JumpPower", 50, 300, 50, function(v)
    wantJump = v
    local h = getHum()
    if h then
        if not origJump then origJump = h.JumpPower end
        h.UseJumpPower = true
        h.JumpPower = v
    end
end)
Uni:AddToggle("Werte gegen Spiel-Resets halten", true, function(s)
    lockStats = s
    if s then
        local h = getHum()
        if h then applyStats(h) end
    end
end)

Hub:Connect(LocalPlayer.CharacterAdded, function(char)
    local h = char:WaitForChild("Humanoid", 5)
    if h then
        hookHumanoid(h)
        task.wait(0.2)
        applyStats(h)
    end
end)
task.spawn(function()
    local h = getHum()
    if h then hookHumanoid(h) end
end)

table.insert(Hub._stoppers, function()
    clearStatConns()
    local h = getHum()
    if h then
        if wantSpeed and origSpeed then h.WalkSpeed = origSpeed end
        if wantJump and origJump then h.JumpPower = origJump end
    end
end)

local infJump = false
Uni:AddToggle("Infinite Jump", false, function(s) infJump = s end)
Hub:Connect(UIS.JumpRequest, function()
    if infJump then
        local h = getHum()
        if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

local noclip = false
Uni:AddToggle("Noclip", false, function(s) noclip = s end)
Hub:Connect(RunService.Stepped, function()
    if noclip and LocalPlayer.Character then
        for _, p in ipairs(LocalPlayer.Character:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
        end
    end
end)

--------------------------------------------------------------------
-- Click TP (PC: Strg + Linksklick | Mobile: Tippen auf die Welt)
--------------------------------------------------------------------
local clickTp = false
Uni:AddToggle("Click TP", false, function(s) clickTp = s end)

-- fromMouseLocation = true  -> Koordinaten von UIS:GetMouseLocation()
-- fromMouseLocation = false -> Koordinaten von Input/TouchTap (Inset-bereinigt)
local function rayAt(x, y, fromMouseLocation)
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local ray = fromMouseLocation and cam:ViewportPointToRay(x, y) or cam:ScreenPointToRay(x, y)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {LocalPlayer.Character}
    return Workspace:Raycast(ray.Origin, ray.Direction * 3000, params)
end

local function doClickTp(x, y, fromMouseLocation)
    local root = getRoot()
    if not root then return end
    local res = rayAt(x, y, fromMouseLocation)
    if res then
        local rot = root.CFrame - root.CFrame.Position -- Blickrichtung behalten
        root.CFrame = CFrame.new(res.Position + Vector3.new(0, 3, 0)) * rot
    end
end

-- PC
Hub:Connect(UIS.InputBegan, function(i, gpe)
    if gpe or not clickTp then return end
    if i.UserInputType == Enum.UserInputType.MouseButton1
    and (UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)) then
        local m = UIS:GetMouseLocation()
        doClickTp(m.X, m.Y, true)
    end
end)

-- Mobile (Tap auf die Spielwelt, nicht auf UI)
Hub:Connect(UIS.TouchTap, function(positions, gpe)
    if gpe or not clickTp or not positions[1] then return end
    doClickTp(positions[1].X, positions[1].Y, false)
end)

--------------------------------------------------------------------
-- Fly (PC: WASD + Space/E hoch, Shift/Q runter | Mobile: Thumbstick + ▲/▼)
--------------------------------------------------------------------
local flyOn       = false
local flySpeed    = 60
local flyUpHeld   = false   -- Mobile-Buttons
local flyDownHeld = false
local flyBV, flyBG

-- Mobile Auf/Ab-Buttons (nur sichtbar, wenn Fly an + Touchgerät)
local FlyPad = Create("Frame", {
    Name = "FlyPad", BackgroundTransparency = 1, Visible = false,
    Size = UDim2.fromOffset(64, 140), Position = UDim2.new(1, -84, 0.5, -20),
    Parent = Gui,
})
local function FlyBtn(text, y, flag)
    local st = Stroke(Theme.Accent, 1.5)
    AccentProp(st, "Color")
    local b = Create("TextButton", {
        Text = text, Font = Theme.FontBold, TextSize = 24, TextColor3 = Theme.Text,
        BackgroundColor3 = Theme.Element, BackgroundTransparency = 0.15,
        Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(0, y),
        AutoButtonColor = false, BorderSizePixel = 0, Parent = FlyPad,
    }, { Corner(32), st })
    local function down(i)
        if isPointerStart(i) then
            flag(true); Tween(b, {BackgroundColor3 = Theme.Accent})
        end
    end
    local function up(i)
        if isPointerStart(i) then
            flag(false); Tween(b, {BackgroundColor3 = Theme.Element})
        end
    end
    Hub:Connect(b.InputBegan, down)
    Hub:Connect(b.InputEnded, up)
    return b
end
FlyBtn("▲", 0,  function(v) flyUpHeld = v end)
FlyBtn("▼", 76, function(v) flyDownHeld = v end)

local function stopFly()
    flyUpHeld, flyDownHeld = false, false
    if flyBV then flyBV:Destroy() flyBV = nil end
    if flyBG then flyBG:Destroy() flyBG = nil end
    local h = getHum()
    if h then
        h.PlatformStand = false
        pcall(function() h:ChangeState(Enum.HumanoidStateType.GettingUp) end)
    end
end

local function startFly()
    local root, hum = getRoot(), getHum()
    if not root or not hum then return false end
    if flyBV then flyBV:Destroy() end
    if flyBG then flyBG:Destroy() end
    flyBV = Create("BodyVelocity", {
        Name = "MKFlyVel", MaxForce = Vector3.new(1e6, 1e6, 1e6),
        Velocity = Vector3.zero, P = 1e4, Parent = root,
    })
    flyBG = Create("BodyGyro", {
        Name = "MKFlyGyro", MaxTorque = Vector3.new(1e6, 1e6, 1e6),
        P = 1e4, D = 500, CFrame = root.CFrame, Parent = root,
    })
    hum.PlatformStand = true
    return true
end
table.insert(Hub._stoppers, stopFly)

Uni:AddToggle("Fly", false, function(s)
    flyOn = s
    FlyPad.Visible = s and UIS.TouchEnabled
    if s then
        if not startFly() then Hub:Notify("Charakter nicht gefunden") end
    else
        stopFly()
    end
end)
Uni:AddSlider("Fly Speed", 10, 300, 60, function(v) flySpeed = v end, 5)
Uni:AddLabel("PC: WASD, Space/E hoch, Shift/Q runter  |  Mobile: Stick + ▲▼")

Hub:Connect(RunService.RenderStepped, function()
    if not flyOn then return end
    local root, hum, cam = getRoot(), getHum(), Workspace.CurrentCamera
    if not root or not hum or not cam then return end

    -- Falls Objekte fehlen (z.B. nach Respawn), neu erstellen
    if not flyBV or flyBV.Parent ~= root or not flyBG or flyBG.Parent ~= root then
        startFly()
    end
    if not flyBV or not flyBG then return end
    if not hum.PlatformStand then hum.PlatformStand = true end

    -- Bewegung: Humanoid.MoveDirection deckt WASD UND Mobile-Thumbstick ab
    local md = hum.MoveDirection
    local look = cam.CFrame.LookVector
    local flatLook = Vector3.new(look.X, 0, look.Z)
    flatLook = flatLook.Magnitude > 0.01 and flatLook.Unit or Vector3.new(0, 0, -1)
    local right = cam.CFrame.RightVector
    local flatRight = Vector3.new(right.X, 0, right.Z)
    flatRight = flatRight.Magnitude > 0.01 and flatRight.Unit or Vector3.new(1, 0, 0)

    local fwdAmt  = md:Dot(flatLook)
    local sideAmt = md:Dot(flatRight)
    -- Kamera-Neigung wirkt aufs Vorwärtsfliegen (Blick nach oben = aufwärts)
    local dir = look * fwdAmt + flatRight * sideAmt

    -- Vertikal (Tasten nur wenn keine Textbox fokussiert ist)
    local vert = 0
    if not UIS:GetFocusedTextBox() then
        if UIS:IsKeyDown(Enum.KeyCode.Space) or UIS:IsKeyDown(Enum.KeyCode.E) then vert += 1 end
        if UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.Q) then vert -= 1 end
    end
    if flyUpHeld then vert += 1 end
    if flyDownHeld then vert -= 1 end
    vert = math.clamp(vert, -1, 1)

    flyBV.Velocity = dir * flySpeed + Vector3.new(0, vert * flySpeed, 0)
    flyBG.CFrame = CFrame.new(root.Position, root.Position + flatLook)
end)

Hub:Connect(LocalPlayer.CharacterAdded, function()
    flyBV, flyBG = nil, nil -- alte Objekte sind mit dem Charakter weg
    if flyOn then
        task.wait(0.6)
        if flyOn then startFly() end
    end
end)

-- Gravity (nur lokal bei dir, ändert die Physik auf deinem Client)
local DEFAULT_GRAVITY = Workspace.Gravity
local gravityOn = false
Uni:AddToggle("Custom Gravity", false, function(s)
    gravityOn = s
    if not s then Workspace.Gravity = DEFAULT_GRAVITY end
end)
Uni:AddSlider("Gravity", 0, 400, DEFAULT_GRAVITY, function(v)
    if gravityOn then Workspace.Gravity = v end
end, 1)
table.insert(Hub._stoppers, function()
    if gravityOn then Workspace.Gravity = DEFAULT_GRAVITY end
end)

--------------------------------------------------------------------
-- Spieler (Dropdown mit automatischer Spielerliste)
--------------------------------------------------------------------
Uni:AddSection("Spieler")
local playerDd = Uni:AddPlayerDropdown("Spieler", function() end)
Uni:AddButton("Zu Spieler teleportieren", function()
    local name = playerDd:Get()
    local target = name and Players:FindFirstChild(name)
    local tr = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
    local r = getRoot()
    if not tr then Hub:Notify("Spieler/Charakter nicht gefunden") return end
    if not r then Hub:Notify("Charakter nicht gefunden") return end
    r.CFrame = tr.CFrame * CFrame.new(0, 0, 3)
end)

--------------------------------------------------------------------
-- Waypoints (eigene Namen, einzeln löschbar, pro Spiel/Place gespeichert)
--------------------------------------------------------------------
Uni:AddSection("Waypoints")

-- Waypoints liegen in minekralexhub.json unter Config.Waypoints[PlaceId]
local WP_KEY = tostring(game.PlaceId)
local Waypoints = {} -- Liste: {Name=, X=, Y=, Z=}

local function saveWaypoints()
    if type(Config.Waypoints) ~= "table" then Config.Waypoints = {} end
    Config.Waypoints[WP_KEY] = Waypoints
    saveConfig()
end

do
    local list = type(Config.Waypoints) == "table" and Config.Waypoints[WP_KEY] or nil
    if type(list) == "table" then
        Waypoints = list
    else
        -- alte Datei aus v1.4 übernehmen
        local data = readJson(LEGACY_DIR .. "/waypoints_" .. WP_KEY .. ".json")
        if data then
            if type(data[1]) == "table" and data[1].Name then
                Waypoints = data
            else
                for slot = 1, 4 do -- ganz altes Format (Slot 1-4)
                    local p = data[tostring(slot)] or data[slot]
                    if type(p) == "table" and p.X and p.Y and p.Z then
                        table.insert(Waypoints, {Name = "Slot " .. slot, X = p.X, Y = p.Y, Z = p.Z})
                    end
                end
            end
            saveWaypoints()
        end
    end
end

local wpNameBox = Uni:AddTextbox("Name", "z.B. Basis", function() end)
local wpHolder  = Uni:AddHolder(4)

local function refreshWaypoints()
    for _, c in ipairs(wpHolder:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end
    end
    if #Waypoints == 0 then
        Create("TextLabel", {
            Text = "Keine Waypoints gespeichert.", Font = Theme.Font, TextSize = 13,
            TextColor3 = Theme.SubText, BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 24), Parent = wpHolder,
        })
        return
    end
    for idx, wp in ipairs(Waypoints) do
        local row = Create("Frame", {
            Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Theme.Element,
            BorderSizePixel = 0, LayoutOrder = idx, Parent = wpHolder,
        }, { Corner(6) })
        Create("TextLabel", {
            Text = tostring(wp.Name), Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1, Size = UDim2.new(1, -110, 0, 20),
            Position = UDim2.fromOffset(10, 3), Parent = row,
        })
        Create("TextLabel", {
            Text = string.format("%.0f, %.0f, %.0f", wp.X, wp.Y, wp.Z),
            Font = Theme.Font, TextSize = 11, TextColor3 = Theme.SubText,
            TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
            Size = UDim2.new(1, -110, 0, 14), Position = UDim2.fromOffset(10, 22), Parent = row,
        })
        local function small(text, x, w, color)
            return Create("TextButton", {
                Text = text, Font = Theme.FontBold, TextSize = 12, TextColor3 = Theme.Text,
                BackgroundColor3 = color, Size = UDim2.fromOffset(w, 22),
                Position = UDim2.new(1, x, 0.5, -11), BorderSizePixel = 0, Parent = row,
            }, { Corner(5) })
        end
        local tp  = small("TP", -92, 46, Theme.ElementHi)
        local del = small("✕", -42, 32, Theme.Danger)
        tp.Activated:Connect(function()
            local r = getRoot()
            if not r then Hub:Notify("Charakter nicht gefunden") return end
            r.CFrame = CFrame.new(wp.X, wp.Y, wp.Z)
        end)
        del.Activated:Connect(function()
            table.remove(Waypoints, idx)
            saveWaypoints()
            refreshWaypoints()
            Hub:Notify("Waypoint gelöscht: " .. tostring(wp.Name))
        end)
    end
end

Uni:AddButton("Aktuelle Position speichern", function()
    local r = getRoot()
    if not r then Hub:Notify("Charakter nicht gefunden") return end
    local name = (wpNameBox:Get():gsub("^%s+", ""):gsub("%s+$", ""))
    if name == "" then
        local n = #Waypoints + 1
        name = "Waypoint " .. n
        local function exists(nm)
            for _, w in ipairs(Waypoints) do if w.Name == nm then return true end end
            return false
        end
        while exists(name) do n += 1; name = "Waypoint " .. n end
    end
    local pos = r.Position
    local replaced = false
    for _, w in ipairs(Waypoints) do
        if w.Name == name then
            w.X, w.Y, w.Z = pos.X, pos.Y, pos.Z
            replaced = true
            break
        end
    end
    if not replaced then
        table.insert(Waypoints, {Name = name, X = pos.X, Y = pos.Y, Z = pos.Z})
    end
    saveWaypoints()
    refreshWaypoints()
    wpNameBox:Set("")
    Hub:Notify((replaced and "Waypoint aktualisiert: " or "Waypoint gespeichert: ") .. name)
end)
Uni:AddButton("Alle Waypoints löschen", function()
    Waypoints = {}
    saveWaypoints()
    refreshWaypoints()
    Hub:Notify("Alle Waypoints gelöscht")
end)
refreshWaypoints()

--------------------------------------------------------------------
-- Welt
--------------------------------------------------------------------
Uni:AddSection("Welt")
local lightBackup
Uni:AddToggle("Fullbright", false, function(s)
    if s then
        lightBackup = lightBackup or {
            Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime,
            FogEnd = Lighting.FogEnd, GlobalShadows = Lighting.GlobalShadows,
            Ambient = Lighting.Ambient,
        }
        Lighting.Brightness = 2; Lighting.ClockTime = 14
        Lighting.FogEnd = 1e6; Lighting.GlobalShadows = false
        Lighting.Ambient = Color3.new(1, 1, 1)
    elseif lightBackup then
        for k, v in pairs(lightBackup) do Lighting[k] = v end
    end
end)
table.insert(Hub._stoppers, function()
    if lightBackup then
        for k, v in pairs(lightBackup) do Lighting[k] = v end
    end
end)

--------------------------------------------------------------------
-- Part-Inspector (Klick/Tipp auf ein Objekt -> Name, Klasse, Pfad)
--------------------------------------------------------------------
Uni:AddSection("Part-Inspector")

local inspectOn = false
local inspectBox
local inspectName, inspectPath = "", ""

local inspPara = Uni:AddParagraph("Inspector aktivieren, dann Objekt anklicken (PC) bzw. antippen (Mobile).")

local function luaSegment(name)
    if name:match("^[%a_][%w_]*$") then return "." .. name end
    local esc = name:gsub("\\", "\\\\")
    esc = esc:gsub('"', '\\"')
    return '["' .. esc .. '"]'
end

local function getLuaPath(inst)
    local chain, cur = {}, inst
    while cur and cur ~= game do
        table.insert(chain, 1, cur)
        cur = cur.Parent
    end
    if cur ~= game or #chain == 0 then return inst:GetFullName() end
    local s = 'game:GetService("' .. chain[1].ClassName .. '")'
    for i = 2, #chain do s = s .. luaSegment(chain[i].Name) end
    return s
end

local function clearInspectBox()
    if inspectBox then inspectBox:Destroy() inspectBox = nil end
end
table.insert(Hub._stoppers, clearInspectBox)

local function inspect(inst)
    inspectName = inst.Name
    inspectPath = getLuaPath(inst)
    inspPara.Body.TextColor3 = Theme.Text
    inspPara:Set(string.format("Name: %s\nKlasse: %s\nPfad: %s",
        inst.Name, inst.ClassName, inspectPath))
    clearInspectBox()
    if inst:IsA("BasePart") and not inst:IsA("Terrain") then
        inspectBox = Create("SelectionBox", {
            Adornee = inst, Color3 = Theme.Accent, LineThickness = 0.03,
            SurfaceColor3 = Theme.Accent, SurfaceTransparency = 0.85,
            Parent = Gui,
        })
    end
end

local function pickAt(x, y, fromMouseLocation)
    local res = rayAt(x, y, fromMouseLocation)
    if res and res.Instance then
        inspect(res.Instance)
    else
        Hub:Notify("Nichts getroffen")
    end
end

Uni:AddToggle("Part-Inspector", false, function(s)
    inspectOn = s
    if not s then clearInspectBox() end
end)

local function copyText(txt, what)
    if txt == "" then Hub:Notify("Noch nichts ausgewählt") return end
    if type(setclipboard) == "function" then
        setclipboard(txt)
        Hub:Notify(what .. " kopiert")
    else
        Hub:Notify("setclipboard wird vom Executor nicht unterstützt")
    end
end
Uni:AddButton("Pfad kopieren", function() copyText(inspectPath, "Pfad") end)
Uni:AddButton("Name kopieren", function() copyText(inspectName, "Name") end)

-- PC: normaler Linksklick (Strg + Klick bleibt für Click TP frei)
Hub:Connect(UIS.InputBegan, function(i, gpe)
    if gpe or not inspectOn then return end
    if i.UserInputType == Enum.UserInputType.MouseButton1
    and not UIS:IsKeyDown(Enum.KeyCode.LeftControl)
    and not UIS:IsKeyDown(Enum.KeyCode.RightControl) then
        local m = UIS:GetMouseLocation()
        pickAt(m.X, m.Y, true)
    end
end)

-- Mobile: Tippen auf die Spielwelt
Hub:Connect(UIS.TouchTap, function(positions, gpe)
    if gpe or not inspectOn or not positions[1] then return end
    pickAt(positions[1].X, positions[1].Y, false)
end)

--------------------------------------------------------------------
-- Sonstiges
--------------------------------------------------------------------
Uni:AddSection("Sonstiges")
local afkOn = false
Uni:AddToggle("Anti-AFK", false, function(s) afkOn = s end)
Hub:Connect(LocalPlayer.Idled, function()
    if afkOn then
        local vu = game:GetService("VirtualUser")
        vu:CaptureController()
        vu:ClickButton2(Vector2.new())
    end
end)
Uni:AddButton("Charakter zurücksetzen", function()
    local h = getHum(); if h then h.Health = 0 end
end)

-- Rejoin: gleicher Server (wenn möglich), sonst neuer Server
Uni:AddButton("Rejoin (gleicher Server)", function()
    local alone = #Players:GetPlayers() <= 1
    if alone or game.JobId == "" then
        -- Allein im Server: den Server gibt es nach dem Verlassen nicht mehr
        Hub:Notify("Du bist allein – Rejoin in neuen Server")
        TeleportService:Teleport(game.PlaceId, LocalPlayer)
        return
    end
    local failConn
    failConn = TeleportService.TeleportInitFailed:Connect(function(plr)
        if plr == LocalPlayer then
            if failConn then failConn:Disconnect() end
            Hub:Notify("Server nicht erreichbar – wechsle in neuen Server")
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        end
    end)
    task.delay(20, function() if failConn then failConn:Disconnect() end end)
    local ok = pcall(function()
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
    end)
    if not ok then
        if failConn then failConn:Disconnect() end
        TeleportService:Teleport(game.PlaceId, LocalPlayer)
    end
end)
Uni:AddButton("Rejoin (neuer Server)", function()
    TeleportService:Teleport(game.PlaceId, LocalPlayer)
end)

--------------------------------------------------------------------
-- Destroy / Start
--------------------------------------------------------------------
function Hub:Destroy()
    self._noSave = true -- Modulliste beim Entladen NICHT überschreiben
    flyOn = false
    endDrag()
    for _, fn in ipairs(self._stoppers) do pcall(fn) end
    for name in pairs(self.Modules) do self:UnloadModule(name) end
    for _, c in ipairs(self._conns) do pcall(function() c:Disconnect() end) end
    table.clear(self._conns)
    table.clear(AccentBinds)
    if Gui then Gui:Destroy() end
    if genv.MinekralexHub == self then genv.MinekralexHub = nil end
end

Hub:Connect(CloseBtn.Activated, function() Hub:Destroy() end)

genv.MinekralexHub = Hub
Hub:SelectTab(Main)
Hub:Notify("MinekralexHubUi v" .. Hub.Version .. " geladen")

-- Start-Animation
Window.GroupTransparency = 1
WinScale.Scale = 0.9
SetOpen(true)

-- Gespeicherte Module automatisch laden
task.spawn(function()
    local urls = readModuleList()
    Hub._noSave = true -- während Autoload nicht zwischenspeichern
    for _, url in ipairs(urls) do
        if type(url) == "string" then Hub:LoadModule(url) end
    end
    Hub._noSave = false
    saveModuleList()
    Hub:SelectTab(Main)
end)

-- Automatische Update-Prüfung (nur wenn eine URL gesetzt ist)
if UPDATE.AutoCheck and (UPDATE.VersionUrl ~= "" or UPDATE.ScriptUrl ~= "") then
    task.spawn(function() Hub:CheckUpdate(true) end)
end

return Hub
