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
    -- UI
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
    local rArgsBox = tab:AddTextbox("Argumente", "z.B. 5, true, \"Text\", @player", function(text)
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
end

return EventTrigger
