--[[
    EventTrigger (für MinekralexHubUi v1.5+)
]]

local EventTrigger = {Name = "EventTrigger"}

function EventTrigger.Init(api)
    local Players    = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UIS        = game:GetService("UserInputService")
    local Player     = Players.LocalPlayer
    local Mouse      = Player:GetMouse()

    local MODE_TAP    = "Tippen (Touch)"
    local MODE_CLICK  = "Doppelklick (PC)"
    local TGT_PART    = "Einzelner Part"
    local TGT_MODEL   = "Ganzes Model"
    local FLT_EXCLUDE = "Nicht diese Namen feuern"
    local FLT_ONLY    = "Nur genau diese Namen feuern"
    local DEFAULT_LIST = "kill,slap,rainbow"

    local S = {
        Enabled     = false,
        Mode        = UIS.TouchEnabled and MODE_TAP or MODE_CLICK,
        Target      = TGT_PART,
        Loop        = false,
        Interval    = 1,
        ShowHud     = true,
        Exclude     = {},
        FilterMode  = FLT_EXCLUDE,
        DoubleClick = 0.5,

        -- Remotes
        RLoop       = false,
        RInterval   = 1,
        RFilter     = "",
        RArgsText   = "",
    }

    local Selected = nil          -- BasePart oder Model
    local TouchCount = 0
    local lastClick, loopAcc, rLoopAcc = 0, 0, 0
    local UpdateHud, SetLoop, SetRLoop
    local selLabel, loopToggle, rLoopToggle, remoteLabel
    local rArgsBox -- wird weiter unten im UI gesetzt (RemoteSpy schreibt hier hinein)

    local Remotes, RemoteIndex = {}, 0

    ------------------------------------------------------------
    -- Gespeicherte Daten (modules/EventTrigger.json)
    ------------------------------------------------------------
    local data = api.LoadData()
    local saveToken = 0
    local function save() -- gedrosselt, damit Slider-Ziehen nicht ständig schreibt
        saveToken += 1
        local t = saveToken
        task.delay(0.5, function()
            if t == saveToken then api.SaveData(data) end
        end)
    end

    local function ParseList(text)
        local list = {}
        for w in tostring(text):gmatch("[^,]+") do
            w = w:match("^%s*(.-)%s*$"):lower()
            if w ~= "" then table.insert(list, w) end
        end
        return list
    end

    -- kleiner Helfer zum Erzeugen von Instanzen
    local function mk(class, props, parent)
        local o = Instance.new(class)
        for k, v in pairs(props) do o[k] = v end
        o.Parent = parent
        return o
    end

    -- gespeicherte Werte übernehmen (mit Typprüfung)
    do
        if data.Mode == MODE_TAP or data.Mode == MODE_CLICK then S.Mode = data.Mode end
        if data.Target == TGT_PART or data.Target == TGT_MODEL then S.Target = data.Target end
        if data.FilterMode == FLT_EXCLUDE or data.FilterMode == FLT_ONLY then S.FilterMode = data.FilterMode end
        if type(data.ShowHud) == "boolean" then S.ShowHud = data.ShowHud end
        if tonumber(data.Interval) then S.Interval = math.clamp(tonumber(data.Interval), 0.1, 5) end
        if tonumber(data.RInterval) then S.RInterval = math.clamp(tonumber(data.RInterval), 0.1, 5) end
        if type(data.RFilter) == "string" then S.RFilter = data.RFilter end
        if type(data.RArgsText) == "string" then S.RArgsText = data.RArgsText end
        if type(data.ExcludeText) ~= "string" then data.ExcludeText = DEFAULT_LIST end
        S.Exclude = ParseList(data.ExcludeText)
    end

    ------------------------------------------------------------
    -- Auswahl-Rahmen (folgt der Akzentfarbe)
    ------------------------------------------------------------
    local Outline = Instance.new("SelectionBox")
    Outline.Color3 = api.SchemeColor1
    Outline.LineThickness = 0.05
    Outline.Parent = workspace.Terrain
    api:OnSchemeChanged(function(c1) Outline.Color3 = c1 end)

    ------------------------------------------------------------
    -- Touch: Hilfsfunktionen
    ------------------------------------------------------------
    local function IsExcluded(part)
        local n = part.Name:lower()

        -- Nur-Modus: feuert ausschließlich Parts, deren Name exakt in der Liste steht
        if S.FilterMode == FLT_ONLY then
            for _, w in ipairs(S.Exclude) do
                if w == n then return false end
            end
            return true
        end

        -- Ausschluss-Modus: Name (oder Model-Name) enthält ein Wort
        local pn = part.Parent and part.Parent.Name:lower() or ""
        for _, w in ipairs(S.Exclude) do
            if w ~= "" and (n:find(w, 1, true) or pn:find(w, 1, true)) then return true end
        end
        return false
    end

    local function HasTouch(part)
        return part and part.Parent and part:FindFirstChild("TouchInterest") ~= nil
    end

    -- Liefert alle feuerbaren Parts des aktuellen Ziels
    local function CollectTargets()
        local list = {}
        if not Selected or not Selected.Parent then return list end
        if Selected:IsA("BasePart") then
            if HasTouch(Selected) then table.insert(list, Selected) end
        else
            for _, p in ipairs(Selected:GetDescendants()) do
                if p:IsA("BasePart") and p:FindFirstChild("TouchInterest") and not IsExcluded(p) then
                    table.insert(list, p)
                end
            end
        end
        return list
    end

    local function UpdateLabel()
        if not Selected then
            selLabel:Set("Ausgewählt: –")
        elseif Selected:IsA("BasePart") then
            selLabel:Set("Ausgewählt: " .. Selected.Name ..
                (HasTouch(Selected) and " (Touch ✓)" or " (kein TouchInterest!)"))
        else
            selLabel:Set(("Ausgewählt: %s (%d Parts)"):format(Selected.Name, TouchCount))
        end
    end

    local function Deselect()
        Selected, TouchCount = nil, 0
        Outline.Adornee = nil
        if SetLoop then SetLoop(false) end
        if selLabel then UpdateLabel() end
    end

    local function Select(inst)
        if SetLoop then SetLoop(false) end -- neue Auswahl stoppt den Loop
        Selected = inst
        Outline.Adornee = inst
        TouchCount = #CollectTargets()
        UpdateLabel()
        if inst:IsA("BasePart") and not HasTouch(inst) then
            api:Notify(inst.Name .. ": kein TouchInterest – feuern bringt hier nichts", 3)
        end
    end

    local function PickablePart(inst)
        if not inst or not inst:IsA("BasePart") or inst:IsA("Terrain") then return nil end
        local char = Player.Character
        if char and inst:IsDescendantOf(char) then return nil end
        return inst
    end

    local function ModelFromPart(part)
        if not part or not part:IsA("BasePart") then return nil end
        local m = part.Parent
        if not (m and m:IsA("Model")) then m = part:FindFirstAncestorOfClass("Model") end
        if not m or Players:GetPlayerFromCharacter(m) then return nil end
        return m
    end

    local function ResolveTarget(part)
        if S.Target == TGT_PART then return PickablePart(part) end
        return ModelFromPart(part)
    end

    -- gibt Anzahl gefeuerter Parts zurück, -1 wenn Executor es nicht unterstützt
    local function FireTouch()
        if not Selected or not Selected.Parent then
            if Selected then Deselect() end
            return 0
        end
        if type(firetouchinterest) ~= "function" then return -1 end
        local char = Player.Character
        local root = char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
        if not root then return 0 end

        local n = 0
        for _, part in ipairs(CollectTargets()) do
            pcall(function()
                firetouchinterest(root, part, 0)
                firetouchinterest(root, part, 1)
            end)
            n += 1
        end
        return n
    end

    local function DoFireTouch()
        if not Selected then api:Notify("Erst ein Ziel auswählen", 2) return end
        local n = FireTouch()
        if n == -1 then
            api:Notify("firetouchinterest wird vom Executor nicht unterstützt", 4)
        elseif n == 0 then
            api:Notify("Nichts gefeuert (kein TouchInterest?)", 2)
        else
            api:Notify("Feuer: " .. n .. " Part(s)", 1.5)
        end
    end

    ------------------------------------------------------------
    -- Remotes: Hilfsfunktionen
    ------------------------------------------------------------
    local function IsRemote(inst)
        return inst:IsA("RemoteEvent") or inst:IsA("RemoteFunction")
            or inst:IsA("UnreliableRemoteEvent")
    end

    local function CurrentRemote()
        local r = Remotes[RemoteIndex]
        if r and r.Parent then return r end
        return nil
    end

    local function UpdateRemoteLabel()
        local r = Remotes[RemoteIndex]
        if not r then
            remoteLabel:Set("Remote: – (erst suchen)")
        elseif not r.Parent then
            remoteLabel:Set(("Remote %d/%d: %s (existiert nicht mehr)"):format(RemoteIndex, #Remotes, r.Name))
        else
            remoteLabel:Set(("Remote %d/%d: [%s] %s"):format(RemoteIndex, #Remotes, r.ClassName, r:GetFullName()))
        end
    end

    local function ScanRemotes()
        Remotes, RemoteIndex = {}, 0
        local filter = S.RFilter:lower()
        for _, inst in ipairs(game:GetDescendants()) do
            if IsRemote(inst) then
                local path = inst:GetFullName():lower()
                if filter == "" or path:find(filter, 1, true) then
                    table.insert(Remotes, inst)
                end
            end
        end
        table.sort(Remotes, function(a, b) return a:GetFullName() < b:GetFullName() end)
        if #Remotes > 0 then RemoteIndex = 1 end
        UpdateRemoteLabel()
        api:Notify(#Remotes .. " Remote(s) gefunden", 2)
    end

    local function StepRemote(dir)
        if #Remotes == 0 then api:Notify("Erst Remotes suchen", 2) return end
        RemoteIndex = ((RemoteIndex - 1 + dir) % #Remotes) + 1
        UpdateRemoteLabel()
    end

    -- Argumente: kommagetrennt. Unterstützt: Zahlen, true/false/nil, "Text" (Anführungszeichen),
    -- @player (LocalPlayer), @char (Character), @root (HumanoidRootPart), sonst Text.
    -- Hinweis: Kommas innerhalb von Texten werden nicht unterstützt.
    local function ParseArgs(text)
        local args, n = {}, 0
        text = tostring(text or "")
        if text:match("^%s*$") then return args, 0 end
        for raw in (text .. ","):gmatch("(.-),") do
            local s = raw:match("^%s*(.-)%s*$")
            local v
            local low = s:lower()
            if low == "true" then v = true
            elseif low == "false" then v = false
            elseif low == "nil" then v = nil
            elseif low == "@player" then v = Player
            elseif low == "@char" then v = Player.Character
            elseif low == "@root" then
                local c = Player.Character
                v = c and (c.PrimaryPart or c:FindFirstChild("HumanoidRootPart"))
            elseif tonumber(s) then v = tonumber(s)
            elseif s:match('^".*"$') or s:match("^'.*'$") then v = s:sub(2, -2)
            else v = s end
            n += 1
            args[n] = v
        end
        return args, n
    end

    -- 1 = gefeuert, 0 = nichts, -1 = Fehler
    local function FireRemote()
        local r = CurrentRemote()
        if not r then return 0 end
        local args, n = ParseArgs(S.RArgsText)
        local ok
        if r:IsA("RemoteFunction") then
            task.spawn(function()
                pcall(function() r:InvokeServer(table.unpack(args, 1, n)) end)
            end)
            ok = true
        else
            ok = pcall(function() r:FireServer(table.unpack(args, 1, n)) end)
        end
        return ok and 1 or -1
    end

    local function DoFireRemote()
        if #Remotes == 0 then api:Notify("Erst Remotes suchen", 2) return end
        local r = CurrentRemote()
        if not r then api:Notify("Remote existiert nicht mehr", 2) return end
        local res = FireRemote()
        if res == 1 then
            api:Notify("Remote gefeuert: " .. r.Name, 1.5)
        else
            api:Notify("Remote-Aufruf fehlgeschlagen", 2)
        end
    end

    ------------------------------------------------------------
    -- Touch-HUD (Farben folgen dem Schema)
    ------------------------------------------------------------
    local Hud = Instance.new("Frame")
    Hud.Name = "EventTriggerHud"
    Hud.AnchorPoint = Vector2.new(1, 0.5)
    Hud.Position = UDim2.new(1, -92, 0.5, 0) -- links neben dem Grab-HUD
    Hud.Size = UDim2.fromOffset(72, 3 * 44 + 2 * 6)
    Hud.BackgroundTransparency = 1
    Hud.Visible = false
    Hud.Parent = api.Gui

    local layout = Instance.new("UIListLayout", Hud)
    layout.Padding = UDim.new(0, 6)
    layout.SortOrder = Enum.SortOrder.LayoutOrder

    local hudButtons = {}
    local loopBtn

    -- Stil: "accent" (Akzentfarbe), "idle" (Element, bei Aktivität Akzent), "danger" (rot)
    local function PaintHud()
        local T = api.Theme
        for _, e in ipairs(hudButtons) do
            local active = e.Style == "accent" or (e.Style == "idle" and e.Active)
            if e.Style == "danger" then
                e.Btn.BackgroundColor3 = T.Danger
                e.Btn.TextColor3 = Color3.new(1, 1, 1)
            elseif active then
                e.Btn.BackgroundColor3 = T.Accent
                e.Btn.TextColor3 = T.Background
            else
                e.Btn.BackgroundColor3 = T.Element
                e.Btn.TextColor3 = T.Text
            end
        end
    end

    local function HudButton(text, order, style, callback)
        local b = Instance.new("TextButton")
        b.Text = text
        b.Font = Enum.Font.GothamBold
        b.TextSize = 14
        b.BackgroundTransparency = 0.25
        b.Size = UDim2.new(1, 0, 0, 44)
        b.BorderSizePixel = 0
        b.LayoutOrder = order
        b.AutoButtonColor = true
        b:SetAttribute("NoRecolor", true) -- Farben setzt PaintHud selbst
        b.Parent = Hud
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        api:Connect(b.Activated, callback)
        local entry = {Btn = b, Style = style, Active = false}
        table.insert(hudButtons, entry)
        return entry
    end

    HudButton("Fire", 1, "accent", DoFireTouch)
    local loopEntry = HudButton("Loop", 2, "idle", function()
        if not S.Loop and not Selected then api:Notify("Erst ein Ziel auswählen", 2) return end
        SetLoop(not S.Loop)
    end)
    loopBtn = loopEntry.Btn
    HudButton("Weg", 3, "danger", Deselect)
    PaintHud()
    api:OnSchemeChanged(PaintHud)

    function SetLoop(v)
        S.Loop = v and true or false
        loopAcc = S.Interval -- sofort beim Start feuern
        loopEntry.Active = S.Loop
        loopBtn.Text = S.Loop and "Stopp" or "Loop"
        PaintHud()
        if loopToggle then loopToggle:Set(S.Loop, true) end
    end

    function SetRLoop(v)
        S.RLoop = v and true or false
        rLoopAcc = S.RInterval -- sofort beim Start feuern
        if rLoopToggle then rLoopToggle:Set(S.RLoop, true) end
    end

    function UpdateHud()
        Hud.Visible = S.Enabled and S.ShowHud
    end

    ------------------------------------------------------------
    -- Eingaben (Auswahl)
    ------------------------------------------------------------
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude

    -- Touch: Tipp wählt aus, erneuter Tipp auf dasselbe Ziel hebt auf
    api:Connect(UIS.TouchTapInWorld, function(pos, processedByUI)
        if processedByUI or not S.Enabled or S.Mode ~= MODE_TAP then return end
        local cam = workspace.CurrentCamera
        rayParams.FilterDescendantsInstances = {Player.Character}
        local ray = cam:ScreenPointToRay(pos.X, pos.Y)
        local hit = workspace:Raycast(ray.Origin, ray.Direction * 2000, rayParams)
        local target = hit and ResolveTarget(hit.Instance)
        if not target then return end
        if target == Selected then Deselect() else Select(target) end
    end)

    -- PC: Doppelklick (ignoriert Klicks auf UI)
    api:Connect(UIS.InputBegan, function(input, gpe)
        if gpe or not S.Enabled or S.Mode ~= MODE_CLICK then return end
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        local now = os.clock()
        if now - lastClick <= S.DoubleClick then
            lastClick = 0
            local target = ResolveTarget(Mouse.Target)
            if target then Select(target) end
        else
            lastClick = now
        end
    end)

    ------------------------------------------------------------
    -- Loops
    ------------------------------------------------------------
    api:Connect(RunService.Heartbeat, function(dt)
        if S.Enabled and S.Loop then
            loopAcc += dt
            if loopAcc >= S.Interval then
                loopAcc = 0
                if Selected and Selected.Parent then
                    FireTouch()
                else
                    Deselect()
                end
            end
        end

        if S.RLoop then
            rLoopAcc += dt
            if rLoopAcc >= S.RInterval then
                rLoopAcc = 0
                if CurrentRemote() then
                    FireRemote()
                else
                    SetRLoop(false)
                    UpdateRemoteLabel()
                end
            end
        end
    end)

    api:OnUnload(function()
        S.Loop, S.RLoop = false, false
        saveToken += 1 -- ausstehendes Speichern verwerfen und direkt schreiben
        api.SaveData(data)
        Outline:Destroy()
        Hud:Destroy()
    end)

    ------------------------------------------------------------
    -- UI: Event Trigger
    ------------------------------------------------------------
    local tab = api:CreateTab("Event Trigger")

    local function Hint()
        local what = S.Target == TGT_PART and "einen Part" or "ein Model"
        return S.Mode == MODE_TAP
            and ("Tippen = " .. what .. " auswählen, nochmal tippen = aufheben")
            or ("Doppelklick = " .. what .. " auswählen")
    end

    -- ===== Touch =====
    tab:AddSection("Touch-Trigger – Steuerung")
    tab:AddToggle("Aktiv", false, function(v)
        S.Enabled = v
        if not v then SetLoop(false) end
        UpdateHud()
        if v then api:Notify(Hint(), 3) end
    end)
    tab:AddDropdown("Eingabe", {MODE_TAP, MODE_CLICK}, S.Mode, function(v)
        S.Mode = v
        data.Mode = v
        save()
        lastClick = 0
        if S.Enabled then api:Notify(Hint(), 3) end
    end)
    tab:AddDropdown("Ziel", {TGT_PART, TGT_MODEL}, S.Target, function(v)
        S.Target = v
        data.Target = v
        save()
        Deselect() -- Auswahl passt nicht mehr zum Ziel-Typ
        if S.Enabled then api:Notify(Hint(), 3) end
    end)
    tab:AddToggle("Touch-Buttons anzeigen", S.ShowHud, function(v)
        S.ShowHud = v
        data.ShowHud = v
        save()
        UpdateHud()
    end)
    selLabel = tab:AddLabel("Ausgewählt: –")

    tab:AddSection("Touch-Trigger – Feuern")
    tab:AddButton("Fire!", DoFireTouch)
    loopToggle = tab:AddToggle("Loop Fire", false, function(v)
        if v and not Selected then
            api:Notify("Erst ein Ziel auswählen", 2)
            SetLoop(false)
            return
        end
        SetLoop(v)
    end)
    tab:AddSlider("Intervall (s)", 0.1, 5, S.Interval, function(v)
        S.Interval = v
        data.Interval = v
        save()
    end, 0.1)
    tab:AddButton("Auswahl aufheben", Deselect)

    tab:AddSection("Touch-Trigger – Filter (nur Modus \"Ganzes Model\")", true)
    tab:AddDropdown("Filter-Modus", {FLT_EXCLUDE, FLT_ONLY}, S.FilterMode, function(v)
        S.FilterMode = v
        data.FilterMode = v
        save()
        if Selected then TouchCount = #CollectTargets(); UpdateLabel() end
    end)
    local listBox = tab:AddTextbox("Namen-Liste", DEFAULT_LIST, function(text)
        S.Exclude = ParseList(text)
        data.ExcludeText = tostring(text)
        save()
        if Selected then TouchCount = #CollectTargets(); UpdateLabel() end
    end)
    pcall(function() listBox:Set(data.ExcludeText, true) end)
    tab:AddParagraph("Filter",
        "Nicht-Modus: Parts überspringen, deren Name (oder Model-Name) ein Wort enthält. "
        .. "Nur-Modus: nur Parts feuern, deren Name genau einem Eintrag entspricht. "
        .. "Groß-/Kleinschreibung egal.")

    -- ===== Remotes =====
    tab:AddSection("Remote Events – Suche")
    local rFilterBox = tab:AddTextbox("Namensfilter", "z.B. stage, win, collect", function(text)
        S.RFilter = tostring(text or "")
        data.RFilter = S.RFilter
        save()
    end)
    if S.RFilter ~= "" then pcall(function() rFilterBox:Set(S.RFilter, true) end) end
    tab:AddButton("Remotes suchen", ScanRemotes)
    remoteLabel = tab:AddLabel("Remote: – (erst suchen)")
    tab:AddButton("◀ Vorherige", function() StepRemote(-1) end)
    tab:AddButton("Nächste ▶", function() StepRemote(1) end)

    tab:AddSection("Remote Events – Feuern")
    rArgsBox = tab:AddTextbox("Argumente", "z.B. 5, true, \"Text\", @player", function(text)
        S.RArgsText = tostring(text or "")
        data.RArgsText = S.RArgsText
        save()
    end)
    if S.RArgsText ~= "" then pcall(function() rArgsBox:Set(S.RArgsText, true) end) end
    tab:AddParagraph("Argumente", "Kommagetrennt. Zahlen, true/false/nil, \"Text\", @player, @char, @root.")
    tab:AddButton("Remote feuern!", DoFireRemote)
    rLoopToggle = tab:AddToggle("Remote Loop", false, function(v)
        if v and not CurrentRemote() then
            api:Notify("Erst eine Remote auswählen", 2)
            SetRLoop(false)
            return
        end
        SetRLoop(v)
    end)
    tab:AddSlider("Remote-Intervall (s)", 0.1, 5, S.RInterval, function(v)
        S.RInterval = v
        data.RInterval = v
        save()
    end, 0.1)

    ------------------------------------------------------------
    -- Gemeinsame Helfer: Kopieren
    ------------------------------------------------------------
    local function CopyText(txt, what)
        if type(setclipboard) == "function" then
            setclipboard(txt)
            api:Notify(what .. " kopiert", 1.5)
        else
            api:Notify("setclipboard wird vom Executor nicht unterstützt", 3)
        end
    end

    ------------------------------------------------------------
    -- REMOTE SPY
    -- Protokolliert FireServer/InvokeServer-Aufrufe des Spiels (nicht deine eigenen).
    ------------------------------------------------------------
    do
        local SP = {
            On = false, Fire = true, Invoke = true, Group = true,
            Max = 30, Filter = "", Ignore = {},
        }
        if type(data.SpyFire) == "boolean" then SP.Fire = data.SpyFire end
        if type(data.SpyInvoke) == "boolean" then SP.Invoke = data.SpyInvoke end
        if type(data.SpyGroup) == "boolean" then SP.Group = data.SpyGroup end
        if tonumber(data.SpyMax) then SP.Max = math.clamp(math.floor(tonumber(data.SpyMax)), 10, 50) end
        if type(data.SpyFilterText) ~= "string" then data.SpyFilterText = "" end
        if type(data.SpyIgnoreText) ~= "string" then data.SpyIgnoreText = "" end
        SP.Filter = data.SpyFilterText:lower()
        SP.Ignore = ParseList(data.SpyIgnoreText)

        local Log, logDirty = {}, false
        local hookInstalled, hookAlive = false, true
        local logHolder, spyToggle, ignoreBox
        local RefreshLog

        ---------------- Serialisierung ----------------
        local function num(n)
            local s = string.format("%.4f", n)
            s = s:gsub("0+$", "")
            s = s:gsub("%.$", "")
            if s == "" or s == "-0" then s = "0" end
            return s
        end

        local function luaSeg(name)
            if name:match("^[%a_][%w_]*$") then return "." .. name end
            return "[" .. string.format("%q", name) .. "]"
        end

        local function InstPath(inst)
            if inst == Player then return 'game:GetService("Players").LocalPlayer' end
            if Player.Character and inst == Player.Character then
                return 'game:GetService("Players").LocalPlayer.Character'
            end
            local chain, cur = {}, inst
            while cur and cur ~= game do
                table.insert(chain, 1, cur)
                cur = cur.Parent
            end
            if cur ~= game or #chain == 0 then
                return "nil --[[ " .. inst.Name .. " (nicht im Spiel) ]]"
            end
            local s = 'game:GetService("' .. chain[1].ClassName .. '")'
            for i = 2, #chain do s = s .. luaSeg(chain[i].Name) end
            return s
        end

        -- full = true: gültiger Lua-Code; false: kurze Vorschau
        local function ser(v, full, depth)
            depth = depth or 0
            local t = typeof(v)
            if v == nil then return "nil"
            elseif t == "string" then
                if not full and #v > 40 then return string.format("%q", v:sub(1, 40)) .. "…" end
                return string.format("%q", v)
            elseif t == "number" then
                if v ~= v then return "0/0" end
                if v == math.huge then return "math.huge" end
                if v == -math.huge then return "-math.huge" end
                return tostring(v)
            elseif t == "boolean" then return tostring(v)
            elseif t == "Instance" then
                if full then return InstPath(v) end
                return v.ClassName .. "(" .. v.Name .. ")"
            elseif t == "Vector3" then
                return ("Vector3.new(%s, %s, %s)"):format(num(v.X), num(v.Y), num(v.Z))
            elseif t == "Vector2" then
                return ("Vector2.new(%s, %s)"):format(num(v.X), num(v.Y))
            elseif t == "CFrame" then
                if not full then return ("CFrame(%s, %s, %s)"):format(num(v.X), num(v.Y), num(v.Z)) end
                local c = {v:GetComponents()}
                for i = 1, #c do c[i] = num(c[i]) end
                return "CFrame.new(" .. table.concat(c, ", ") .. ")"
            elseif t == "Color3" then
                return ("Color3.new(%s, %s, %s)"):format(num(v.R), num(v.G), num(v.B))
            elseif t == "EnumItem" then return tostring(v)
            elseif t == "table" then
                local maxDepth = full and 6 or 2
                if depth >= maxDepth then return full and "{}" or "{...}" end
                local limit = full and math.huge or 12
                local parts, count, n = {}, 0, #v
                for i = 1, n do
                    count += 1
                    if count > limit then parts[#parts + 1] = "..." break end
                    parts[#parts + 1] = ser(v[i], full, depth + 1)
                end
                if count <= limit then
                    for k, val in pairs(v) do
                        local isArr = type(k) == "number" and k >= 1 and k <= n and k % 1 == 0
                        if not isArr then
                            count += 1
                            if count > limit then parts[#parts + 1] = "..." break end
                            local ks
                            if type(k) == "string" and k:match("^[%a_][%w_]*$") then ks = k
                            else ks = "[" .. ser(k, full, depth + 1) .. "]" end
                            parts[#parts + 1] = ks .. " = " .. ser(val, full, depth + 1)
                        end
                    end
                end
                return "{" .. table.concat(parts, ", ") .. "}"
            end
            if full then return "nil --[[ " .. t .. " ]]" end
            return "<" .. t .. ">"
        end

        local function Preview(args)
            if args.n == 0 then return "(keine Argumente)" end
            local parts = {}
            for i = 1, args.n do parts[i] = ser(args[i], false) end
            local s = table.concat(parts, ", ")
            if #s > 200 then s = s:sub(1, 200) .. "…" end
            return s
        end

        local function BuildCode(e)
            local parts = {}
            for i = 1, e.Args.n do parts[i] = ser(e.Args[i], true) end
            return ("%s:%s(%s)"):format(InstPath(e.Remote), e.Method, table.concat(parts, ", "))
        end

        -- Argumente -> Text für das Argumentfeld (ParseArgs). nil + Grund, wenn nicht möglich.
        local function ToArgsText(args)
            local parts = {}
            local char = Player.Character
            local root = char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
            for i = 1, args.n do
                local v, t = args[i], typeof(args[i])
                if v == nil then parts[i] = "nil"
                elseif t == "number" then
                    if v ~= v or v == math.huge or v == -math.huge then return nil, "Sonderzahl" end
                    parts[i] = tostring(v)
                elseif t == "boolean" then parts[i] = tostring(v)
                elseif v == Player then parts[i] = "@player"
                elseif char and v == char then parts[i] = "@char"
                elseif root and v == root then parts[i] = "@root"
                elseif t == "string" then
                    if v:find(",", 1, true) then return nil, "Komma im Text" end
                    parts[i] = '"' .. v .. '"'
                else
                    return nil, "Typ " .. t
                end
            end
            return table.concat(parts, ", ")
        end

        ---------------- Logging ----------------
        local function OnRemoteCall(remote, method, args)
            if not SP.On then return end
            if method == "FireServer" and not SP.Fire then return end
            if method == "InvokeServer" and not SP.Invoke then return end
            local name = remote.Name
            local low = name:lower()
            for _, w in ipairs(SP.Ignore) do
                if w == low then return end
            end
            if SP.Filter ~= "" and not low:find(SP.Filter, 1, true) then return end

            local preview = Preview(args)
            local last = Log[#Log]
            if SP.Group and last and last.Remote == remote and last.Method == method
            and last.Preview == preview then
                last.Count += 1
            else
                table.insert(Log, {
                    Remote = remote, Name = name, Method = method,
                    Args = args, Preview = preview, Count = 1,
                })
                while #Log > SP.Max do table.remove(Log, 1) end
            end
            logDirty = true
        end

        local function InstallHook()
            if hookInstalled then return true end
            if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
                return false
            end
            local isCaller = type(checkcaller) == "function" and checkcaller or function() return false end
            local wrap = type(newcclosure) == "function" and newcclosure or function(f) return f end
            local old
            local ok = pcall(function()
                old = hookmetamethod(game, "__namecall", wrap(function(self, ...)
                    -- Hier KEINE weiteren Methodenaufrufe (sie würden den Namecall-Zustand überschreiben):
                    -- nur Eigenschaften lesen und die Auswertung verzögern.
                    if hookAlive and SP.On then
                        local method = getnamecallmethod()
                        if (method == "FireServer" or method == "InvokeServer")
                        and typeof(self) == "Instance" and not isCaller() then
                            local cn = self.ClassName
                            if cn == "RemoteEvent" or cn == "RemoteFunction" or cn == "UnreliableRemoteEvent" then
                                task.defer(OnRemoteCall, self, method, table.pack(...))
                            end
                        end
                    end
                    return old(self, ...)
                end))
            end)
            hookInstalled = ok and old ~= nil
            return hookInstalled
        end

        ---------------- Aktionen ----------------
        local function UseEntry(e)
            if not e.Remote.Parent then api:Notify("Remote existiert nicht mehr", 2) return end
            local idx
            for i, r in ipairs(Remotes) do
                if r == e.Remote then idx = i break end
            end
            if not idx then
                table.insert(Remotes, e.Remote)
                idx = #Remotes
            end
            RemoteIndex = idx
            UpdateRemoteLabel()
            local txt, why = ToArgsText(e.Args)
            if txt then
                S.RArgsText = txt
                data.RArgsText = txt
                save()
                if rArgsBox then rArgsBox:Set(txt) end
                api:Notify("Remote + Argumente im Tab \"Event Trigger\" übernommen", 3)
            else
                api:Notify("Remote übernommen, Argumente nicht umwandelbar (" .. why .. ")", 4)
            end
        end

        local function IgnoreEntry(e)
            local low = e.Name:lower()
            if not table.find(SP.Ignore, low) then
                table.insert(SP.Ignore, low)
                data.SpyIgnoreText = table.concat(SP.Ignore, ",")
                save()
                if ignoreBox then ignoreBox:Set(data.SpyIgnoreText) end
            end
            for i = #Log, 1, -1 do
                if Log[i].Name:lower() == low then table.remove(Log, i) end
            end
            RefreshLog()
            api:Notify("Ignoriert: " .. e.Name, 2)
        end

        ---------------- Log-Anzeige ----------------
        local function MakeRow(e, order)
            local T = api.Theme
            local row = mk("Frame", {
                Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = T.Element,
                BorderSizePixel = 0, LayoutOrder = order,
            }, logHolder)
            mk("UICorner", {CornerRadius = UDim.new(0, 6)}, row)

            local alive = e.Remote.Parent ~= nil
            mk("TextLabel", {
                Text = ("[%s] %s%s"):format(e.Method == "FireServer" and "F" or "I", e.Name,
                    e.Count > 1 and (" ×" .. e.Count) or ""),
                Font = Enum.Font.GothamBold, TextSize = 13,
                TextColor3 = alive and T.Text or T.SubText,
                TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, -164, 0, 20), Position = UDim2.fromOffset(10, 3),
            }, row)
            mk("TextLabel", {
                Text = e.Preview, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = T.SubText,
                TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, -164, 0, 16), Position = UDim2.fromOffset(10, 23),
            }, row)

            local function small(text, x, w, color, cb)
                local b = mk("TextButton", {
                    Text = text, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = T.Text,
                    BackgroundColor3 = color, Size = UDim2.fromOffset(w, 22),
                    Position = UDim2.new(1, x, 0.5, -11), BorderSizePixel = 0,
                }, row)
                mk("UICorner", {CornerRadius = UDim.new(0, 5)}, b)
                b.Activated:Connect(cb)
            end
            small("Wählen", -154, 56, T.ElementHi, function() UseEntry(e) end)
            small("Code", -94, 44, T.ElementHi, function() CopyText(BuildCode(e), "Code") end)
            small("Ign.", -46, 40, T.Danger, function() IgnoreEntry(e) end)
        end

        function RefreshLog()
            logDirty = false
            if not logHolder then return end
            for _, c in ipairs(logHolder:GetChildren()) do
                if c:IsA("GuiObject") then c:Destroy() end
            end
            if #Log == 0 then
                mk("TextLabel", {
                    Text = "Noch keine Aufrufe protokolliert.", Font = Enum.Font.Gotham, TextSize = 13,
                    TextColor3 = api.Theme.SubText, BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 24),
                }, logHolder)
                return
            end
            local order = 0
            for i = #Log, 1, -1 do -- neueste zuerst
                order += 1
                MakeRow(Log[i], order)
            end
        end

        ---------------- UI ----------------
        local spyTab = api:CreateTab("Remote Spy")

        spyTab:AddSection("RemoteSpy – Steuerung")
        spyToggle = spyTab:AddToggle("Spy aktiv", false, function(v)
            if v then
                if not InstallHook() then
                    api:Notify("Executor unterstützt hookmetamethod/getnamecallmethod nicht", 4)
                    SP.On = false
                    if spyToggle then spyToggle:Set(false, true) end
                    return
                end
                SP.On = true
                api:Notify("RemoteSpy läuft – löse im Spiel etwas aus", 3)
            else
                SP.On = false
            end
        end)
        spyTab:AddToggle("FireServer loggen", SP.Fire, function(v)
            SP.Fire = v; data.SpyFire = v; save()
        end)
        spyTab:AddToggle("InvokeServer loggen", SP.Invoke, function(v)
            SP.Invoke = v; data.SpyInvoke = v; save()
        end)
        spyTab:AddToggle("Gleiche Aufrufe zusammenfassen", SP.Group, function(v)
            SP.Group = v; data.SpyGroup = v; save()
        end)
        spyTab:AddSlider("Max. Einträge", 10, 50, SP.Max, function(v)
            SP.Max = v; data.SpyMax = v; save()
            while #Log > SP.Max do table.remove(Log, 1) end
            logDirty = true
        end, 5)
        local filterBox = spyTab:AddTextbox("Namensfilter", "nur diese Remotes", function(text)
            data.SpyFilterText = tostring(text or "")
            SP.Filter = data.SpyFilterText:lower()
            save()
        end)
        if data.SpyFilterText ~= "" then pcall(function() filterBox:Set(data.SpyFilterText, true) end) end
        ignoreBox = spyTab:AddTextbox("Ignorieren", "Name1, Name2", function(text)
            data.SpyIgnoreText = tostring(text or "")
            SP.Ignore = ParseList(data.SpyIgnoreText)
            save()
        end)
        if data.SpyIgnoreText ~= "" then pcall(function() ignoreBox:Set(data.SpyIgnoreText, true) end) end
        spyTab:AddParagraph("Hinweis",
            "Zeigt nur Aufrufe des Spiels, nicht die aus diesem Hub. Wählen = Remote und Argumente in den "
            .. "Tab \"Event Trigger\" übernehmen. Code = Aufruf als Lua-Code kopieren. Ign. = Remote ausblenden "
            .. "(z.B. wenn sie ständig feuert). Kommas in Texten lassen sich nicht übernehmen.")

        spyTab:AddSection("RemoteSpy – Log")
        spyTab:AddButton("Log leeren", function()
            Log = {}
            RefreshLog()
        end)
        spyTab:AddButton("Alles kopieren", function()
            if #Log == 0 then api:Notify("Log ist leer", 2) return end
            local lines = {}
            for _, e in ipairs(Log) do
                local code = BuildCode(e)
                if e.Count > 1 then code = code .. " -- ×" .. e.Count end
                lines[#lines + 1] = code
            end
            CopyText(table.concat(lines, "\n"), #Log .. " Aufruf(e)")
        end)
        logHolder = spyTab:AddHolder(4)
        RefreshLog()

        local spyAcc = 0
        api:Connect(RunService.Heartbeat, function(dt)
            spyAcc += dt
            if logDirty and spyAcc >= 0.8 and spyTab.Page.Visible then
                spyAcc = 0
                RefreshLog()
            end
        end)

        api:OnUnload(function()
            SP.On = false
            hookAlive = false -- Hook bleibt im Spiel, leitet aber nur noch durch
        end)
    end

    ------------------------------------------------------------
    -- PROMPT TOOLS (ProximityPrompts)
    ------------------------------------------------------------
    do
        local PT = {
            Instant = false, NoLos = false, Range = false, Mult = 2,
            Auto = false, AutoInterval = 0.3, AutoDist = 12, Filter = "",
        }
        if tonumber(data.PMult) then PT.Mult = math.clamp(tonumber(data.PMult), 1, 10) end
        if tonumber(data.PAutoInterval) then PT.AutoInterval = math.clamp(tonumber(data.PAutoInterval), 0.1, 2) end
        if tonumber(data.PAutoDist) then PT.AutoDist = math.clamp(tonumber(data.PAutoDist), 5, 60) end
        if type(data.PFilterText) ~= "string" then data.PFilterText = "" end
        PT.Filter = data.PFilterText

        local Prompts = {} -- [prompt] = {Hold=, Dist=, Los=}
        local indexed, indexing, alive = false, false, true
        local countLabel

        local function CountPrompts()
            local n = 0
            for _ in pairs(Prompts) do n += 1 end
            return n
        end
        local function UpdateCount()
            if countLabel then countLabel:Set("Gefundene Prompts: " .. CountPrompts()) end
        end

        local function ApplyPrompt(p)
            local o = Prompts[p]
            if not o then return end
            pcall(function()
                local hold = PT.Instant and 0 or o.Hold
                if p.HoldDuration ~= hold then p.HoldDuration = hold end
                local dist = PT.Range and o.Dist * PT.Mult or o.Dist
                if p.MaxActivationDistance ~= dist then p.MaxActivationDistance = dist end
                local los = (not PT.NoLos) and o.Los or false
                if p.RequiresLineOfSight ~= los then p.RequiresLineOfSight = los end
            end)
        end

        local function AddPrompt(p)
            if Prompts[p] then return end
            Prompts[p] = {
                Hold = p.HoldDuration, Dist = p.MaxActivationDistance, Los = p.RequiresLineOfSight,
            }
            ApplyPrompt(p)
        end

        local function ApplyAll()
            for p in pairs(Prompts) do
                if p.Parent then ApplyPrompt(p) else Prompts[p] = nil end
            end
        end

        local function EnsureIndex()
            if indexed or indexing then return end
            indexing = true
            api:Connect(workspace.DescendantAdded, function(d)
                if indexed or indexing then
                    if d:IsA("ProximityPrompt") then AddPrompt(d) end
                end
            end)
            api:Connect(workspace.DescendantRemoving, function(d)
                if Prompts[d] then Prompts[d] = nil end
            end)
            task.spawn(function()
                local list = workspace:GetDescendants()
                for i, d in ipairs(list) do
                    if not alive then return end
                    if d:IsA("ProximityPrompt") then AddPrompt(d) end
                    if i % 4000 == 0 then task.wait() end
                end
                indexed, indexing = true, false
                UpdateCount()
            end)
        end

        local function Refresh()
            if PT.Instant or PT.NoLos or PT.Range or PT.Auto then EnsureIndex() end
            ApplyAll()
            UpdateCount()
        end

        local function PromptPos(p)
            local par = p.Parent
            if not par then return nil end
            if par:IsA("BasePart") then return par.Position end
            if par:IsA("Attachment") then return par.WorldPosition end
            if par:IsA("Model") then
                local ok, cf = pcall(par.GetPivot, par)
                if ok then return cf.Position end
            end
            return nil
        end

        local function MatchesFilter(p)
            local words = ParseList(PT.Filter)
            if #words == 0 then return true end
            local hay = (p.ActionText .. " " .. p.ObjectText .. " " .. p.Name .. " "
                .. (p.Parent and p.Parent.Name or "")):lower()
            for _, w in ipairs(words) do
                if hay:find(w, 1, true) then return true end
            end
            return false
        end

        ---------------- UI ----------------
        local pTab = api:CreateTab("Prompt Tools")

        pTab:AddSection("ProximityPrompts – Anpassen")
        pTab:AddToggle("Sofort auslösen (Haltezeit 0)", false, function(v)
            PT.Instant = v; Refresh()
        end)
        pTab:AddToggle("Sichtlinie ignorieren", false, function(v)
            PT.NoLos = v; Refresh()
        end)
        pTab:AddToggle("Reichweite erhöhen", false, function(v)
            PT.Range = v; Refresh()
        end)
        pTab:AddSlider("Reichweite ×", 1, 10, PT.Mult, function(v)
            PT.Mult = v; data.PMult = v; save()
            if PT.Range then ApplyAll() end
        end, 0.5)
        countLabel = pTab:AddLabel("Gefundene Prompts: 0")
        pTab:AddButton("Prompts neu suchen", function()
            indexed = false
            indexing = false
            EnsureIndex()
            task.delay(1.5, UpdateCount)
            api:Notify("Suche läuft...", 1.5)
        end)
        pTab:AddParagraph("Hinweis",
            "Die Änderungen passieren nur bei dir (Client). Manche Spiele prüfen Reichweite oder Haltezeit "
            .. "zusätzlich auf dem Server, dann bringt das nichts. Beim Ausschalten werden die "
            .. "Originalwerte wiederhergestellt.")

        pTab:AddSection("ProximityPrompts – Auto-Interact")
        local autoToggle
        autoToggle = pTab:AddToggle("Auto-Interact", false, function(v)
            if v and type(fireproximityprompt) ~= "function" then
                api:Notify("fireproximityprompt wird vom Executor nicht unterstützt", 4)
                if autoToggle then autoToggle:Set(false, true) end
                return
            end
            PT.Auto = v
            Refresh()
        end)
        pTab:AddSlider("Intervall (s)", 0.1, 2, PT.AutoInterval, function(v)
            PT.AutoInterval = v; data.PAutoInterval = v; save()
        end, 0.1)
        pTab:AddSlider("Max. Entfernung", 5, 60, PT.AutoDist, function(v)
            PT.AutoDist = v; data.PAutoDist = v; save()
        end, 1)
        local pFilterBox = pTab:AddTextbox("Filter", "z.B. collect, open (leer = alle)", function(text)
            PT.Filter = tostring(text or "")
            data.PFilterText = PT.Filter
            save()
        end)
        if PT.Filter ~= "" then pcall(function() pFilterBox:Set(PT.Filter, true) end) end
        pTab:AddParagraph("Filter",
            "Kommagetrennt. Ein Prompt wird ausgelöst, wenn ein Wort in Aktionstext, Objekttext, "
            .. "Prompt-Name oder Name des Elternobjekts vorkommt. Pro Durchlauf werden höchstens die "
            .. "5 nächsten Prompts ausgelöst.")

        local pAcc = 0
        api:Connect(RunService.Heartbeat, function(dt)
            if not PT.Auto or type(fireproximityprompt) ~= "function" then return end
            pAcc += dt
            if pAcc < PT.AutoInterval then return end
            pAcc = 0
            local char = Player.Character
            local root = char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
            if not root then return end
            local cands = {}
            for p in pairs(Prompts) do
                if p.Parent and p.Enabled then
                    local pos = PromptPos(p)
                    if pos then
                        local d = (pos - root.Position).Magnitude
                        if d <= PT.AutoDist and MatchesFilter(p) then
                            cands[#cands + 1] = {P = p, D = d}
                        end
                    end
                end
            end
            table.sort(cands, function(a, b) return a.D < b.D end)
            for i = 1, math.min(#cands, 5) do
                pcall(fireproximityprompt, cands[i].P)
            end
        end)

        api:OnUnload(function()
            alive = false
            PT.Instant, PT.NoLos, PT.Range, PT.Auto = false, false, false, false
            ApplyAll() -- Originalwerte zurücksetzen
        end)
    end
end

return EventTrigger
