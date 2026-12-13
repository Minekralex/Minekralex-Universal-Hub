local Grab = {}
Grab.Name = "Grab"

function Grab.Init(Hub)
    local Players    = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Player     = Players.LocalPlayer
    local Mouse      = Player:GetMouse()

    -- Einstellungen (werden über die UI verändert)
    local S = {
        Enabled     = false,
        Jitter      = true,
        Strength    = 1,
        MaxDistance = 500,
        ShowOwned   = true,
    }

    local Tool, Handle
    local Current, A0, A1, AL, AO

    local Outline = Instance.new("SelectionBox")
    Outline.Color3 = Color3.new(0, 1, 0)
    Outline.LineThickness = 0.01
    Outline.Parent = workspace.Terrain

    ------------------------------------------------------------
    -- Logik
    ------------------------------------------------------------
    local function Release(throw)
        if Current then
            pcall(function()
                Current.CanCollide = true
                if throw and Handle and Handle.Parent then
                    Current.AssemblyLinearVelocity  = Handle.AssemblyLinearVelocity
                    Current.AssemblyAngularVelocity = Handle.AssemblyAngularVelocity
                end
            end)
        end
        for _, o in ipairs({A0, A1, AL, AO}) do
            if o then pcall(function() o:Destroy() end) end
        end
        A0, A1, AL, AO, Current = nil, nil, nil, nil, nil
        Outline.Adornee = nil
    end

    local function Align(target)
        A0 = Instance.new("Attachment", target)
        A1 = Instance.new("Attachment", Handle)

        AL = Instance.new("AlignPosition", target)
        AL.Attachment0 = A0
        AL.Attachment1 = A1
        AL.Responsiveness = math.huge
        AL.MaxForce = math.huge
        AL.MaxVelocity = math.huge

        AO = Instance.new("AlignOrientation", target)
        AO.Attachment0 = A0
        AO.Attachment1 = A1
        AO.Responsiveness = math.huge
        AO.MaxTorque = math.huge
        AO.MaxAngularVelocity = math.huge

        Current = target
        target.CanCollide = false
    end

    local function IsHolding()
        return Tool and Tool.Parent == Player.Character
    end

    local function DoGrab()
        if not S.Enabled or not IsHolding() then return end
        Release(false)

        local target = Mouse.Target
        if not target or target.Anchored then return end
        if target:FindFirstChildOfClass("WeldConstraint") then return end
        if target:IsDescendantOf(Player.Character) then return end

        local root = Player.Character:FindFirstChild("HumanoidRootPart")
        if root and (target.Position - root.Position).Magnitude > S.MaxDistance then
            return
        end
        Align(target)
    end

    local function DoDrop()
        if IsHolding() then Release(true) end
    end

    local function DestroyTool()
        Release(false)
        if Tool then Tool:Destroy() end
        Tool, Handle = nil, nil
    end

    local function CreateTool()
        DestroyTool()
        local backpack = Player:FindFirstChildOfClass("Backpack")
        if not backpack then return end

        Tool = Instance.new("Tool")
        Tool.Name = "Grab"
        Tool.CanBeDropped = false

        Handle = Instance.new("Part")
        Handle.Name = "Handle"
        Handle.Size = Vector3.zero
        Handle.CanCollide = false
        Handle.Transparency = 1
        Handle.Parent = Tool

        Tool.Unequipped:Connect(function() Release(true) end)
        Tool.Parent = backpack
    end

    -- Aufräumen beim Unload (Tool, Constraints, SelectionBox)
    Hub:OnUnload(function()
        DestroyTool()
        Outline:Destroy()
    end)

    ------------------------------------------------------------
    -- Verbindungen (werden beim Unload automatisch getrennt)
    ------------------------------------------------------------
    Hub:Connect(Mouse.Button1Down, DoGrab)
    Hub:Connect(Mouse.Button1Up, DoDrop)

    Hub:Connect(RunService.Heartbeat, function()
        if Current and Current.Parent then
            if S.ShowOwned and Current.ReceiveAge == 0 then
                Outline.Adornee = Current
            else
                Outline.Adornee = nil
            end
            if S.Jitter and Current.ReceiveAge == 0 then
                local t = os.clock() * 15
                local s = math.pi * math.sin(t)
                local r = math.pi / 6 * math.sin(t)
                Current.AssemblyLinearVelocity =
                    Vector3.new(-25.1 + s, 25.1 + s, 25.1 + s) * S.Strength
                Current.AssemblyAngularVelocity =
                    Vector3.new(r, r, r) * S.Strength
            end
        else
            Outline.Adornee = nil
        end
    end)

    -- Nach Respawn Tool neu erstellen
    Hub:Connect(Player.CharacterAdded, function()
        if S.Enabled then
            task.wait(0.5)
            CreateTool()
        end
    end)

    ------------------------------------------------------------
    -- UI
    ------------------------------------------------------------
    local tab = Hub:CreateTab("Grab")

    tab:AddSection("Tool")
    tab:AddToggle("Grab-Tool aktiv", false, function(state)
        S.Enabled = state
        if state then
            CreateTool()
            Hub:Notify("Grab-Tool im Inventar – ausrüsten & klicken")
        else
            DestroyTool()
        end
    end)
    tab:AddButton("Tool neu erstellen", function()
        if S.Enabled then CreateTool() else Hub:Notify("Erst 'Grab-Tool aktiv' einschalten") end
    end)
    tab:AddButton("Loslassen", function() Release(true) end)

    tab:AddSection("Einstellungen")
    tab:AddSlider("Max. Distanz", 10, 1000, 500, function(v) S.MaxDistance = v end, 10)
    tab:AddToggle("Besitz-Anzeige (grün)", true, function(v) S.ShowOwned = v end)
    tab:AddToggle("Velocity-Jitter", true, function(v) S.Jitter = v end)
    tab:AddSlider("Jitter-Stärke", 0, 5, 1, function(v) S.Strength = v end, 0.1)

    tab:AddSection("Info")
    tab:AddLabel("Linksklick halten = greifen, loslassen = werfen. Funktioniert nur bei ungeankerten Parts.")
end

function Grab.Unload()
    -- Aufräumen läuft über Hub:OnUnload in Init
end

return Grab
