local Combat = {}
Combat.Name = "Combat"

function Combat.Init(Hub)
    local Players    = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UIS        = game:GetService("UserInputService")
    local Player     = Players.LocalPlayer

    local HOLD   = "Halten (RMB / Button)"
    local ALWAYS = "Immer"

    local S = {
        Aim = false, AimMode = UIS.TouchEnabled and ALWAYS or HOLD,
        Part = "Head", Fov = 150, ShowFov = true, Smooth = 4,
        TeamCheck = true, WallCheck = true, MaxDist = 500,

        Rage = false, RageFire = true, RageRate = 8, RageWall = true,

        Fling = false, FlingPower = 10000, AnimId = "",
        AntiFling = false,
    }

    local aimHeld = false
    local lastFire = 0
    local flingGen = 0
    local flingTrack = nil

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
    -- Ziel-Suche
    ------------------------------------------------------------
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude

    local function Visible(cam, part, char)
        rayParams.FilterDescendantsInstances = {getChar()}
        local origin = cam.CFrame.Position
        local hit = workspace:Raycast(origin, part.Position - origin, rayParams)
        return hit == nil or hit.Instance:IsDescendantOf(char)
    end

    -- byScreen=true: nächstes Ziel zur Bildschirmmitte (innerhalb FOV), sonst nächstes im Raum
    local function GetTarget(byScreen, wallCheck)
        local cam = workspace.CurrentCamera
        local myRoot = getRoot()
        if not cam or not myRoot then return nil end
        local vp = cam.ViewportSize
        local center = Vector2.new(vp.X / 2, vp.Y / 2)

        local best, bestScore = nil, math.huge
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= Player then
                local skip = S.TeamCheck and plr.Team ~= nil and plr.Team == Player.Team
                local char = plr.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local part = char and (char:FindFirstChild(S.Part) or char:FindFirstChild("HumanoidRootPart"))
                if not skip and hum and hum.Health > 0 and part then
                    local worldDist = (part.Position - myRoot.Position).Magnitude
                    if worldDist <= S.MaxDist then
                        local score
                        if byScreen then
                            local p, onScreen = cam:WorldToViewportPoint(part.Position)
                            if onScreen then
                                local d = (Vector2.new(p.X, p.Y) - center).Magnitude
                                if d <= S.Fov then score = d end
                            end
                        else
                            score = worldDist
                        end
                        if score and score < bestScore and (not wallCheck or Visible(cam, part, char)) then
                            best, bestScore = part, score
                        end
                    end
                end
            end
        end
        return best
    end

    ------------------------------------------------------------
    -- FOV-Kreis + Touch-Button
    ------------------------------------------------------------
    local Circle = Instance.new("Frame")
    Circle.Name = "CombatFov"
    Circle.AnchorPoint = Vector2.new(0.5, 0.5)
    Circle.Position = UDim2.fromScale(0.5, 0.5)
    Circle.BackgroundTransparency = 1
    Circle.Visible = false
    Circle.Parent = Hub.Gui
    Instance.new("UICorner", Circle).CornerRadius = UDim.new(1, 0)
    local stroke = Instance.new("UIStroke", Circle)
    stroke.Color = Color3.fromRGB(84, 200, 110)
    stroke.Thickness = 1.5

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

    Hub:Connect(UIS.InputBegan, function(i, gpe)
        if not gpe and i.UserInputType == Enum.UserInputType.MouseButton2 and S.AimMode == HOLD then
            aimHeld = true
        end
    end)
    Hub:Connect(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton2 and S.AimMode == HOLD then
            aimHeld = false
        end
    end)

    ------------------------------------------------------------
    -- Aim / Rage Loop
    ------------------------------------------------------------
    Hub:Connect(RunService.RenderStepped, function()
        local cam = workspace.CurrentCamera
        if not cam then return end

        if S.Rage then
            local target = GetTarget(false, S.RageWall)
            if target then
                cam.CFrame = CFrame.lookAt(cam.CFrame.Position, target.Position)
                if S.RageFire then
                    local now = os.clock()
                    if now - lastFire >= 1 / S.RageRate then
                        lastFire = now
                        local tool = getChar() and getChar():FindFirstChildOfClass("Tool")
                        if tool then pcall(function() tool:Activate() end) end
                    end
                end
            end
        elseif S.Aim and (S.AimMode == ALWAYS or aimHeld) then
            local target = GetTarget(true, S.WallCheck)
            if target then
                local goal = CFrame.lookAt(cam.CFrame.Position, target.Position)
                cam.CFrame = cam.CFrame:Lerp(goal, 1 / math.max(S.Smooth, 1))
            end
        end
    end)

    ------------------------------------------------------------
    -- Walk-Fling (+ optionale Animation)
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
                if root then
                    local vel = root.AssemblyLinearVelocity
                    -- Kurzer Geschwindigkeits-Spike pro Physik-Frame, danach sofort zurück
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
    -- Selbstschutz
    ------------------------------------------------------------
    Hub:Connect(RunService.Stepped, function()
        if not S.AntiFling or S.Fling then return end
        local root = getRoot()
        if not root then return end
        if root.AssemblyAngularVelocity.Magnitude > 100 or root.AssemblyLinearVelocity.Magnitude > 300 then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    end)

    Hub:OnUnload(function()
        StopFling()
        Circle:Destroy()
        AimBtn:Destroy()
    end)

    ------------------------------------------------------------
    -- UI
    ------------------------------------------------------------
    local tab = Hub:CreateTab("Combat")

    tab:AddSection("Aimbot")
    tab:AddToggle("Aimbot", false, function(v)
        S.Aim = v
        if not v then aimHeld = false end
        UpdateCircle(); UpdateBtn()
    end)
    tab:AddDropdown("Aktivierung", {HOLD, ALWAYS}, S.AimMode, function(v)
        S.AimMode = v
        aimHeld = false
        UpdateBtn()
    end)
    tab:AddDropdown("Zielteil", {"Head", "HumanoidRootPart", "UpperTorso", "Torso"}, S.Part, function(v) S.Part = v end)
    tab:AddSlider("FOV-Radius", 30, 600, S.Fov, function(v) S.Fov = v; UpdateCircle() end, 5)
    tab:AddToggle("FOV-Kreis anzeigen", true, function(v) S.ShowFov = v; UpdateCircle() end)
    tab:AddSlider("Smoothing (1 = Snap)", 1, 20, S.Smooth, function(v) S.Smooth = v end, 1)
    tab:AddSlider("Max. Distanz", 50, 2000, S.MaxDist, function(v) S.MaxDist = v end, 50)
    tab:AddToggle("Team-Check", true, function(v) S.TeamCheck = v end)
    tab:AddToggle("Wall-Check", true, function(v) S.WallCheck = v end)

    tab:AddSection("Rage")
    tab:AddToggle("Rage-Modus", false, function(v)
        S.Rage = v
        UpdateCircle()
    end)
    tab:AddToggle("Auto-Fire (Tool:Activate)", true, function(v) S.RageFire = v end)
    tab:AddSlider("Schüsse pro Sekunde", 1, 30, S.RageRate, function(v) S.RageRate = v end, 1)
    tab:AddToggle("Wall-Check (Rage)", true, function(v) S.RageWall = v end)
    tab:AddLabel("Rage zielt auf den nächsten Spieler im Raum, ohne FOV und ohne Smoothing.")

    tab:AddSection("Fling")
    tab:AddToggle("Walk-Fling", false, function(v)
        if v then
            S.Fling = true
            StartFling()
        else
            StopFling()
        end
    end)
    tab:AddSlider("Stärke", 1000, 100000, S.FlingPower, function(v) S.FlingPower = v end, 1000)
    tab:AddTextbox("Animation-ID (optional)", "z.B. 133566007754001", function(t)
        S.AnimId = tostring(t or "")
        if S.Fling then PlayAnim() end
    end)
    tab:AddLabel("Du flingst Spieler, die du berührst. Mit der Animation sieht es wie ein Emote-Fling aus.")

    tab:AddSection("Schutz")
    tab:AddToggle("Anti-Fling (selbst)", false, function(v) S.AntiFling = v end)
end

return Combat
