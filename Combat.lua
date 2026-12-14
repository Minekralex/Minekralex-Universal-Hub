local Combat = {}
Combat.Name = "Combat"

function Combat.Init(Hub)
    local Players    = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UIS        = game:GetService("UserInputService")
    local Player     = Players.LocalPlayer
    local HttpService = game:GetService("HttpService")

    local HOLD, ALWAYS = "Halten (RMB / Button)", "Immer"
    local PRIO_CENTER, PRIO_DIST, PRIO_HP = "Nächste zur Mitte", "Nächste Distanz", "Niedrigste HP"
    local FIRE_TOOL, FIRE_CLICK, FIRE_BOTH = "Tool:Activate", "mouse1click", "Beides"
    local PART_LIST = {"Head", "UpperTorso", "Torso", "HumanoidRootPart", "LowerTorso"}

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
        AutoNeedsAim = false, FireMethod = FIRE_TOOL, AutoEquip = false,

        -- Visuals
        Mark = true, Snapline = false,

        -- Fling
        Fling = false, FlingPower = 10000, AnimId = "",
        FlingProx = false, FlingRange = 15,

        -- Sonstiges
        Spin = false, SpinSpeed = 30, AntiFling = false,

        -- Hitbox / Reach / Crosshair
        Hitbox = false, HitSize = 10, HitPart = "HumanoidRootPart", HitTransp = 0.7,
        Reach = false, ReachSize = 15,
        Crosshair = false,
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
    -- Klick-Position (einmal wählen, wird gespeichert)
    ------------------------------------------------------------
    local SAVE_DIR   = "MinekralexHub"
    local CLICK_FILE = SAVE_DIR .. "/combat_clickpos.json"
    local clickPos   = nil -- {x, y} als Anteil der Bildschirmgröße (0..1)
    local clickLabel
    S.UseClickPos, S.ClickOffY = true, 0

    local function hasFS()
        return type(writefile) == "function" and type(readfile) == "function"
            and type(isfile) == "function"
    end

    local function SaveClickPos()
        if not hasFS() then return end
        pcall(function()
            if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder(SAVE_DIR) then
                makefolder(SAVE_DIR)
            end
            writefile(CLICK_FILE, HttpService:JSONEncode({
                x = clickPos and clickPos.x, y = clickPos and clickPos.y,
                use = S.UseClickPos, oy = S.ClickOffY,
            }))
        end)
    end

    local function LoadClickPos()
        if not hasFS() then return end
        local ok, data = pcall(function()
            if isfile(CLICK_FILE) then return HttpService:JSONDecode(readfile(CLICK_FILE)) end
        end)
        if ok and type(data) == "table" then
            if tonumber(data.x) and tonumber(data.y) then
                clickPos = {x = tonumber(data.x), y = tonumber(data.y)}
            end
            if data.use ~= nil then S.UseClickPos = data.use and true or false end
            if tonumber(data.oy) then S.ClickOffY = tonumber(data.oy) end
        end
    end
    LoadClickPos()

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
    Overlay.Parent = Hub.Gui

    local Marker = Instance.new("Frame")
    Marker.AnchorPoint = Vector2.new(0.5, 0.5)
    Marker.Size = UDim2.fromOffset(56, 56)
    Marker.BackgroundTransparency = 1
    Marker.ZIndex = 501
    Marker.Parent = Overlay
    Instance.new("UICorner", Marker).CornerRadius = UDim.new(1, 0)
    local ms = Instance.new("UIStroke", Marker)
    ms.Color = Color3.fromRGB(84, 200, 110)
    ms.Thickness = 2.5
    for _, sz in ipairs({UDim2.new(1, 0, 0, 2), UDim2.new(0, 2, 1, 0)}) do
        local bar = Instance.new("Frame")
        bar.AnchorPoint = Vector2.new(0.5, 0.5)
        bar.Position = UDim2.fromScale(0.5, 0.5)
        bar.Size = sz
        bar.BackgroundColor3 = Color3.fromRGB(84, 200, 110)
        bar.BorderSizePixel = 0
        bar.ZIndex = 502
        bar.Parent = Marker
    end

    local PickBar = Instance.new("Frame")
    PickBar.AnchorPoint = Vector2.new(0.5, 0)
    PickBar.Position = UDim2.new(0.5, 0, 0, 12)
    PickBar.Size = UDim2.fromOffset(320, 78)
    PickBar.BackgroundColor3 = Color3.fromRGB(28, 30, 40)
    PickBar.BorderSizePixel = 0
    PickBar.ZIndex = 510
    PickBar.Parent = Overlay
    Instance.new("UICorner", PickBar).CornerRadius = UDim.new(0, 8)

    local PickLbl = Instance.new("TextLabel")
    PickLbl.BackgroundTransparency = 1
    PickLbl.Font = Enum.Font.GothamMedium
    PickLbl.TextSize = 13
    PickLbl.TextColor3 = Color3.fromRGB(235, 237, 245)
    PickLbl.Text = "Tippe oder ziehe auf die Klick-Stelle"
    PickLbl.Size = UDim2.new(1, -16, 0, 30)
    PickLbl.Position = UDim2.fromOffset(8, 4)
    PickLbl.ZIndex = 511
    PickLbl.Parent = PickBar

    local function PickBtn(text, x, color)
        local b = Instance.new("TextButton")
        b.Text = text
        b.Font = Enum.Font.GothamBold
        b.TextSize = 14
        b.TextColor3 = Color3.new(1, 1, 1)
        b.BackgroundColor3 = color
        b.Size = UDim2.fromOffset(144, 32)
        b.Position = UDim2.fromOffset(x, 38)
        b.BorderSizePixel = 0
        b.ZIndex = 511
        b.Parent = PickBar
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        return b
    end
    local OkBtn     = PickBtn("✓ Speichern", 10, Color3.fromRGB(60, 150, 85))
    local CancelBtn = PickBtn("✕ Abbrechen", 166, Color3.fromRGB(190, 70, 70))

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

    Hub:Connect(Overlay.InputBegan, function(i)
        if not picking then return end
        if i.UserInputType == Enum.UserInputType.Touch
        or i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            SetMarker(i.Position.X, i.Position.Y)
        end
    end)
    Hub:Connect(UIS.InputChanged, function(i)
        if picking and dragging and (i.UserInputType == Enum.UserInputType.Touch
        or i.UserInputType == Enum.UserInputType.MouseMovement) then
            SetMarker(i.Position.X, i.Position.Y)
        end
    end)
    Hub:Connect(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.Touch
        or i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)

    Hub:Connect(OkBtn.Activated, function()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
        clickPos = {x = pickX / vp.X, y = pickY / vp.Y}
        SaveClickPos()
        ClosePicker()
        if clickLabel then clickLabel:Set(ClickLabelText()) end
        Hub:Notify(hasFS() and "Klick-Position gespeichert" or "Klick-Position gesetzt (Executor kann nicht speichern)", 3)
    end)
    Hub:Connect(CancelBtn.Activated, ClosePicker)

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
    Circle.Parent = Hub.Gui
    Instance.new("UICorner", Circle).CornerRadius = UDim.new(1, 0)
    local cs = Instance.new("UIStroke", Circle)
    cs.Color = Color3.fromRGB(84, 200, 110)
    cs.Thickness = 1.5

    local Line = Instance.new("Frame")
    Line.AnchorPoint = Vector2.new(0.5, 0.5)
    Line.BackgroundColor3 = Color3.fromRGB(255, 80, 80)
    Line.BorderSizePixel = 0
    Line.Visible = false
    Line.Parent = Hub.Gui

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
    AimBtn.TextColor3 = Color3.new(1, 1, 1)
    AimBtn.BackgroundColor3 = Color3.fromRGB(40, 42, 56)
    AimBtn.BackgroundTransparency = 0.2
    AimBtn.AnchorPoint = Vector2.new(1, 0.5)
    AimBtn.Position = UDim2.new(1, -170, 0.5, 0)
    AimBtn.Size = UDim2.fromOffset(60, 60)
    AimBtn.BorderSizePixel = 0
    AimBtn.Visible = false
    AimBtn.Parent = Hub.Gui
    Instance.new("UICorner", AimBtn).CornerRadius = UDim.new(0, 30)

    local function UpdateBtn()
        AimBtn.Visible = S.Aim and S.AimMode == HOLD and UIS.TouchEnabled
    end
    Hub:Connect(AimBtn.Activated, function()
        aimHeld = not aimHeld
        AimBtn.BackgroundColor3 = aimHeld and Color3.fromRGB(84, 200, 110) or Color3.fromRGB(40, 42, 56)
    end)

    local aimKey, rageKey
    Hub:Connect(UIS.InputBegan, function(i, gpe)
        if gpe then return end
        if i.UserInputType == Enum.UserInputType.MouseButton2 and S.AimMode == HOLD then
            aimHeld = true
        end
        if i.UserInputType == Enum.UserInputType.Keyboard and not UIS:GetFocusedTextBox() then
            if aimKey and i.KeyCode == aimKey and aimToggle then aimToggle:Set(not aimToggle:Get()) end
            if rageKey and i.KeyCode == rageKey and rageToggle then rageToggle:Set(not rageToggle:Get()) end
        end
    end)
    Hub:Connect(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton2 and S.AimMode == HOLD then
            aimHeld = false
        end
    end)

    ------------------------------------------------------------
    -- Haupt-Loop
    ------------------------------------------------------------
    Hub:Connect(RunService.RenderStepped, function(dt)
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
    Hub:Connect(RunService.Heartbeat, function()
        if S.Spin then
            local root = getRoot()
            if root then root.CFrame = root.CFrame * CFrame.Angles(0, math.rad(S.SpinSpeed), 0) end
        end
    end)

    Hub:Connect(RunService.Stepped, function()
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

    Hub:Connect(Player.CharacterAdded, function()
        if S.Fling then
            task.wait(0.8)
            if S.Fling then PlayAnim() end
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
    Hub:Connect(RunService.Heartbeat, function(dt)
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
    Cross.Parent = Hub.Gui
    for _, sz in ipairs({UDim2.new(1, 0, 0, 2), UDim2.new(0, 2, 1, 0)}) do
        local bar = Instance.new("Frame")
        bar.AnchorPoint = Vector2.new(0.5, 0.5)
        bar.Position = UDim2.fromScale(0.5, 0.5)
        bar.Size = sz
        bar.BackgroundColor3 = Color3.fromRGB(84, 200, 110)
        bar.BorderSizePixel = 0
        bar.Parent = Cross
    end

    Hub:OnUnload(function()
        StopFling()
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
    local tab = Hub:CreateTab("Combat")

    tab:AddSection("Status")
    targetLabel = tab:AddLabel("Ziel: –")

    tab:AddSection("Aimbot")
    aimToggle = tab:AddToggle("Aimbot", false, function(v)
        S.Aim = v
        if not v then aimHeld = false end
        UpdateCircle(); UpdateBtn()
    end)
    tab:AddDropdown("Aktivierung", {HOLD, ALWAYS}, S.AimMode, function(v)
        S.AimMode = v; aimHeld = false; UpdateBtn()
    end)
    tab:AddToggle("Nur im Sichtfeld (On-Screen)", true, function(v) S.OnlyInView = v end)
    tab:AddDropdown("Zielteil", {"Head", "UpperTorso", "Torso", "HumanoidRootPart", "Nächster Teil", "Zufällig"},
        S.Part, function(v) S.Part = v end)
    tab:AddDropdown("Priorität", {PRIO_CENTER, PRIO_DIST, PRIO_HP}, S.Priority, function(v) S.Priority = v end)
    tab:AddSlider("FOV-Radius", 30, 800, S.Fov, function(v) S.Fov = v; UpdateCircle() end, 5)
    tab:AddToggle("FOV-Kreis anzeigen", true, function(v) S.ShowFov = v; UpdateCircle() end)
    tab:AddSlider("Smoothing (1 = Snap)", 1, 20, S.Smooth, function(v) S.Smooth = v end, 1)
    tab:AddSlider("Prediction (s)", 0, 0.5, S.Predict, function(v) S.Predict = v end, 0.01)
    tab:AddSlider("Max. Distanz", 50, 3000, S.MaxDist, function(v) S.MaxDist = v end, 50)
    tab:AddToggle("Sticky Target (Ziel behalten)", false, function(v) S.Sticky = v; stickyPlr = nil end)
    tab:AddToggle("Wall-Check", true, function(v) S.WallCheck = v end)

    tab:AddSection("Filter")
    tab:AddToggle("Team ignorieren", true, function(v) S.TeamCheck = v end)
    tab:AddToggle("Freunde ignorieren", false, function(v) S.IgnoreFriends = v end)
    tab:AddToggle("Spieler mit ForceField ignorieren", true, function(v) S.IgnoreFF = v end)
    tab:AddTextbox("Ignorieren (Namen)", "name1, name2", function(t)
        ignoreSet = {}
        for w in tostring(t):gmatch("[^,%s]+") do ignoreSet[w:lower()] = true end
    end)

    tab:AddSection("Rage")
    rageToggle = tab:AddToggle("Rage-Modus", false, function(v) S.Rage = v; UpdateCircle() end)
    tab:AddToggle("Auto-Fire", true, function(v) S.RageFire = v end)
    tab:AddSlider("Schüsse pro Sekunde", 1, 30, S.RageRate, function(v) S.RageRate = v end, 1)
    tab:AddToggle("Wall-Check (Rage)", true, function(v) S.RageWall = v end)
    tab:AddLabel("Rage: Snap auf das nächste Ziel, ohne FOV und ohne Smoothing.")

    tab:AddSection("Autoshoot")
    tab:AddToggle("Autoshoot (Triggerbot)", false, function(v) S.Auto = v; acquiredAt = nil end)
    tab:AddSlider("Trigger-Radius (px)", 5, 300, S.AutoRadius, function(v) S.AutoRadius = v end, 5)
    tab:AddSlider("Reaktionszeit (ms)", 0, 500, S.AutoDelay, function(v) S.AutoDelay = v end, 10)
    tab:AddSlider("Schussrate (pro s)", 1, 30, S.AutoRate, function(v) S.AutoRate = v end, 1)
    tab:AddToggle("Nur wenn Aim aktiv", false, function(v) S.AutoNeedsAim = v end)
    tab:AddDropdown("Feuer-Methode", {FIRE_TOOL, FIRE_CLICK, FIRE_BOTH}, S.FireMethod, function(v) S.FireMethod = v end)
    tab:AddToggle("Tool automatisch ausrüsten", false, function(v) S.AutoEquip = v end)

    tab:AddSection("Visuals")
    tab:AddToggle("Ziel markieren", true, function(v) S.Mark = v end)
    tab:AddToggle("Snapline zum Ziel", false, function(v) S.Snapline = v end)

    tab:AddSection("Tasten (PC)")
    tab:AddTextbox("Aimbot-Taste", "z.B. Q", function(t)
        local ok, k = pcall(function() return Enum.KeyCode[tostring(t):upper()] end)
        aimKey = ok and k or nil
    end)
    tab:AddTextbox("Rage-Taste", "z.B. R", function(t)
        local ok, k = pcall(function() return Enum.KeyCode[tostring(t):upper()] end)
        rageKey = ok and k or nil
    end)

    tab:AddSection("Fling")
    tab:AddToggle("Walk-Fling", false, function(v)
        if v then S.Fling = true; StartFling() else StopFling() end
    end)
    tab:AddSlider("Stärke", 1000, 100000, S.FlingPower, function(v) S.FlingPower = v end, 1000)
    tab:AddToggle("Nur wenn Spieler in der Nähe", false, function(v) S.FlingProx = v end)
    tab:AddSlider("Nähe-Radius (Studs)", 5, 60, S.FlingRange, function(v) S.FlingRange = v end, 1)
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
    tab:AddSlider("Spin-Speed (°/Frame)", 5, 90, S.SpinSpeed, function(v) S.SpinSpeed = v end, 1)
    tab:AddToggle("Anti-Fling (selbst)", false, function(v) S.AntiFling = v end)

    tab:AddSection("Hitbox-Erweiterung")
    tab:AddToggle("Hitbox Expander", false, function(v)
        S.Hitbox = v
        if v then UpdateHitboxes() else RestoreHitboxes() end
    end)
    tab:AddDropdown("Hitbox-Teil", {"HumanoidRootPart", "Head"}, S.HitPart, function(v)
        RestoreHitboxes()
        S.HitPart = v
        if S.Hitbox then UpdateHitboxes() end
    end)
    tab:AddSlider("Hitbox-Größe", 2, 40, S.HitSize, function(v)
        S.HitSize = v
        if S.Hitbox then UpdateHitboxes() end
    end, 1)
    tab:AddSlider("Transparenz", 0, 1, S.HitTransp, function(v)
        S.HitTransp = v
        if S.Hitbox then UpdateHitboxes() end
    end, 0.05)
    tab:AddLabel("Team-, Freunde-, ForceField- und Namensfilter gelten auch für die Hitbox.")

    tab:AddSection("Tool-Reach")
    tab:AddToggle("Reach (Handle vergrößern)", false, function(v)
        S.Reach = v
        if v then UpdateReach() else RestoreReach() end
    end)
    tab:AddSlider("Reach-Größe", 5, 60, S.ReachSize, function(v)
        S.ReachSize = v
        if S.Reach then UpdateReach() end
    end, 1)

    tab:AddSection("HUD")
    tab:AddToggle("Crosshair", false, function(v)
        S.Crosshair = v
        Cross.Visible = v
    end)

    tab:AddSection("Klick-Position (mouse1click)")
    clickLabel = tab:AddLabel(ClickLabelText())
    tab:AddButton("Klick-Position wählen", OpenPicker)
    tab:AddToggle("Gespeicherte Position nutzen", S.UseClickPos, function(v)
        S.UseClickPos = v
        SaveClickPos()
    end)
    tab:AddSlider("Y-Offset (px)", -80, 80, S.ClickOffY, function(v)
        S.ClickOffY = v
        SaveClickPos()
    end, 1)
    tab:AddButton("Test-Klick", function()
        if ClickAt() then Hub:Notify("Klick ausgeführt", 1.5)
        else Hub:Notify("Klick nicht möglich (Executor unterstützt weder VirtualInputManager noch mouse1click)", 4) end
    end)
    tab:AddButton("Position löschen", function()
        clickPos = nil
        SaveClickPos()
        clickLabel:Set(ClickLabelText())
        Hub:Notify("Klick-Position gelöscht", 2)
    end)
    tab:AddLabel("Gilt für Autoshoot und Rage, wenn die Feuer-Methode mouse1click oder Beides ist.")
end

return Combat
