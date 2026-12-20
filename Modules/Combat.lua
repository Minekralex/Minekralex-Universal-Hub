--[[
    Combat (für MinekralexHubUi v1.5+)
]]

local Combat = {Name = "Combat"}

function Combat.Init(api)
    local Players     = game:GetService("Players")
    local RunService  = game:GetService("RunService")
    local UIS         = game:GetService("UserInputService")
    local HttpService = game:GetService("HttpService")
    local Player      = Players.LocalPlayer

    local HOLD, ALWAYS = "Halten (RMB / Button)", "Immer"
    local PRIO_CENTER, PRIO_DIST, PRIO_HP = "Nächste zur Mitte", "Nächste Distanz", "Niedrigste HP"
    local FIRE_TOOL, FIRE_CLICK, FIRE_BOTH = "Tool:Activate", "mouse1click", "Beides"
    local PART_LIST = {"Head", "UpperTorso", "Torso", "HumanoidRootPart", "LowerTorso"}
    local DODGE_STEP, DODGE_DASH, DODGE_JUMP = "Sidestep (Teleport)", "Dash (Velocity)", "Sprung"

    local S = {
        -- Aimbot
        Aim = false, AimMode = UIS.TouchEnabled and ALWAYS or HOLD,
        Part = "Head", Priority = PRIO_CENTER,
        Fov = 150, ShowFov = true, Smooth = 4, Predict = 0,
        MaxDist = 500, OnlyInView = true, Sticky = false,
        TeamCheck = true, WallCheck = true,
        IgnoreFriends = false, IgnoreFF = true,

        -- Rage
        Rage = false, RageWall = true, RageFire = true, RageRate = 10,

        -- Autoshoot
        Auto = false, AutoRadius = 40, AutoDelay = 0, AutoRate = 8,
        AutoNeedsAim = false, FireMethod = FIRE_CLICK, AutoEquip = false,

        -- Visuals
        Mark = true, Snapline = false,

        -- Fling
        Fling = false, FlingPower = 10000, AnimId = "",
        FlingProx = false, FlingRange = 15,

        -- Sonstiges
        Spin = false, SpinSpeed = 30, AntiFling = false, God = true,

        -- Hitbox / Reach / Crosshair
        Hitbox = false, HitSize = 10, HitPart = "HumanoidRootPart", HitTransp = 0.7,
        Reach = false, ReachSize = 15,
        Crosshair = false,

        -- Klick-Position
        UseClickPos = true, ClickOffY = 0,

        -- Auto-Dodge
        Dodge = true, DodgeMode = DODGE_STEP,
        DodgeRange = 45, DodgeMinSpeed = 40, DodgeHitRadius = 6,
        DodgeDist = 8, DodgeCd = 0.35,
        DodgeMelee = false, DodgeMeleeRange = 12,

        -- Blickwinkel-Dodge
        DodgeAim = true, AimTolerance = 5, AimRange = 800,
        AimNeedTool = false, AimLos = true,
    }

    local aimHeld = false
    local lastShot, acquiredAt = 0, nil
    local stickyPlr = nil
    local randName, randAt = "Head", 0
    local flingGen, flingTrack = 0, nil
    local ignoreSet = {}
    local friendCache = {}
    local labelAcc = 0
    local origAutoRotate = nil
    local aimToggle, rageToggle, targetLabel
    local FA_IdleAim

    local function getChar() return Player.Character end
    local function getRoot()
        local c = getChar()
        return c and c:FindFirstChild("HumanoidRootPart")
    end
    local function getHum()
        local c = getChar()
        return c and c:FindFirstChildOfClass("Humanoid")
    end

    ------------------------------------------------------------
    -- Gespeicherte Daten (modules/Combat.json)
    ------------------------------------------------------------
    local data = api.LoadData()
    local settings = type(data.Settings) == "table" and data.Settings or {}
    local faSettings = type(data.FullAuto) == "table" and data.FullAuto or {}
    data.Settings, data.FullAuto = settings, faSettings

    local saveToken = 0
    local function save() -- gedrosselt, damit Slider-Ziehen nicht ständig schreibt
        saveToken += 1
        local t = saveToken
        task.delay(0.5, function()
            if t == saveToken then api.SaveData(data) end
        end)
    end
    local function saveNow()
        saveToken += 1
        return api.SaveData(data)
    end

    ------------------------------------------------------------
    -- Filter
    ------------------------------------------------------------
    local function IsFriend(plr)
        local cached = friendCache[plr.UserId]
        if cached ~= nil then return cached end
        friendCache[plr.UserId] = false
        task.spawn(function()
            local ok, res = pcall(function() return Player:IsFriendsWith(plr.UserId) end)
            if ok then friendCache[plr.UserId] = res and true or false end
        end)
        return false
    end

    local function PassFilters(plr, char)
        if plr == Player then return false end
        if S.TeamCheck and plr.Team ~= nil and plr.Team == Player.Team then return false end
        if S.IgnoreFriends and IsFriend(plr) then return false end
        if ignoreSet[plr.Name:lower()] or ignoreSet[plr.DisplayName:lower()] then return false end
        if S.IgnoreFF and char:FindFirstChildOfClass("ForceField") then return false end
        return true
    end

    local function ApplyIgnore(text)
        ignoreSet = {}
        for w in tostring(text):gmatch("[^,%s]+") do ignoreSet[w:lower()] = true end
    end
    if type(data.IgnoreNames) == "string" then ApplyIgnore(data.IgnoreNames) end

    ------------------------------------------------------------
    -- Zielteil + Sichtprüfung + Zielsuche
    ------------------------------------------------------------
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude

    local function ResolvePart(char, cam, center)
        local v = S.Part
        if v == "Zufällig" then
            local now = os.clock()
            if now - randAt > 0.4 then
                randAt = now
                randName = PART_LIST[math.random(#PART_LIST)]
            end
            local p = char:FindFirstChild(randName)
            if p then return p end
        elseif v == "Nächster Teil" then
            local best, bd
            for _, n in ipairs(PART_LIST) do
                local p = char:FindFirstChild(n)
                if p then
                    local sp = cam:WorldToViewportPoint(p.Position)
                    local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                    if not bd or d < bd then best, bd = p, d end
                end
            end
            if best then return best end
        else
            local p = char:FindFirstChild(v)
            if p then return p end
        end
        return char:FindFirstChild("HumanoidRootPart") or char:FindFirstChildWhichIsA("BasePart")
    end

    local function Visible(cam, part, char)
        rayParams.FilterDescendantsInstances = {getChar()}
        local origin = cam.CFrame.Position
        local hit = workspace:Raycast(origin, part.Position - origin, rayParams)
        return hit == nil or hit.Instance:IsDescendantOf(char)
    end

    -- opts: fov (Pixelradius oder nil), wall (bool), noSticky (bool)
    local function Evaluate(plr, cam, center, myRoot, opts)
        local char = plr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 or not PassFilters(plr, char) then return nil end
        local part = ResolvePart(char, cam, center)
        if not part then return nil end

        local worldDist = (part.Position - myRoot.Position).Magnitude
        if worldDist > S.MaxDist then return nil end

        local sp, onScreen = cam:WorldToViewportPoint(part.Position)
        if (S.OnlyInView or opts.fov) and not onScreen then return nil end

        local screenDist = onScreen and (Vector2.new(sp.X, sp.Y) - center).Magnitude or (1e5 + worldDist)
        if opts.fov and screenDist > opts.fov then return nil end
        if opts.wall and not Visible(cam, part, char) then return nil end

        local score
        if S.Priority == PRIO_DIST then score = worldDist
        elseif S.Priority == PRIO_HP then score = hum.Health
        else score = screenDist end
        return part, score
    end

    local function GetTarget(opts)
        local cam = workspace.CurrentCamera
        local myRoot = getRoot()
        if not cam or not myRoot then return nil end
        local vp = cam.ViewportSize
        local center = Vector2.new(vp.X / 2, vp.Y / 2)

        if S.Sticky and not opts.noSticky and stickyPlr and stickyPlr.Parent then
            local part = Evaluate(stickyPlr, cam, center, myRoot, {wall = opts.wall})
            if part then return part, stickyPlr end
        end
        stickyPlr = nil

        local bestPart, bestPlr, bestScore = nil, nil, math.huge
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= Player then
                local part, score = Evaluate(plr, cam, center, myRoot, opts)
                if part and score < bestScore then
                    bestPart, bestPlr, bestScore = part, plr, score
                end
            end
        end
        if bestPlr and S.Sticky and not opts.noSticky then stickyPlr = bestPlr end
        return bestPart, bestPlr
    end

    ------------------------------------------------------------
    -- Klick-Position (einmal wählen, wird in modules/Combat.json gespeichert)
    ------------------------------------------------------------
    local clickPos = nil -- {x, y} als Anteil der Bildschirmgröße (0..1)
    local clickLabel

    do
        local cp = data.ClickPos
        if type(cp) == "table" and tonumber(cp.x) and tonumber(cp.y) then
            clickPos = {x = tonumber(cp.x), y = tonumber(cp.y)}
        end
        if type(data.UseClickPos) == "boolean" then S.UseClickPos = data.UseClickPos end
        if tonumber(data.ClickOffY) then S.ClickOffY = math.clamp(tonumber(data.ClickOffY), -80, 80) end

        -- Einmalige Übernahme aus der alten Datei (MinekralexHub/combat_clickpos.json)
        if not clickPos and type(isfile) == "function" and type(readfile) == "function" then
            pcall(function()
                local path = "MinekralexHub/combat_clickpos.json"
                if not isfile(path) then return end
                local old = HttpService:JSONDecode(readfile(path))
                if type(old) ~= "table" then return end
                if tonumber(old.x) and tonumber(old.y) then
                    clickPos = {x = tonumber(old.x), y = tonumber(old.y)}
                end
                if old.use ~= nil then S.UseClickPos = old.use and true or false end
                if tonumber(old.oy) then S.ClickOffY = math.clamp(tonumber(old.oy), -80, 80) end
                data.ClickPos = clickPos
                data.UseClickPos, data.ClickOffY = S.UseClickPos, S.ClickOffY
                save()
            end)
        end
    end

    local function StoreClick()
        data.ClickPos = clickPos -- nil entfernt den Eintrag
        data.UseClickPos = S.UseClickPos
        data.ClickOffY = S.ClickOffY
        save()
    end

    local function ClickLabelText()
        if not clickPos then return "Klick-Position: nicht gesetzt (Standard-Mausposition)" end
        return ("Klick-Position: %d%% / %d%% des Bildschirms"):format(
            math.floor(clickPos.x * 100 + 0.5), math.floor(clickPos.y * 100 + 0.5))
    end

    -- Klickt an der gespeicherten Position (oder normal, wenn keine gesetzt ist)
    local function ClickAt()
        local cam = workspace.CurrentCamera
        if clickPos and S.UseClickPos and cam then
            local vp = cam.ViewportSize
            local x, y = clickPos.x * vp.X, clickPos.y * vp.Y + S.ClickOffY
            local done = false
            local okV, vim = pcall(function() return game:GetService("VirtualInputManager") end)
            if okV and vim then
                done = pcall(function()
                    vim:SendMouseButtonEvent(x, y, 0, true, game, 0)
                    vim:SendMouseButtonEvent(x, y, 0, false, game, 0)
                end)
            end
            if not done and type(mousemoveabs) == "function" and type(mouse1click) == "function" then
                done = pcall(function() mousemoveabs(x, y); mouse1click() end)
            end
            return done
        end
        if type(mouse1click) == "function" then
            return pcall(mouse1click)
        end
        return false
    end

    -- Picker-Overlay: auf den Bildschirm tippen/ziehen, dann bestätigen
    local Overlay = Instance.new("Frame")
    Overlay.Size = UDim2.fromScale(1, 1)
    Overlay.BackgroundColor3 = Color3.new(0, 0, 0)
    Overlay.BackgroundTransparency = 0.8
    Overlay.BorderSizePixel = 0
    Overlay.Active = true
    Overlay.Visible = false
    Overlay.ZIndex = 500
    Overlay.Parent = api.Gui

    local Marker = Instance.new("Frame")
    Marker.AnchorPoint = Vector2.new(0.5, 0.5)
    Marker.Size = UDim2.fromOffset(56, 56)
    Marker.BackgroundTransparency = 1
    Marker.ZIndex = 501
    Marker.Parent = Overlay
    Instance.new("UICorner", Marker).CornerRadius = UDim.new(1, 0)
    local ms = Instance.new("UIStroke", Marker)
    ms.Thickness = 2.5
    api:AccentProp(ms, "Color")
    for _, sz in ipairs({UDim2.new(1, 0, 0, 2), UDim2.new(0, 2, 1, 0)}) do
        local bar = Instance.new("Frame")
        bar.AnchorPoint = Vector2.new(0.5, 0.5)
        bar.Position = UDim2.fromScale(0.5, 0.5)
        bar.Size = sz
        bar.BorderSizePixel = 0
        bar.ZIndex = 502
        bar.Parent = Marker
        api:AccentProp(bar, "BackgroundColor3")
    end

    local PickBar = Instance.new("Frame")
    PickBar.AnchorPoint = Vector2.new(0.5, 0)
    PickBar.Position = UDim2.new(0.5, 0, 0, 12)
    PickBar.Size = UDim2.fromOffset(320, 78)
    PickBar.BackgroundColor3 = api.Theme.Topbar
    PickBar.BorderSizePixel = 0
    PickBar.ZIndex = 510
    PickBar.Parent = Overlay
    Instance.new("UICorner", PickBar).CornerRadius = UDim.new(0, 8)

    local PickLbl = Instance.new("TextLabel")
    PickLbl.BackgroundTransparency = 1
    PickLbl.Font = Enum.Font.GothamMedium
    PickLbl.TextSize = 13
    PickLbl.TextColor3 = api.Theme.Text
    PickLbl.Text = "Tippe oder ziehe auf die Klick-Stelle"
    PickLbl.Size = UDim2.new(1, -16, 0, 30)
    PickLbl.Position = UDim2.fromOffset(8, 4)
    PickLbl.ZIndex = 511
    PickLbl.Parent = PickBar

    local function PickBtn(text, x)
        local b = Instance.new("TextButton")
        b.Text = text
        b.Font = Enum.Font.GothamBold
        b.TextSize = 14
        b.Size = UDim2.fromOffset(144, 32)
        b.Position = UDim2.fromOffset(x, 38)
        b.BorderSizePixel = 0
        b.ZIndex = 511
        b.Parent = PickBar
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        return b
    end
    local OkBtn = PickBtn("✓ Speichern", 10)
    OkBtn.TextColor3 = api.Theme.Background
    api:AccentProp(OkBtn, "BackgroundColor3")
    local CancelBtn = PickBtn("✕ Abbrechen", 166)
    CancelBtn.TextColor3 = Color3.new(1, 1, 1)
    CancelBtn.BackgroundColor3 = api.Theme.Danger

    local pickX, pickY = 0, 0
    local picking, dragging = false, false

    local function SetMarker(x, y)
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
        pickX, pickY = math.clamp(x, 0, vp.X), math.clamp(y, 0, vp.Y)
        Marker.Position = UDim2.fromOffset(pickX, pickY)
        PickLbl.Text = ("Position: %d, %d  (ziehen zum Feinjustieren)"):format(pickX, pickY)
    end

    local function ClosePicker()
        picking, dragging = false, false
        Overlay.Visible = false
    end

    local function OpenPicker()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
        picking = true
        Overlay.Visible = true
        if clickPos then SetMarker(clickPos.x * vp.X, clickPos.y * vp.Y)
        else SetMarker(vp.X / 2, vp.Y / 2) end
    end

    api:Connect(Overlay.InputBegan, function(i)
        if not picking then return end
        if i.UserInputType == Enum.UserInputType.Touch
        or i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            SetMarker(i.Position.X, i.Position.Y)
        end
    end)
    api:Connect(UIS.InputChanged, function(i)
        if picking and dragging and (i.UserInputType == Enum.UserInputType.Touch
        or i.UserInputType == Enum.UserInputType.MouseMovement) then
            SetMarker(i.Position.X, i.Position.Y)
        end
    end)
    api:Connect(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.Touch
        or i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)

    api:Connect(OkBtn.Activated, function()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
        clickPos = {x = pickX / vp.X, y = pickY / vp.Y}
        data.ClickPos, data.UseClickPos, data.ClickOffY = clickPos, S.UseClickPos, S.ClickOffY
        local ok = saveNow()
        ClosePicker()
        if clickLabel then clickLabel:Set(ClickLabelText()) end
        api:Notify(ok and "Klick-Position gespeichert" or "Klick-Position gesetzt (Executor kann nicht speichern)", 3)
    end)
    api:Connect(CancelBtn.Activated, ClosePicker)

    ------------------------------------------------------------
    -- Schießen
    ------------------------------------------------------------
    local function Fire()
        local char, hum = getChar(), getHum()
        if not char or not hum then return end
        local tool = char:FindFirstChildOfClass("Tool")
        if not tool and S.AutoEquip then
            local bp = Player:FindFirstChildOfClass("Backpack")
            local t = bp and bp:FindFirstChildOfClass("Tool")
            if t then pcall(function() hum:EquipTool(t) end) end
            return
        end
        if (S.FireMethod == FIRE_TOOL or S.FireMethod == FIRE_BOTH) and tool then
            pcall(function() tool:Activate() end)
        end
        if S.FireMethod == FIRE_CLICK or S.FireMethod == FIRE_BOTH then
            ClickAt()
        end
    end

    ------------------------------------------------------------
    -- Visuals: FOV-Kreis, Highlight, Snapline, Touch-Button
    ------------------------------------------------------------
    local Circle = Instance.new("Frame")
    Circle.AnchorPoint = Vector2.new(0.5, 0.5)
    Circle.Position = UDim2.fromScale(0.5, 0.5)
    Circle.BackgroundTransparency = 1
    Circle.Visible = false
    Circle.Parent = api.Gui
    Instance.new("UICorner", Circle).CornerRadius = UDim.new(1, 0)
    local cs = Instance.new("UIStroke", Circle)
    cs.Thickness = 1.5
    api:AccentProp(cs, "Color") -- FOV-Kreis folgt der Akzentfarbe

    local Line = Instance.new("Frame")
    Line.AnchorPoint = Vector2.new(0.5, 0.5)
    Line.BackgroundColor3 = Color3.fromRGB(255, 80, 80)
    Line.BorderSizePixel = 0
    Line.Visible = false
    Line.Parent = api.Gui
    Line:SetAttribute("NoRecolor", true)

    local Mark = Instance.new("Highlight")
    Mark.FillColor = Color3.fromRGB(255, 80, 80)
    Mark.FillTransparency = 0.6
    Mark.OutlineColor = Color3.fromRGB(255, 80, 80)
    Mark.Parent = workspace.Terrain

    local function UpdateCircle()
        Circle.Size = UDim2.fromOffset(S.Fov * 2, S.Fov * 2)
        Circle.Visible = S.Aim and S.ShowFov and not S.Rage
    end

    local AimBtn = Instance.new("TextButton")
    AimBtn.Text = "Aim"
    AimBtn.Font = Enum.Font.GothamBold
    AimBtn.TextSize = 14
    AimBtn.BackgroundTransparency = 0.2
    AimBtn.AnchorPoint = Vector2.new(1, 0.5)
    AimBtn.Position = UDim2.new(1, -170, 0.5, 0)
    AimBtn.Size = UDim2.fromOffset(60, 60)
    AimBtn.AutoButtonColor = false
    AimBtn.BorderSizePixel = 0
    AimBtn.Visible = false
    AimBtn:SetAttribute("NoRecolor", true) -- Farben setzt PaintAimBtn selbst
    AimBtn.Parent = api.Gui
    Instance.new("UICorner", AimBtn).CornerRadius = UDim.new(0, 30)

    local function PaintAimBtn()
        local T = api.Theme
        AimBtn.BackgroundColor3 = aimHeld and T.Accent or T.Element
        AimBtn.TextColor3 = aimHeld and T.Background or T.Text
    end
    PaintAimBtn()
    api:OnSchemeChanged(PaintAimBtn)

    local function UpdateBtn()
        AimBtn.Visible = S.Aim and S.AimMode == HOLD and UIS.TouchEnabled
        PaintAimBtn()
    end
    api:Connect(AimBtn.Activated, function()
        aimHeld = not aimHeld
        PaintAimBtn()
    end)

    local aimKey, rageKey
    api:Connect(UIS.InputBegan, function(i, gpe)
        if gpe then return end
        if i.UserInputType == Enum.UserInputType.MouseButton2 and S.AimMode == HOLD then
            aimHeld = true
        end
        if i.UserInputType == Enum.UserInputType.Keyboard and not UIS:GetFocusedTextBox() then
            if aimKey and i.KeyCode == aimKey and aimToggle then aimToggle:Set(not aimToggle:Get()) end
            if rageKey and i.KeyCode == rageKey and rageToggle then rageToggle:Set(not rageToggle:Get()) end
        end
    end)
    api:Connect(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton2 and S.AimMode == HOLD then
            aimHeld = false
        end
    end)

    ------------------------------------------------------------
    -- Haupt-Loop
    ------------------------------------------------------------
    api:Connect(RunService.RenderStepped, function(dt)
        local cam = workspace.CurrentCamera
        if not cam then return end

        local aimActive = S.Aim and (S.AimMode == ALWAYS or aimHeld)
        local part, plr

        if S.Rage then
            part, plr = GetTarget({wall = S.RageWall})
        elseif aimActive then
            part, plr = GetTarget({fov = S.Fov, wall = S.WallCheck})
        end

        if part then
            local aimPos = part.Position + part.AssemblyLinearVelocity * S.Predict
            local goal = CFrame.lookAt(cam.CFrame.Position, aimPos)
            local alpha = S.Rage and 1 or (1 / math.max(S.Smooth, 1))
            cam.CFrame = cam.CFrame:Lerp(goal, alpha)

            if S.Rage and S.RageFire then
                local now = os.clock()
                if now - lastShot >= 1 / S.RageRate then
                    lastShot = now
                    Fire()
                end
            end
        elseif FA_IdleAim then
            FA_IdleAim(cam)
        end

        -- Autoshoot (Triggerbot)
        if S.Auto and (not S.AutoNeedsAim or aimActive or S.Rage) then
            local tpart = GetTarget({fov = S.AutoRadius, wall = true, noSticky = true})
            if tpart then
                local now = os.clock()
                acquiredAt = acquiredAt or now
                if now - acquiredAt >= S.AutoDelay / 1000 and now - lastShot >= 1 / S.AutoRate then
                    lastShot = now
                    Fire()
                end
            else
                acquiredAt = nil
            end
        else
            acquiredAt = nil
        end

        -- Markierung + Snapline
        local showMark = part ~= nil and S.Mark
        Mark.Adornee = showMark and plr.Character or nil
        Mark.Enabled = showMark

        if part and S.Snapline then
            local sp, on = cam:WorldToViewportPoint(part.Position)
            if on then
                local vp = cam.ViewportSize
                local a = Vector2.new(vp.X / 2, vp.Y)
                local b = Vector2.new(sp.X, sp.Y)
                local d = b - a
                Line.Size = UDim2.fromOffset(d.Magnitude, 2)
                Line.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
                Line.Rotation = math.deg(math.atan2(d.Y, d.X))
                Line.Visible = true
            else
                Line.Visible = false
            end
        else
            Line.Visible = false
        end

        -- Ziel-Info
        labelAcc += dt
        if labelAcc >= 0.2 and targetLabel then
            labelAcc = 0
            if part and plr then
                local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
                local root = getRoot()
                local dist = root and math.floor((part.Position - root.Position).Magnitude) or 0
                targetLabel:Set(("Ziel: %s | HP %d | %d Studs"):format(
                    plr.DisplayName, hum and math.floor(hum.Health) or 0, dist))
            else
                targetLabel:Set("Ziel: –")
            end
        end
    end)

    ------------------------------------------------------------
    -- Spinbot + Selbstschutz
    ------------------------------------------------------------
    api:Connect(RunService.Heartbeat, function()
        if S.Spin then
            local root = getRoot()
            if root then root.CFrame = root.CFrame * CFrame.Angles(0, math.rad(S.SpinSpeed), 0) end
        end
    end)

    api:Connect(RunService.Stepped, function()
        if not S.AntiFling or S.Fling then return end
        local root = getRoot()
        if root and (root.AssemblyAngularVelocity.Magnitude > 100
            or root.AssemblyLinearVelocity.Magnitude > 300) then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    end)

    ------------------------------------------------------------
    -- Walk-Fling
    ------------------------------------------------------------
    local function StopAnim()
        if flingTrack then
            pcall(function() flingTrack:Stop() end)
            flingTrack = nil
        end
    end

    local function PlayAnim()
        StopAnim()
        local id = S.AnimId:match("%d+")
        local hum = getHum()
        if not id or not hum then return end
        local animator = hum:FindFirstChildOfClass("Animator") or hum
        local anim = Instance.new("Animation")
        anim.AnimationId = "rbxassetid://" .. id
        local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
        if ok and track then
            track.Priority = Enum.AnimationPriority.Action
            track.Looped = true
            track:Play()
            flingTrack = track
        end
    end

    local function SomeoneNear(root)
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= Player and plr.Character then
                local r = plr.Character:FindFirstChild("HumanoidRootPart")
                if r and (r.Position - root.Position).Magnitude <= S.FlingRange then return true end
            end
        end
        return false
    end

    local function StopFling()
        flingGen += 1
        S.Fling = false
        StopAnim()
        local root = getRoot()
        if root then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    end

    local function StartFling()
        flingGen += 1
        local gen = flingGen
        PlayAnim()
        task.spawn(function()
            while S.Fling and gen == flingGen do
                local root = getRoot()
                if root and (not S.FlingProx or SomeoneNear(root)) then
                    local vel = root.AssemblyLinearVelocity
                    root.AssemblyLinearVelocity = vel * S.FlingPower + Vector3.new(0, S.FlingPower, 0)
                    RunService.RenderStepped:Wait()
                    if root.Parent then root.AssemblyLinearVelocity = vel end
                end
                RunService.Heartbeat:Wait()
            end
        end)
    end

    api:Connect(Player.CharacterAdded, function()
        if S.Fling then
            task.wait(0.8)
            if S.Fling then PlayAnim() end
        end
    end)

    ------------------------------------------------------------
    -- Auto-Dodge (Projektile + optional Nahkampf)
    ------------------------------------------------------------
    local lastDodge, dodgeCount, dodgeAcc = 0, 0, 0
    local dodgeLabel
    local overlap = OverlapParams.new()
    overlap.FilterType = Enum.RaycastFilterType.Exclude

    local function PathClear(root, dir, dist)
        rayParams.FilterDescendantsInstances = {getChar()}
        return workspace:Raycast(root.Position, dir * (dist + 2), rayParams) == nil
    end

    local function DoDodge(dir)
        local root, hum = getRoot(), getHum()
        if not root or not hum then return end
        dir = Vector3.new(dir.X, 0, dir.Z)
        if dir.Magnitude < 0.01 then return end
        dir = dir.Unit

        local mode = S.DodgeMode
        if mode ~= DODGE_JUMP then
            if not PathClear(root, dir, S.DodgeDist) then dir = -dir end
            if not PathClear(root, dir, S.DodgeDist) then mode = DODGE_JUMP end
        end

        if mode == DODGE_STEP then
            root.CFrame = root.CFrame + dir * S.DodgeDist
        elseif mode == DODGE_DASH then
            local v = root.AssemblyLinearVelocity
            root.AssemblyLinearVelocity = Vector3.new(dir.X * S.DodgeDist * 10, v.Y, dir.Z * S.DodgeDist * 10)
        else
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
        end

        dodgeCount += 1
        if dodgeLabel then dodgeLabel:Set("Ausweichmanöver: " .. dodgeCount) end
    end

    -- Sucht fliegende, ungeankerte Teile, die in Kürze nahe an dir vorbeikommen
    local function FindProjectileThreat(root)
        overlap.FilterDescendantsInstances = {getChar()}
        local pos = root.Position
        local bestT, bestDir = math.huge, nil
        for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, S.DodgeRange, overlap)) do
            if not p.Anchored then
                local v = p.AssemblyLinearVelocity
                local speed = v.Magnitude
                if speed >= S.DodgeMinSpeed then
                    local m = p:FindFirstAncestorOfClass("Model")
                    if not (m and m:FindFirstChildOfClass("Humanoid")) then -- Charakterteile ignorieren
                        local t = (pos - p.Position):Dot(v) / (speed * speed)
                        if t > 0 and t < 1.2 and t < bestT then
                            local closest = (p.Position + v * t) - pos
                            if closest.Magnitude <= S.DodgeHitRadius + p.Size.Magnitude / 4 then
                                local perp = v.Unit:Cross(Vector3.yAxis)
                                if perp.Magnitude > 0.01 then
                                    if perp:Dot(-closest) < 0 then perp = -perp end
                                    bestT, bestDir = t, perp
                                end
                            end
                        end
                    end
                end
            end
        end
        return bestDir
    end

    -- Gegner mit Tool in Reichweite: Schritt zur Seite und weg vom Gegner
    local function FindMeleeThreat(root)
        for _, plr in ipairs(Players:GetPlayers()) do
            local char = plr.Character
            if plr ~= Player and char and char:FindFirstChildOfClass("Tool") and PassFilters(plr, char) then
                local r = char:FindFirstChild("HumanoidRootPart")
                if r then
                    local away = root.Position - r.Position
                    if away.Magnitude <= S.DodgeMeleeRange then
                        away = Vector3.new(away.X, 0, away.Z)
                        if away.Magnitude > 0.01 then
                            local side = away.Unit:Cross(Vector3.yAxis) * (math.random() < 0.5 and 1 or -1)
                            return away.Unit + side * 0.8
                        end
                    end
                end
            end
        end
        return nil
    end

    -- Blickwinkel-Modus: weicht aus, sobald ein Gegner mit seiner Blicklinie auf dich zielt
    local aimLabel, lastAimName = nil, nil

    local function SetAimLabel(name)
        if name ~= lastAimName then
            lastAimName = name
            if aimLabel then
                aimLabel:Set(name and ("Anvisiert von: " .. name) or "Anvisiert von: –")
            end
        end
    end

    local function FindAimThreat(root)
        local myPos, myChar = root.Position, getChar()
        local bestDir, bestName, bestMiss = nil, nil, math.huge
        for _, plr in ipairs(Players:GetPlayers()) do
            local char = plr.Character
            if plr ~= Player and char and PassFilters(plr, char) then
                local hum = char:FindFirstChildOfClass("Humanoid")
                local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
                if hum and hum.Health > 0 and head
                    and (not S.AimNeedTool or char:FindFirstChildOfClass("Tool")) then
                    local origin = head.Position
                    local look = head.CFrame.LookVector
                    local toMe = myPos - origin
                    local dist = toMe.Magnitude
                    if dist > 1 and dist <= S.AimRange then
                        local proj = toMe:Dot(look)
                        if proj > 0 then
                            local offset = toMe - look * proj -- Abstand deiner Position zur Blicklinie
                            local miss = offset.Magnitude
                            if miss <= S.AimTolerance and miss < bestMiss then
                                local visible = true
                                if S.AimLos then
                                    rayParams.FilterDescendantsInstances = {char}
                                    local hit = workspace:Raycast(origin, toMe, rayParams)
                                    visible = hit == nil or (myChar ~= nil and hit.Instance:IsDescendantOf(myChar))
                                end
                                if visible then
                                    -- weg von der Blicklinie; bei Mittelpunkt-Treffer zufällige Seite
                                    local dir = Vector3.new(offset.X, 0, offset.Z)
                                    if miss < 0.5 or dir.Magnitude < 0.1 then
                                        dir = look:Cross(Vector3.yAxis) * (math.random() < 0.5 and 1 or -1)
                                    end
                                    bestDir, bestName, bestMiss = dir, plr.DisplayName, miss
                                end
                            end
                        end
                    end
                end
            end
        end
        SetAimLabel(bestName)
        return bestDir
    end

    api:Connect(RunService.Heartbeat, function(dt)
        if not (S.Dodge or S.DodgeAim) then SetAimLabel(nil) return end
        dodgeAcc += dt
        if dodgeAcc < 0.05 then return end
        dodgeAcc = 0
        local root, hum = getRoot(), getHum()
        if not root or not hum or hum.Health <= 0 then return end
        local now = os.clock()
        if now - lastDodge < S.DodgeCd then return end

        local dir
        if S.Dodge then
            dir = FindProjectileThreat(root)
            if not dir and S.DodgeMelee then dir = FindMeleeThreat(root) end
        end
        if not dir and S.DodgeAim then dir = FindAimThreat(root) end
        if dir then
            lastDodge = now
            DoDodge(dir)
        end
    end)

    ------------------------------------------------------------
    -- Godmode (clientseitig: Health ständig auffüllen, Todes-Zustände sperren)
    ------------------------------------------------------------
    local function ApplyGodStates(hum, enabled)
        pcall(function()
            hum:SetStateEnabled(Enum.HumanoidStateType.Dead, enabled)
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, enabled)
            hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, enabled)
        end)
    end

    local function SetGod(v)
        S.God = v and true or false
        local hum = getHum()
        if hum then ApplyGodStates(hum, not S.God) end
    end

    api:Connect(RunService.Heartbeat, function()
        if not S.God then return end
        local hum = getHum()
        if hum and hum.Health > 0 and hum.Health < hum.MaxHealth then
            hum.Health = hum.MaxHealth
        end
    end)

    api:Connect(Player.CharacterAdded, function(char)
        if S.God then
            local hum = char:WaitForChild("Humanoid", 10)
            if hum and S.God then ApplyGodStates(hum, false) end
        end
    end)

    ------------------------------------------------------------
    -- Hitbox-Erweiterung (lokal, Filter gelten auch hier)
    ------------------------------------------------------------
    local hitOrig = {}

    local function RestorePart(part, o)
        if part.Parent then
            part.Size, part.Transparency = o.Size, o.Transparency
            part.CanCollide, part.Massless = o.CanCollide, o.Massless
        end
    end

    local function RestoreHitboxes()
        for part, o in pairs(hitOrig) do RestorePart(part, o) end
        hitOrig = {}
    end

    local function UpdateHitboxes()
        local active = {}
        local size = Vector3.new(S.HitSize, S.HitSize, S.HitSize)
        for _, plr in ipairs(Players:GetPlayers()) do
            local char = plr.Character
            if plr ~= Player and char and PassFilters(plr, char) then
                local part = char:FindFirstChild(S.HitPart)
                if part and part:IsA("BasePart") then
                    active[part] = true
                    if not hitOrig[part] then
                        hitOrig[part] = {
                            Size = part.Size, Transparency = part.Transparency,
                            CanCollide = part.CanCollide, Massless = part.Massless,
                        }
                    end
                    part.Size = size
                    part.Transparency = S.HitTransp
                    part.CanCollide = false
                    part.Massless = true
                end
            end
        end
        for part, o in pairs(hitOrig) do
            if not part.Parent then
                hitOrig[part] = nil
            elseif not active[part] then
                RestorePart(part, o)
                hitOrig[part] = nil
            end
        end
    end

    ------------------------------------------------------------
    -- Tool-Reach (Handle des ausgerüsteten Tools vergrößern)
    ------------------------------------------------------------
    local reachOrig = nil

    local function RestoreReach()
        if reachOrig and reachOrig.part.Parent then
            reachOrig.part.Size = reachOrig.Size
            reachOrig.part.Massless = reachOrig.Massless
        end
        reachOrig = nil
    end

    local function UpdateReach()
        local char = getChar()
        local tool = char and char:FindFirstChildOfClass("Tool")
        local handle = tool and tool:FindFirstChild("Handle")
        if reachOrig and reachOrig.part ~= handle then RestoreReach() end
        if handle and handle:IsA("BasePart") then
            if not reachOrig then
                reachOrig = {part = handle, Size = handle.Size, Massless = handle.Massless}
            end
            handle.Size = Vector3.new(S.ReachSize, S.ReachSize, S.ReachSize)
            handle.Massless = true
        end
    end

    local hitAcc = 0
    api:Connect(RunService.Heartbeat, function(dt)
        hitAcc += dt
        if hitAcc < 0.2 then return end
        hitAcc = 0
        if S.Hitbox then UpdateHitboxes() end
        if S.Reach then UpdateReach() end
    end)

    ------------------------------------------------------------
    -- Crosshair
    ------------------------------------------------------------
    local Cross = Instance.new("Frame")
    Cross.AnchorPoint = Vector2.new(0.5, 0.5)
    Cross.Position = UDim2.fromScale(0.5, 0.5)
    Cross.Size = UDim2.fromOffset(14, 14)
    Cross.BackgroundTransparency = 1
    Cross.Visible = false
    Cross.Parent = api.Gui
    for _, sz in ipairs({UDim2.new(1, 0, 0, 2), UDim2.new(0, 2, 1, 0)}) do
        local bar = Instance.new("Frame")
        bar.AnchorPoint = Vector2.new(0.5, 0.5)
        bar.Position = UDim2.fromScale(0.5, 0.5)
        bar.Size = sz
        bar.BorderSizePixel = 0
        bar.Parent = Cross
        api:AccentProp(bar, "BackgroundColor3") -- Crosshair folgt der Akzentfarbe
    end

    ------------------------------------------------------------
    -- Full-Auto-Modus
    ------------------------------------------------------------
    local FA = {
        Active = false,
        Autostart = false,    -- true = startet automatisch nach dem Laden
        Height = 70,          -- Steighöhe (Studs)
        ClimbSpeed = 80,
        Speed = 60,           -- Vorwärtsgeschwindigkeit
        ForwardTime = 0.6,    -- Sekunden vorwärts, danach Hover
        StrafeSpeed = 50,
        StrafeTime = 1.2,     -- mittleres Seitenwechsel-Intervall
        Pitch = 20,           -- Blick leicht nach vorne unten (Grad)
        StopKey = Enum.KeyCode.End,
    }
    local faBV, faDir, faPhase, faT, faSide, faNext, faSaved, faStartY
    local faToggle, faStopBtn
    faT, faSide, faNext = 0, 1, 1.2

    local function ParseKey(t)
        t = tostring(t):lower()
        for _, k in ipairs(Enum.KeyCode:GetEnumItems()) do
            if k.Name:lower() == t then return k end
        end
        return nil
    end
    if type(faSettings.StopKey) == "string" then
        FA.StopKey = ParseKey(faSettings.StopKey) or FA.StopKey
    end

    local function FA_Setup()
        local root, hum, cam = getRoot(), getHum(), workspace.CurrentCamera
        if not root or not hum or not cam then return false end
        if faBV then faBV:Destroy() end
        faBV = Instance.new("BodyVelocity")
        faBV.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        faBV.Velocity = Vector3.zero
        faBV.Parent = root
        hum.PlatformStand = true

        local look = cam.CFrame.LookVector
        faDir = Vector3.new(look.X, 0, look.Z)
        faDir = faDir.Magnitude > 0.01 and faDir.Unit or Vector3.new(0, 0, -1)
        faStartY = root.Position.Y
        faPhase, faT = "climb", 0
        return true
    end

    local function FA_Start()
        if FA.Active then return end
        if not FA_Setup() then
            api:Notify("Full-Auto: Charakter noch nicht bereit", 3)
            return
        end
        FA.Active = true
        faSaved = {
            OnlyInView = S.OnlyInView, Rage = S.Rage, RageFire = S.RageFire,
            Dodge = S.Dodge, DodgeAim = S.DodgeAim, DodgeMode = S.DodgeMode,
        }
        S.OnlyInView = false          -- Rage darf auch Ziele außerhalb des Bildes nehmen
        S.RageFire = true
        S.Dodge, S.DodgeAim = true, true
        S.DodgeMode = DODGE_STEP      -- Teleport-Ausweichen passt zum Fliegen
        if rageToggle then rageToggle:Set(true) else S.Rage = true; UpdateCircle() end
        if faStopBtn then faStopBtn.Visible = true end
        api:Notify("Full-Auto AN – Stopp: " .. FA.StopKey.Name .. " oder Button", 4)
    end

    local function FA_Stop()
        if not FA.Active then return end
        FA.Active = false
        if faBV then faBV:Destroy(); faBV = nil end
        local hum, root = getHum(), getRoot()
        if hum then hum.PlatformStand = false end
        if root then
            root.CanCollide = true
            root.AssemblyLinearVelocity = Vector3.zero
        end
        if faSaved then
            S.OnlyInView, S.RageFire = faSaved.OnlyInView, faSaved.RageFire
            S.Dodge, S.DodgeAim, S.DodgeMode = faSaved.Dodge, faSaved.DodgeAim, faSaved.DodgeMode
            if rageToggle then rageToggle:Set(faSaved.Rage) else S.Rage = faSaved.Rage end
        end
        if faStopBtn then faStopBtn.Visible = false end
        api:Notify("Full-Auto AUS", 2)
    end

    -- Kamera schaut leicht nach vorne unten, solange Rage kein Ziel hat
    FA_IdleAim = function(cam)
        if not FA.Active or not faDir then return end
        local pos = cam.CFrame.Position
        local p = math.rad(FA.Pitch)
        local dir = faDir * math.cos(p) + Vector3.new(0, -math.sin(p), 0)
        cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(pos, pos + dir), 0.15)
    end

    -- Flug: hoch -> vorwärts -> in der Luft stehen + seitlich pendeln
    api:Connect(RunService.Heartbeat, function(dt)
        if not FA.Active then return end
        local root, hum = getRoot(), getHum()
        if not root or not hum or hum.Health <= 0 then return end
        if not faBV or faBV.Parent ~= root then   -- z.B. nach Respawn neu starten
            if not FA_Setup() then return end
        end
        faT += dt
        local v = Vector3.zero
        if faPhase == "climb" then
            v = Vector3.new(0, FA.ClimbSpeed, 0)
            if root.Position.Y - faStartY >= FA.Height then faPhase, faT = "forward", 0 end
        elseif faPhase == "forward" then
            v = faDir * FA.Speed
            if faT >= FA.ForwardTime then
                faPhase, faT, faSide = "hover", 0, 1
                faNext = FA.StrafeTime * (0.6 + math.random() * 0.8)
            end
        else
            local right = faDir:Cross(Vector3.yAxis)
            v = right * faSide * FA.StrafeSpeed
            if faT >= faNext then
                faT, faSide = 0, -faSide
                faNext = FA.StrafeTime * (0.6 + math.random() * 0.8)
            end
        end
        faBV.Velocity = v
        root.AssemblyAngularVelocity = Vector3.zero
    end)

    -- Noclip
    api:Connect(RunService.Stepped, function()
        if not FA.Active then return end
        local c = getChar()
        if not c then return end
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
        end
    end)

    -- Stopp-Taste
    api:Connect(UIS.InputBegan, function(i, gpe)
        if gpe or UIS:GetFocusedTextBox() then return end
        if i.UserInputType == Enum.UserInputType.Keyboard and i.KeyCode == FA.StopKey and FA.Active then
            if faToggle then faToggle:Set(false) else FA_Stop() end
        end
    end)

    -- Stopp-Button (für Touch/Mobile)
    faStopBtn = Instance.new("TextButton")
    faStopBtn.Text = "Full-Auto STOP"
    faStopBtn.Font = Enum.Font.GothamBold
    faStopBtn.TextSize = 14
    faStopBtn.TextColor3 = Color3.new(1, 1, 1)
    faStopBtn.BackgroundColor3 = api.Theme.Danger
    faStopBtn.AnchorPoint = Vector2.new(0.5, 0)
    faStopBtn.Position = UDim2.new(0.5, 0, 0, 8)
    faStopBtn.Size = UDim2.fromOffset(150, 34)
    faStopBtn.BorderSizePixel = 0
    faStopBtn.Visible = false
    faStopBtn.ZIndex = 50
    faStopBtn.Parent = api.Gui
    Instance.new("UICorner", faStopBtn).CornerRadius = UDim.new(0, 8)
    api:Connect(faStopBtn.Activated, function()
        if faToggle then faToggle:Set(false) else FA_Stop() end
    end)

    ------------------------------------------------------------
    -- Unload
    ------------------------------------------------------------
    api:OnUnload(function()
        saveToken += 1 -- ausstehendes Speichern verwerfen und direkt schreiben
        api.SaveData(data)
        FA_Stop()
        if faStopBtn then faStopBtn:Destroy() end
        StopFling()
        S.God = false
        local gh = getHum()
        if gh then ApplyGodStates(gh, true) end
        if S.Spin then
            S.Spin = false
            if gh and origAutoRotate ~= nil then gh.AutoRotate = origAutoRotate end
        end
        RestoreHitboxes()
        RestoreReach()
        Circle:Destroy()
        Line:Destroy()
        Mark:Destroy()
        AimBtn:Destroy()
        Cross:Destroy()
        Overlay:Destroy()
    end)

    ------------------------------------------------------------
    -- UI
    ------------------------------------------------------------
    local tab = api:CreateTab("Combat")

    -- Helfer: Wert aus der Speicherdatei übernehmen, Änderungen speichern
    local function store(tbl) return tbl == FA and faSettings or settings end
    local function remember(tbl, key, v)
        tbl[key] = v
        store(tbl)[key] = v
        save()
    end
    local function numSlider(text, min, max, key, step, cb, tbl)
        tbl = tbl or S
        local saved = store(tbl)[key]
        if type(saved) == "number" then tbl[key] = math.clamp(saved, min, max) end
        return tab:AddSlider(text, min, max, tbl[key], function(x)
            remember(tbl, key, x)
            if cb then cb(x) end
        end, step)
    end
    local function choice(text, options, key, cb)
        local saved = settings[key]
        if type(saved) == "string" and table.find(options, saved) then S[key] = saved end
        return tab:AddDropdown(text, options, S[key], function(x)
            remember(S, key, x)
            if cb then cb(x) end
        end)
    end
    local function flag(text, key, cb)
        local saved = settings[key]
        if type(saved) == "boolean" then S[key] = saved end
        return tab:AddToggle(text, S[key], function(x)
            remember(S, key, x)
            if cb then cb(x) end
        end)
    end

    tab:AddSection("Status")
    targetLabel = tab:AddLabel("Ziel: –")

    tab:AddSection("Aimbot")
    aimToggle = tab:AddToggle("Aimbot", false, function(v)
        S.Aim = v
        if not v then aimHeld = false end
        UpdateCircle(); UpdateBtn()
    end)
    choice("Aktivierung", {HOLD, ALWAYS}, "AimMode", function()
        aimHeld = false; UpdateBtn()
    end)
    flag("Nur im Sichtfeld (On-Screen)", "OnlyInView")
    choice("Zielteil", {"Head", "UpperTorso", "Torso", "HumanoidRootPart", "Nächster Teil", "Zufällig"}, "Part")
    choice("Priorität", {PRIO_CENTER, PRIO_DIST, PRIO_HP}, "Priority")
    numSlider("FOV-Radius", 30, 800, "Fov", 5, UpdateCircle)
    flag("FOV-Kreis anzeigen", "ShowFov", UpdateCircle)
    numSlider("Smoothing (1 = Snap)", 1, 20, "Smooth", 1)
    numSlider("Prediction (s)", 0, 0.5, "Predict", 0.01)
    numSlider("Max. Distanz", 50, 3000, "MaxDist", 50)
    flag("Sticky Target (Ziel behalten)", "Sticky", function() stickyPlr = nil end)
    flag("Wall-Check", "WallCheck")

    tab:AddSection("Filter")
    flag("Team ignorieren", "TeamCheck")
    flag("Freunde ignorieren", "IgnoreFriends")
    flag("Spieler mit ForceField ignorieren", "IgnoreFF")
    local ignoreBox = tab:AddTextbox("Ignorieren (Namen)", "name1, name2", function(t)
        ApplyIgnore(t)
        data.IgnoreNames = tostring(t)
        save()
    end)
    if type(data.IgnoreNames) == "string" and data.IgnoreNames ~= "" then
        pcall(function() ignoreBox:Set(data.IgnoreNames, true) end)
    end

    tab:AddSection("Rage")
    rageToggle = tab:AddToggle("Rage-Modus", false, function(v) S.Rage = v; UpdateCircle() end)
    flag("Auto-Fire", "RageFire")
    numSlider("Schüsse pro Sekunde", 1, 30, "RageRate", 1)
    flag("Wall-Check (Rage)", "RageWall")
    tab:AddParagraph("Rage", "Snap auf das nächste Ziel, ohne FOV und ohne Smoothing.")

    tab:AddSection("Autoshoot")
    tab:AddToggle("Autoshoot (Triggerbot)", false, function(v) S.Auto = v; acquiredAt = nil end)
    numSlider("Trigger-Radius (px)", 5, 300, "AutoRadius", 5)
    numSlider("Reaktionszeit (ms)", 0, 500, "AutoDelay", 10)
    numSlider("Schussrate (pro s)", 1, 30, "AutoRate", 1)
    flag("Nur wenn Aim aktiv", "AutoNeedsAim")
    choice("Feuer-Methode", {FIRE_TOOL, FIRE_CLICK, FIRE_BOTH}, "FireMethod")
    flag("Tool automatisch ausrüsten", "AutoEquip")

    tab:AddSection("Visuals")
    flag("Ziel markieren", "Mark")
    flag("Snapline zum Ziel", "Snapline")

    tab:AddSection("Tasten (PC)", true)
    local function KeyBox(text, placeholder, dataKey, assign)
        local function apply(t)
            local ok, k = pcall(function() return Enum.KeyCode[tostring(t):upper()] end)
            assign(ok and k or nil)
        end
        local saved = data[dataKey]
        if type(saved) == "string" and saved ~= "" then apply(saved) end
        local box = tab:AddTextbox(text, placeholder, function(t)
            apply(t)
            data[dataKey] = tostring(t)
            save()
        end)
        if type(saved) == "string" and saved ~= "" then
            pcall(function() box:Set(saved, true) end)
        end
    end
    KeyBox("Aimbot-Taste", "z.B. Q", "AimKeyName", function(k) aimKey = k end)
    KeyBox("Rage-Taste", "z.B. R", "RageKeyName", function(k) rageKey = k end)

    tab:AddSection("Fling", true)
    tab:AddToggle("Walk-Fling", false, function(v)
        if v then S.Fling = true; StartFling() else StopFling() end
    end)
    numSlider("Stärke", 1000, 100000, "FlingPower", 1000)
    flag("Nur wenn Spieler in der Nähe", "FlingProx")
    numSlider("Nähe-Radius (Studs)", 5, 60, "FlingRange", 1)
    tab:AddTextbox("Animation-ID (optional)", "z.B. 133566007754001", function(t)
        S.AnimId = tostring(t or "")
        if S.Fling then PlayAnim() end
    end)

    tab:AddSection("Sonstiges")
    tab:AddToggle("Spinbot", false, function(v)
        S.Spin = v
        local hum = getHum()
        if hum then
            if v then origAutoRotate = hum.AutoRotate; hum.AutoRotate = false
            elseif origAutoRotate ~= nil then hum.AutoRotate = origAutoRotate end
        end
    end)
    numSlider("Spin-Speed (°/Frame)", 5, 90, "SpinSpeed", 1)
    tab:AddToggle("Anti-Fling (selbst)", false, function(v) S.AntiFling = v end)
    flag("Godmode (clientseitig)", "God", SetGod)
    SetGod(S.God) -- gespeicherten bzw. Standardzustand (an) sofort anwenden

    tab:AddSection("Hitbox-Erweiterung", true)
    tab:AddToggle("Hitbox Expander", false, function(v)
        S.Hitbox = v
        if v then UpdateHitboxes() else RestoreHitboxes() end
    end)
    choice("Hitbox-Teil", {"HumanoidRootPart", "Head"}, "HitPart", function()
        RestoreHitboxes()
        if S.Hitbox then UpdateHitboxes() end
    end)
    numSlider("Hitbox-Größe", 2, 40, "HitSize", 1, function()
        if S.Hitbox then UpdateHitboxes() end
    end)
    numSlider("Transparenz", 0, 1, "HitTransp", 0.05, function()
        if S.Hitbox then UpdateHitboxes() end
    end)
    tab:AddParagraph("Filter", "Team-, Freunde-, ForceField- und Namensfilter gelten auch für die Hitbox.")

    tab:AddSection("Tool-Reach", true)
    tab:AddToggle("Reach (Handle vergrößern)", false, function(v)
        S.Reach = v
        if v then UpdateReach() else RestoreReach() end
    end)
    numSlider("Reach-Größe", 5, 60, "ReachSize", 1, function()
        if S.Reach then UpdateReach() end
    end)

    tab:AddSection("HUD")
    flag("Crosshair", "Crosshair", function(v) Cross.Visible = v end)
    Cross.Visible = S.Crosshair

    tab:AddSection("Klick-Position (mouse1click)", true)
    clickLabel = tab:AddLabel(ClickLabelText())
    tab:AddButton("Klick-Position wählen", OpenPicker)
    tab:AddToggle("Gespeicherte Position nutzen", S.UseClickPos, function(v)
        S.UseClickPos = v
        StoreClick()
    end)
    tab:AddSlider("Y-Offset (px)", -80, 80, S.ClickOffY, function(v)
        S.ClickOffY = v
        StoreClick()
    end, 1)
    tab:AddButton("Test-Klick", function()
        if ClickAt() then api:Notify("Klick ausgeführt", 1.5)
        else api:Notify("Klick nicht möglich (Executor unterstützt weder VirtualInputManager noch mouse1click)", 4) end
    end)
    tab:AddButton("Position löschen", function()
        clickPos = nil
        StoreClick()
        clickLabel:Set(ClickLabelText())
        api:Notify("Klick-Position gelöscht", 2)
    end)
    tab:AddParagraph("Hinweis", "Gilt für Autoshoot und Rage, wenn die Feuer-Methode mouse1click oder Beides ist.")

    tab:AddSection("Auto-Dodge")
    flag("Auto-Dodge", "Dodge")
    choice("Ausweich-Art", {DODGE_STEP, DODGE_DASH, DODGE_JUMP}, "DodgeMode")
    numSlider("Erkennungs-Radius", 10, 100, "DodgeRange", 1)
    numSlider("Min. Projektil-Speed", 10, 300, "DodgeMinSpeed", 5)
    numSlider("Trefferradius", 2, 20, "DodgeHitRadius", 1)
    numSlider("Ausweich-Distanz/Stärke", 3, 25, "DodgeDist", 1)
    numSlider("Cooldown (s)", 0.1, 2, "DodgeCd", 0.05)
    flag("Auch Nahkampf ausweichen", "DodgeMelee")
    numSlider("Nahkampf-Reichweite", 4, 30, "DodgeMeleeRange", 1)
    dodgeLabel = tab:AddLabel("Ausweichmanöver: 0")

    tab:AddSection("Blickwinkel-Dodge (vor dem Schuss)")
    flag("Blickwinkel-Modus", "DodgeAim", function(v)
        if not v then SetAimLabel(nil) end
    end)
    numSlider("Toleranz zur Blicklinie (Studs)", 2, 15, "AimTolerance", 1)
    numSlider("Max. Gegner-Distanz", 20, 2000, "AimRange", 10)
    flag("Nur Gegner mit Tool", "AimNeedTool")
    flag("Nur bei freier Sicht (Line of Sight)", "AimLos")
    aimLabel = tab:AddLabel("Anvisiert von: –")
    tab:AddParagraph("Hinweis",
        "Der Modus läuft auch ohne den Auto-Dodge-Schalter. Ausweich-Art, Distanz und Cooldown werden geteilt. "
        .. "Stelle die Distanz größer als die Toleranz ein.")

    tab:AddSection("Full-Auto", true)
    faToggle = tab:AddToggle("Full-Auto-Modus", false, function(v)
        if v then FA_Start() else FA_Stop() end
    end)
    local stopBox = tab:AddTextbox("Stopp-Taste", "End", function(t)
        local k = ParseKey(t)
        if k then
            FA.StopKey = k
            faSettings.StopKey = k.Name
            save()
            api:Notify("Stopp-Taste: " .. k.Name, 2)
        end
    end)
    if type(faSettings.StopKey) == "string" then
        pcall(function() stopBox:Set(faSettings.StopKey, true) end)
    end
    numSlider("Flughöhe (Studs)", 20, 500, "Height", 10, nil, FA)
    numSlider("Steiggeschwindigkeit", 20, 150, "ClimbSpeed", 5, nil, FA)
    numSlider("Vorwärts-Zeit (s)", 0, 5, "ForwardTime", 0.1, nil, FA)
    numSlider("Vorwärts-Speed", 10, 150, "Speed", 5, nil, FA)
    numSlider("Seiten-Speed", 10, 120, "StrafeSpeed", 5, nil, FA)
    numSlider("Seitenwechsel (s)", 0.3, 4, "StrafeTime", 0.1, nil, FA)
    numSlider("Kamera-Neigung (°)", 0, 60, "Pitch", 1, nil, FA)
    tab:AddParagraph("Ablauf",
        "Hoch (Noclip) → kurz vorwärts → in der Luft stehen und seitlich pendeln. "
        .. "Rage + Auto-Fire + Blickwinkel-Dodge laufen automatisch.")

    -- Gespeicherte Werte, die UI-unabhängige Elemente betreffen, anwenden
    UpdateCircle()
    UpdateBtn()

    if FA.Autostart then
        task.spawn(function()
            while not (getRoot() and workspace.CurrentCamera) do task.wait(0.25) end
            task.wait(1.5)
            if not FA.Active then
                FA_Start()
                if FA.Active and faToggle then pcall(function() faToggle:Set(true) end) end
            end
        end)
    end
end

return Combat
