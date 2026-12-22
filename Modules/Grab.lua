--[[
    Grab (für MinekralexHubUi v1.5+)
]]

local Grab = {Name = "Grab"}

function Grab.Init(api)
    local Players    = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UIS        = game:GetService("UserInputService")
    local Player     = Players.LocalPlayer
    local Mouse      = Player:GetMouse()

    local MODE_TAP   = "Tippen (Touch)"
    local MODE_HOLD  = "Halten (Maus+Tool)"
    local ACT_GRAB   = "Greifen"
    local ACT_ORBIT  = "Orbit"

    local S = {
        Enabled      = false,
        Mode         = UIS.TouchEnabled and MODE_TAP or MODE_HOLD,
        Action       = ACT_GRAB,
        -- Greifen
        Distance     = 20,
        KeepDistance = true,
        ThrowPower   = 120,
        Jitter       = true,
        Strength     = 1,
        MaxDistance  = 500,
        FollowRot    = false,
        ShowOwned    = true,
        ShowHud      = true,
        -- Orbit
        OrbitRadius  = 5,
        OrbitSpeed   = 3,     -- rad/s
        OrbitHeight  = 0.5,
        OrbitSpread  = true,  -- Teile gleichmäßig auf dem Kreis verteilen
        OrbitMax     = 20,
    }

    local Tool
    local Current, A0, A1, AL, AO
    local offX, offY = 0, 0
    local holdVel, lastHoldPos = Vector3.zero, nil

    local Orbiting = {}       -- { {Part=, Orig={}, Last=Vector3, Vel=Vector3} }
    local orbitAngle = 0

    ------------------------------------------------------------
    -- Gespeicherte Einstellungen (modules/Grab.json)
    ------------------------------------------------------------
    local data = api.LoadData()
    local settings = type(data.Settings) == "table" and data.Settings or {}
    data.Settings = settings

    local saveToken = 0
    local function save() -- gedrosselt, damit Slider-Ziehen nicht ständig schreibt
        saveToken += 1
        local t = saveToken
        task.delay(0.5, function()
            if t == saveToken then api.SaveData(data) end
        end)
    end

    local function remember(key, v)
        S[key] = v
        settings[key] = v
        save()
    end

    if settings.Mode == MODE_TAP or settings.Mode == MODE_HOLD then S.Mode = settings.Mode end
    if settings.Action == ACT_GRAB or settings.Action == ACT_ORBIT then S.Action = settings.Action end

    local HoldPart = Instance.new("Part")
    HoldPart.Name = "GrabHold"
    HoldPart.Anchored = true
    HoldPart.CanCollide = false
    HoldPart.CanQuery = false
    HoldPart.CanTouch = false
    HoldPart.Transparency = 1
    HoldPart.Size = Vector3.new(0.1, 0.1, 0.1)
    HoldPart.Parent = workspace.Terrain

    local Outline = Instance.new("SelectionBox")
    Outline.Color3 = api.SchemeColor1
    Outline.LineThickness = 0.02
    Outline.Parent = workspace.Terrain
    api:OnSchemeChanged(function(c1) Outline.Color3 = c1 end)

    local distSlider, radSlider, UpdateHud, actionDropdown

    ------------------------------------------------------------
    -- Gemeinsame Prüfung
    ------------------------------------------------------------
    local function CanGrab(part)
        if not part or not part:IsA("BasePart") then return false, "Kein Part" end
        if part.Anchored then return false, "Part ist geankert" end
        local okG, grounded = pcall(part.IsGrounded, part)
        if okG and grounded then return false, "Part ist mit geanktertem Teil verbunden" end
        if part:FindFirstChildOfClass("WeldConstraint") then return false, "Part ist verschweißt" end
        local char = Player.Character
        if char and part:IsDescendantOf(char) then return false, "Eigener Charakter" end
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if root and (part.Position - root.Position).Magnitude > S.MaxDistance then
            return false, "Zu weit weg"
        end
        return true
    end

    ------------------------------------------------------------
    -- Greifen
    ------------------------------------------------------------
    local function Release(vel)
        local part = Current
        for _, o in ipairs({A0, A1, AL, AO}) do
            if o then pcall(function() o:Destroy() end) end
        end
        A0, A1, AL, AO, Current = nil, nil, nil, nil, nil
        lastHoldPos = nil
        Outline.Adornee = nil
        if part and part.Parent then
            part.CanCollide = true
            if vel then part.AssemblyLinearVelocity = vel end
        end
    end

    ------------------------------------------------------------
    -- Orbit
    ------------------------------------------------------------
    local function OrbitIndex(part)
        for i, e in ipairs(Orbiting) do
            if e.Part == part then return i end
        end
    end

    local function OrbitRemove(index, vel)
        local e = table.remove(Orbiting, index)
        if not e then return end
        local p = e.Part
        if p and p.Parent then
            pcall(function()
                p.CanCollide = e.Orig.CanCollide
                p.CanTouch   = e.Orig.CanTouch
                p.Massless   = e.Orig.Massless
                p.AssemblyLinearVelocity = vel or Vector3.zero
            end)
        end
    end

    -- velFn(entry) -> Vector3 (optional)
    local function OrbitClear(velFn)
        for i = #Orbiting, 1, -1 do
            local e = Orbiting[i]
            OrbitRemove(i, velFn and velFn(e) or nil)
        end
    end

    local function OrbitAdd(part)
        local ok, why = CanGrab(part)
        if not ok then api:Notify(why, 1.5) return end
        if #Orbiting >= S.OrbitMax then
            api:Notify("Max. " .. S.OrbitMax .. " Teile im Orbit", 1.5)
            return
        end
        if part == Current then Release(nil) end

        table.insert(Orbiting, {
            Part = part,
            Orig = {CanCollide = part.CanCollide, CanTouch = part.CanTouch, Massless = part.Massless},
            Last = part.Position,
            Vel  = Vector3.zero,
        })
        part.CanCollide = false
        part.CanTouch = false
        part.Massless = true
    end

    local function OrbitToggle(part)
        if not part then return end
        local i = OrbitIndex(part)
        if i then OrbitRemove(i, Orbiting[i].Vel) else OrbitAdd(part) end
    end

    ------------------------------------------------------------
    -- Greifen: Part aufnehmen
    ------------------------------------------------------------
    local function GrabPart(part)
        local ok, why = CanGrab(part)
        if not ok then api:Notify(why, 1.5) return false end
        local oi = OrbitIndex(part)
        if oi then OrbitRemove(oi, nil) end
        Release(nil)

        local cam = workspace.CurrentCamera
        local rel = cam.CFrame:PointToObjectSpace(part.Position)
        offX, offY = rel.X, rel.Y
        if S.KeepDistance and rel.Z < -2 then
            S.Distance = math.clamp(-rel.Z, 5, 150)
            if distSlider then distSlider:Set(S.Distance, true) end
        end
        HoldPart.CFrame = cam.CFrame * CFrame.new(offX, offY, -S.Distance)

        A0 = Instance.new("Attachment", part)
        A1 = Instance.new("Attachment", HoldPart)

        AL = Instance.new("AlignPosition", part)
        AL.Attachment0, AL.Attachment1 = A0, A1
        AL.Responsiveness = math.huge
        AL.MaxForce = math.huge
        AL.MaxVelocity = math.huge

        if S.FollowRot then
            AO = Instance.new("AlignOrientation", part)
            AO.Attachment0, AO.Attachment1 = A0, A1
            AO.Responsiveness = math.huge
            AO.MaxTorque = math.huge
            AO.MaxAngularVelocity = math.huge
        end

        part.CanCollide = false
        Current = part
        return true
    end

    -- Aktionen, die je nach Modus (Greifen/Orbit) wirken
    local function Throw()
        local cam = workspace.CurrentCamera
        local dir = cam.CFrame.LookVector * S.ThrowPower
        if S.Action == ACT_ORBIT then
            OrbitClear(function() return dir end)
        elseif Current then
            Release(dir)
        end
    end

    local function Drop()
        if S.Action == ACT_ORBIT then
            OrbitClear(function(e) return e.Vel end)
        else
            Release(holdVel)
        end
    end

    local function StopAll()
        Release(Vector3.zero)
        OrbitClear(function() return Vector3.zero end)
    end

    ------------------------------------------------------------
    -- Tool (nur im Modus "Halten")
    ------------------------------------------------------------
    local function DestroyTool()
        if Tool then Tool:Destroy() end
        Tool = nil
    end

    local function CreateTool()
        DestroyTool()
        local backpack = Player:FindFirstChildOfClass("Backpack")
        if not backpack then return end
        Tool = Instance.new("Tool")
        Tool.Name = (S.Action == ACT_ORBIT) and "Orbit tool" or "Grab"
        Tool.RequiresHandle = false
        Tool.CanBeDropped = false
        Tool.Unequipped:Connect(function() Release(nil) end)
        Tool.Parent = backpack
    end

    local function Refresh()
        Release(nil)
        if S.Enabled and S.Mode == MODE_HOLD then CreateTool() else DestroyTool() end
        if UpdateHud then UpdateHud() end
    end

    ------------------------------------------------------------
    -- Alle losen Teile auswählen (ins Orbit aufnehmen)
    ------------------------------------------------------------
    local function SelectAllLoose()
        if not S.Enabled then
            api:Notify("Erst 'Aktiv' einschalten", 2)
            return
        end
        local char = Player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then
            api:Notify("Charakter nicht gefunden", 2)
            return
        end

        -- Auf Orbit umschalten, damit Werfen/Ablegen/Stopp auf die Teile wirken
        if S.Action ~= ACT_ORBIT then
            remember("Action", ACT_ORBIT)
            if actionDropdown then actionDropdown:Set(ACT_ORBIT, true) end
            Refresh()
        end

        local free = S.OrbitMax - #Orbiting
        if free <= 0 then
            api:Notify("Orbit ist voll (" .. S.OrbitMax .. "). 'Max. Teile' erhöhen.", 2.5)
            return
        end

        -- Charaktere aller Spieler ausschließen
        local chars = {}
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl.Character then table.insert(chars, pl.Character) end
        end

        local found = {}
        for _, inst in ipairs(workspace:GetDescendants()) do
            if inst:IsA("BasePart") and not inst:IsA("Terrain")
                and inst ~= HoldPart and not inst.Anchored and not OrbitIndex(inst) then
                local isChar = false
                for _, c in ipairs(chars) do
                    if inst:IsDescendantOf(c) then isChar = true break end
                end
                if not isChar and (CanGrab(inst)) then
                    table.insert(found, {Part = inst, Dist = (inst.Position - root.Position).Magnitude})
                end
            end
        end

        if #found == 0 then
            api:Notify("Keine losen Teile in Reichweite gefunden", 2.5)
            return
        end

        table.sort(found, function(a, b) return a.Dist < b.Dist end) -- nächste zuerst

        local before = #Orbiting
        for i = 1, math.min(free, #found) do
            OrbitAdd(found[i].Part)
        end
        local added = #Orbiting - before

        local msg = added .. " lose Teile ausgewählt"
        if #found > free then msg = msg .. " (von " .. #found .. ", Limit erreicht)" end
        api:Notify(msg, 3)
    end

    ------------------------------------------------------------
    -- Touch-HUD (Farben folgen dem Schema)
    ------------------------------------------------------------
    local Hud = Instance.new("Frame")
    Hud.Name = "GrabHud"
    Hud.AnchorPoint = Vector2.new(1, 0.5)
    Hud.Position = UDim2.new(1, -10, 0.5, 0)
    Hud.Size = UDim2.fromOffset(72, 6 * 44 + 5 * 6)
    Hud.BackgroundTransparency = 1
    Hud.Visible = false
    Hud.Parent = api.Gui

    local layout = Instance.new("UIListLayout", Hud)
    layout.Padding = UDim.new(0, 6)
    layout.SortOrder = Enum.SortOrder.LayoutOrder

    local hudButtons = {}

    -- Stil: "neutral" (Element), "accent" (Akzentfarbe), "danger" (rot)
    local function PaintHud()
        local T = api.Theme
        for _, e in ipairs(hudButtons) do
            if e.Style == "danger" then
                e.Btn.BackgroundColor3 = T.Danger
                e.Btn.TextColor3 = Color3.new(1, 1, 1)
            elseif e.Style == "accent" then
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
        table.insert(hudButtons, {Btn = b, Style = style})
        return b
    end

    local function SetDistance(d)
        remember("Distance", math.clamp(d, 5, 150))
        if distSlider then distSlider:Set(S.Distance, true) end
    end
    local function SetRadius(r)
        remember("OrbitRadius", math.clamp(r, 2, 50))
        if radSlider then radSlider:Set(S.OrbitRadius, true) end
    end

    local btnUp = HudButton("▲ Weg", 1, "neutral", function()
        if S.Action == ACT_ORBIT then SetRadius(S.OrbitRadius + 1) else SetDistance(S.Distance + 5) end
    end)
    local btnDown = HudButton("▼ Ran", 2, "neutral", function()
        if S.Action == ACT_ORBIT then SetRadius(S.OrbitRadius - 1) else SetDistance(S.Distance - 5) end
    end)
    HudButton("Wurf",    3, "accent", Throw)
    HudButton("Ablegen", 4, "accent", Drop)
    HudButton("Stopp",   5, "danger", StopAll)
    HudButton("Alle",    6, "accent", SelectAllLoose)
    PaintHud()
    api:OnSchemeChanged(PaintHud)

    function UpdateHud()
        Hud.Visible = S.Enabled and S.ShowHud
        local orbit = S.Action == ACT_ORBIT
        btnUp.Text   = orbit and "▲ Radius" or "▲ Weg"
        btnDown.Text = orbit and "▼ Radius" or "▼ Ran"
    end

    ------------------------------------------------------------
    -- Eingaben
    ------------------------------------------------------------
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude

    api:Connect(UIS.TouchTapInWorld, function(pos, processedByUI)
        if processedByUI or not S.Enabled or S.Mode ~= MODE_TAP then return end
        local cam = workspace.CurrentCamera
        rayParams.FilterDescendantsInstances = {Player.Character, HoldPart}
        local ray = cam:ScreenPointToRay(pos.X, pos.Y)
        local hit = workspace:Raycast(ray.Origin, ray.Direction * 2000, rayParams)

        if S.Action == ACT_ORBIT then
            -- Antippen: ins Orbit aufnehmen / wieder entfernen
            if hit then OrbitToggle(hit.Instance) end
            return
        end

        if hit and hit.Instance == Current then
            Release(holdVel)        -- gehaltenes Teil erneut antippen = ablegen
        elseif hit then
            GrabPart(hit.Instance)  -- neues Teil greifen
        elseif Current then
            Release(holdVel)        -- ins Leere tippen = ablegen
        end
    end)

    api:Connect(Mouse.Button1Down, function()
        if not S.Enabled or S.Mode ~= MODE_HOLD then return end
        if not (Tool and Tool.Parent == Player.Character) then return end
        if S.Action == ACT_ORBIT then
            OrbitToggle(Mouse.Target)
        else
            GrabPart(Mouse.Target)
        end
    end)
    api:Connect(Mouse.Button1Up, function()
        if S.Mode == MODE_HOLD and S.Action == ACT_GRAB and Current then
            Release(holdVel)
        end
    end)

    api:Connect(UIS.InputChanged, function(input, gpe)
        if gpe then return end
        if input.UserInputType == Enum.UserInputType.MouseWheel then
            if S.Action == ACT_ORBIT and #Orbiting > 0 then
                SetRadius(S.OrbitRadius + input.Position.Z)
            elseif Current then
                SetDistance(S.Distance + input.Position.Z * 3)
            end
        end
    end)

    ------------------------------------------------------------
    -- Frame-Updates
    ------------------------------------------------------------
    api:Connect(RunService.RenderStepped, function(dt)
        if not Current then return end
        if not Current.Parent then Release(nil) return end
        local cam = workspace.CurrentCamera
        local newCF = cam.CFrame * CFrame.new(offX, offY, -S.Distance)
        if lastHoldPos and dt > 0 then
            holdVel = holdVel:Lerp((newCF.Position - lastHoldPos) / dt, 0.35)
        end
        lastHoldPos = newCF.Position
        HoldPart.CFrame = newCF
    end)

    api:Connect(RunService.Heartbeat, function(dt)
        -- Greif-Jitter / Besitz-Anzeige
        if Current and Current.Parent then
            local owned = Current.ReceiveAge == 0
            Outline.Adornee = (S.ShowOwned and owned) and Current or nil
            if S.Jitter and owned then
                local t = os.clock() * 15
                local s = math.pi * math.sin(t)
                local r = math.pi / 6 * math.sin(t)
                Current.AssemblyLinearVelocity =
                    Vector3.new(-25.1 + s, 25.1 + s, 25.1 + s) * S.Strength
                Current.AssemblyAngularVelocity = Vector3.new(r, r, r) * S.Strength
            end
        else
            Outline.Adornee = nil
        end

        -- Orbit
        local n = #Orbiting
        if n == 0 then return end
        local char = Player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end

        orbitAngle = (orbitAngle + S.OrbitSpeed * dt) % (math.pi * 2)
        local center = hrp.Position
        for i = n, 1, -1 do
            local e = Orbiting[i]
            local p = e.Part
            if not p or not p.Parent then
                table.remove(Orbiting, i)
            else
                local a = orbitAngle
                if S.OrbitSpread then a += (i - 1) * (math.pi * 2 / n) end
                local pos = center + Vector3.new(
                    math.cos(a) * S.OrbitRadius,
                    S.OrbitHeight,
                    math.sin(a) * S.OrbitRadius
                )
                if dt > 0 then e.Vel = (pos - e.Last) / dt end
                e.Last = pos
                p.CFrame = CFrame.new(pos, center)
                p.AssemblyLinearVelocity = Vector3.zero
                p.AssemblyAngularVelocity = Vector3.zero
            end
        end
    end)

    api:Connect(Player.CharacterAdded, function()
        if S.Enabled then
            task.wait(0.5)
            Refresh()
        end
    end)

    api:OnUnload(function()
        saveToken += 1 -- ausstehendes Speichern verwerfen und direkt schreiben
        api.SaveData(data)
        Release(nil)
        OrbitClear(nil)
        DestroyTool()
        HoldPart:Destroy()
        Outline:Destroy()
        Hud:Destroy()
    end)

    ------------------------------------------------------------
    -- UI
    ------------------------------------------------------------
    local tab = api:CreateTab("Grab")

    local function Hint()
        if S.Mode == MODE_TAP then
            return S.Action == ACT_ORBIT
                and "Teile antippen = ins Orbit, nochmal antippen = entfernen"
                or "Teil antippen = greifen, nochmal antippen = ablegen"
        end
        return "Tool im Inventar ausrüsten und klicken"
    end

    -- Helfer: Wert aus der Speicherdatei übernehmen, Änderungen speichern
    local function numSlider(text, min, max, key, step, cb)
        if type(settings[key]) == "number" then S[key] = math.clamp(settings[key], min, max) end
        return tab:AddSlider(text, min, max, S[key], function(v)
            remember(key, v)
            if cb then cb(v) end
        end, step)
    end
    local function flag(text, key, cb)
        if type(settings[key]) == "boolean" then S[key] = settings[key] end
        return tab:AddToggle(text, S[key], function(v)
            remember(key, v)
            if cb then cb(v) end
        end)
    end

    tab:AddSection("Steuerung")
    tab:AddToggle("Aktiv", false, function(v)
        S.Enabled = v
        if not v then OrbitClear(nil) end
        Refresh()
        if v then api:Notify(Hint(), 3) end
    end)
    actionDropdown = tab:AddDropdown("Aktion", {ACT_GRAB, ACT_ORBIT}, S.Action, function(v)
        remember("Action", v)
        Refresh()
        if S.Enabled then api:Notify(Hint(), 3) end
    end)
    tab:AddDropdown("Modus", {MODE_TAP, MODE_HOLD}, S.Mode, function(v)
        remember("Mode", v)
        Refresh()
    end)
    flag("Touch-Buttons anzeigen", "ShowHud", UpdateHud)

    tab:AddSection("Orbit")
    radSlider = numSlider("Radius", 2, 50, "OrbitRadius", 1)
    numSlider("Geschwindigkeit", 0, 15, "OrbitSpeed", 0.5)
    numSlider("Höhe", -5, 20, "OrbitHeight", 0.5)
    numSlider("Max. Teile", 1, 50, "OrbitMax", 1)
    flag("Gleichmäßig verteilen", "OrbitSpread")
    tab:AddButton("Alle losen Teile auswählen", SelectAllLoose)
    tab:AddButton("Orbit auflösen", function()
        OrbitClear(function(e) return e.Vel end)
    end)

    tab:AddSection("Greifen")
    distSlider = numSlider("Distanz", 5, 150, "Distance", 1)
    flag("Distanz beim Greifen übernehmen", "KeepDistance")
    numSlider("Wurfkraft", 20, 400, "ThrowPower", 5)
    flag("Rotation folgt Kamera", "FollowRot")
    numSlider("Max. Reichweite", 10, 1000, "MaxDistance", 10)

    tab:AddSection("Netzwerk", true)
    flag("Besitz-Anzeige (Akzentfarbe)", "ShowOwned")
    flag("Velocity-Jitter", "Jitter")
    numSlider("Jitter-Stärke", 0, 5, "Strength", 0.1)

    tab:AddSection("Aktionen")
    tab:AddButton("Werfen", Throw)
    tab:AddButton("Ablegen", Drop)
    tab:AddButton("Alles stoppen", StopAll)

    tab:AddParagraph("Orbit",
        "Aktion 'Orbit': Teile kreisen um deinen Charakter. HUD-Buttons ▲/▼ ändern dann den Radius.")

    UpdateHud()
end

return Grab
