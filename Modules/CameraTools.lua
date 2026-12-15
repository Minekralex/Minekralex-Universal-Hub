local CameraTools = {}
CameraTools.Name = "CameraTools"

function CameraTools.Init(Hub)
    local Players    = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UIS        = game:GetService("UserInputService")
    local Lighting   = game:GetService("Lighting")
    local Stats      = game:GetService("Stats")
    local Player     = Players.LocalPlayer
    local Mouse      = Player:GetMouse()

    local MODE_TAP   = "Tippen (Touch)"
    local MODE_CLICK = "Ctrl + Klick (PC)"

    local function getChar() return Player.Character end
    local function getHum()
        local c = getChar()
        return c and c:FindFirstChildOfClass("Humanoid")
    end
    local function getRoot()
        local c = getChar()
        return c and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart)
    end

    ------------------------------------------------------------
    -- FOV + Zoom
    ------------------------------------------------------------
    local fovOn, fovValue, fovOriginal = false, 70, nil
    local zoomOrig = nil

    ------------------------------------------------------------
    -- Freecam
    ------------------------------------------------------------
    local fc = {
        On = false, Speed = 50, Yaw = 0, Pitch = 0, Pos = Vector3.zero,
        Up = false, Down = false, RootAnchored = nil, RMB = false,
    }

    local Hud = Instance.new("Frame")
    Hud.Name = "CameraToolsHud"
    Hud.BackgroundTransparency = 1
    Hud.AnchorPoint = Vector2.new(1, 0.5)
    Hud.Position = UDim2.new(1, -20, 0.5, 0)
    Hud.Size = UDim2.fromOffset(60, 124)
    Hud.Visible = false
    Hud.Parent = Hub.Gui

    local function HudBtn(text, y, flag)
        local b = Instance.new("TextButton")
        b.Text = text
        b.Font = Enum.Font.GothamBold
        b.TextSize = 22
        b.TextColor3 = Color3.new(1, 1, 1)
        b.BackgroundColor3 = Color3.fromRGB(40, 42, 56)
        b.BackgroundTransparency = 0.2
        b.Size = UDim2.fromOffset(60, 60)
        b.Position = UDim2.fromOffset(0, y)
        b.AutoButtonColor = false
        b.BorderSizePixel = 0
        b.Parent = Hud
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 30)
        Hub:Connect(b.InputBegan, function(i)
            if i.UserInputType == Enum.UserInputType.Touch
            or i.UserInputType == Enum.UserInputType.MouseButton1 then
                flag(true)
                b.BackgroundColor3 = Color3.fromRGB(84, 200, 110)
            end
        end)
        Hub:Connect(b.InputEnded, function(i)
            if i.UserInputType == Enum.UserInputType.Touch
            or i.UserInputType == Enum.UserInputType.MouseButton1 then
                flag(false)
                b.BackgroundColor3 = Color3.fromRGB(40, 42, 56)
            end
        end)
    end
    HudBtn("▲", 0,  function(v) fc.Up = v end)
    HudBtn("▼", 64, function(v) fc.Down = v end)

    local function StopFreecam()
        if not fc.On then return end
        fc.On = false
        fc.Up, fc.Down, fc.RMB = false, false, false
        Hud.Visible = false
        UIS.MouseBehavior = Enum.MouseBehavior.Default
        local cam = workspace.CurrentCamera
        local hum = getHum()
        local root = getRoot()
        if root and fc.RootAnchored ~= nil then root.Anchored = fc.RootAnchored end
        fc.RootAnchored = nil
        if cam then
            cam.CameraType = Enum.CameraType.Custom
            if hum then cam.CameraSubject = hum end
        end
    end

    local function StartFreecam()
        local cam, root = workspace.CurrentCamera, getRoot()
        if not cam then return false end
        local rx, ry = cam.CFrame:ToOrientation()
        fc.Pitch, fc.Yaw, fc.Pos = rx, ry, cam.CFrame.Position
        if root then
            fc.RootAnchored = root.Anchored
            root.Anchored = true -- Charakter bleibt stehen
        end
        cam.CameraType = Enum.CameraType.Scriptable
        fc.On = true
        Hud.Visible = UIS.TouchEnabled
        return true
    end

    Hub:Connect(UIS.InputBegan, function(i, gpe)
        if i.UserInputType == Enum.UserInputType.MouseButton2 and fc.On then
            fc.RMB = true
            UIS.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
        end
    end)
    Hub:Connect(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton2 and fc.RMB then
            fc.RMB = false
            UIS.MouseBehavior = Enum.MouseBehavior.Default
        end
    end)
    Hub:Connect(UIS.InputChanged, function(i, gpe)
        if not fc.On then return end
        local sens
        if i.UserInputType == Enum.UserInputType.MouseMovement and fc.RMB then
            sens = 0.003
        elseif i.UserInputType == Enum.UserInputType.Touch and not gpe then
            sens = 0.004
        end
        if sens then
            fc.Yaw   = fc.Yaw - i.Delta.X * sens
            fc.Pitch = math.clamp(fc.Pitch - i.Delta.Y * sens, -1.5, 1.5)
        end
    end)

    ------------------------------------------------------------
    -- Click-Teleport
    ------------------------------------------------------------
    local ctpOn, ctpMode = false, UIS.TouchEnabled and MODE_TAP or MODE_CLICK
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude

    local function TeleportTo(pos)
        local root = getRoot()
        if not root then return end
        root.CFrame = CFrame.new(pos + Vector3.new(0, 3.5, 0))
    end

    Hub:Connect(UIS.InputBegan, function(i, gpe)
        if gpe or not ctpOn or ctpMode ~= MODE_CLICK then return end
        if i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        if not (UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)) then return end
        local cam = workspace.CurrentCamera
        rayParams.FilterDescendantsInstances = {getChar()}
        local ray = cam:ScreenPointToRay(Mouse.X, Mouse.Y)
        local hit = workspace:Raycast(ray.Origin, ray.Direction * 5000, rayParams)
        if hit then TeleportTo(hit.Position) end
    end)

    Hub:Connect(UIS.TouchTapInWorld, function(pos, processed)
        if processed or not ctpOn or ctpMode ~= MODE_TAP then return end
        local cam = workspace.CurrentCamera
        rayParams.FilterDescendantsInstances = {getChar()}
        local ray = cam:ScreenPointToRay(pos.X, pos.Y)
        local hit = workspace:Raycast(ray.Origin, ray.Direction * 5000, rayParams)
        if hit then TeleportTo(hit.Position) end
    end)

    ------------------------------------------------------------
    -- FPS-Boost
    ------------------------------------------------------------
    local boostBackup = nil

    local function SetBoost(on)
        if on then
            boostBackup = {
                Shadows = Lighting.GlobalShadows,
                Effects = {},
            }
            Lighting.GlobalShadows = false
            for _, d in ipairs(workspace:GetDescendants()) do
                if (d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Smoke")
                    or d:IsA("Fire") or d:IsA("Sparkles")) and d.Enabled then
                    d.Enabled = false
                    table.insert(boostBackup.Effects, d)
                end
            end
            Hub:Notify("FPS-Boost: " .. #boostBackup.Effects .. " Effekte aus", 2)
        elseif boostBackup then
            Lighting.GlobalShadows = boostBackup.Shadows
            for _, d in ipairs(boostBackup.Effects) do
                if d.Parent then d.Enabled = true end
            end
            boostBackup = nil
        end
    end

    ------------------------------------------------------------
    -- Heartbeat / RenderStepped
    ------------------------------------------------------------
    local fpsLabel
    local fpsAcc, frames = 0, 0

    Hub:Connect(RunService.RenderStepped, function(dt)
        local cam = workspace.CurrentCamera
        if not cam then return end

        if fovOn then cam.FieldOfView = fovValue end

        if fc.On then
            local hum = getHum()
            local md = hum and hum.MoveDirection or Vector3.zero
            local vert = 0
            if not UIS:GetFocusedTextBox() then
                if UIS:IsKeyDown(Enum.KeyCode.Space) or UIS:IsKeyDown(Enum.KeyCode.E) then vert += 1 end
                if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.Q) then vert -= 1 end
            end
            if fc.Up then vert += 1 end
            if fc.Down then vert -= 1 end
            vert = math.clamp(vert, -1, 1)

            fc.Pos += (md + Vector3.new(0, vert, 0)) * fc.Speed * dt
            cam.CameraType = Enum.CameraType.Scriptable
            cam.CFrame = CFrame.new(fc.Pos)
                * CFrame.Angles(0, fc.Yaw, 0) * CFrame.Angles(fc.Pitch, 0, 0)
        end

        -- FPS / Ping
        frames += 1
        fpsAcc += dt
        if fpsAcc >= 0.5 then
            local ping = "?"
            pcall(function()
                ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
            end)
            if fpsLabel then
                fpsLabel:Set(("FPS: %d   |   Ping: %s ms"):format(math.floor(frames / fpsAcc + 0.5), tostring(ping)))
            end
            fpsAcc, frames = 0, 0
        end
    end)

    -- Nach Respawn Freecam sauber beenden
    Hub:Connect(Player.CharacterAdded, function()
        fc.RootAnchored = nil
        StopFreecam()
    end)

    ------------------------------------------------------------
    -- Unload
    ------------------------------------------------------------
    Hub:OnUnload(function()
        StopFreecam()
        SetBoost(false)
        local cam = workspace.CurrentCamera
        if fovOriginal and cam then cam.FieldOfView = fovOriginal end
        if zoomOrig then Player.CameraMaxZoomDistance = zoomOrig end
        Hud:Destroy()
    end)

    ------------------------------------------------------------
    -- UI
    ------------------------------------------------------------
    local tab = Hub:CreateTab("Camera")

    tab:AddSection("Info")
    fpsLabel = tab:AddLabel("FPS: –   |   Ping: –")

    tab:AddSection("Kamera")
    tab:AddToggle("FOV überschreiben", false, function(v)
        local cam = workspace.CurrentCamera
        if v then
            fovOriginal = fovOriginal or (cam and cam.FieldOfView) or 70
        elseif cam and fovOriginal then
            cam.FieldOfView = fovOriginal
        end
        fovOn = v
    end)
    tab:AddSlider("FOV", 30, 120, 70, function(v) fovValue = v end, 1)
    tab:AddToggle("Zoom-Limit aufheben", false, function(v)
        if v then
            zoomOrig = zoomOrig or Player.CameraMaxZoomDistance
            Player.CameraMaxZoomDistance = 10000
        elseif zoomOrig then
            Player.CameraMaxZoomDistance = zoomOrig
        end
    end)

    tab:AddSection("Freecam")
    tab:AddToggle("Freecam", false, function(v)
        if v then
            if not StartFreecam() then Hub:Notify("Kamera nicht gefunden", 2) end
        else
            StopFreecam()
        end
    end)
    tab:AddSlider("Freecam-Speed", 5, 300, 50, function(v) fc.Speed = v end, 5)
    tab:AddLabel("PC: WASD, Space/E hoch, Ctrl/Q runter, Rechtsklick halten = umsehen. Mobile: Stick, ▲▼, Wischen. Der Charakter bleibt stehen.")

    tab:AddSection("Click-Teleport")
    tab:AddToggle("Aktiv", false, function(v)
        ctpOn = v
        if v then
            Hub:Notify(ctpMode == MODE_TAP and "Tippe in die Welt zum Teleportieren"
                or "Ctrl + Klick zum Teleportieren", 3)
        end
    end)
    tab:AddDropdown("Eingabe", {MODE_TAP, MODE_CLICK}, ctpMode, function(v) ctpMode = v end)

    tab:AddSection("Performance")
    tab:AddToggle("FPS-Boost (Schatten & Effekte aus)", false, SetBoost)
end

return CameraTools
