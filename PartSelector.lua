--[[
    Part Selector – Addon für MinekralexHubUi
    Basiert auf "obby ruiner v1" von hellohellohell012321
    (Copyright (C) 2025, GNU GPL v3 – https://hellohellohell0.com/LICENSE)
    Unterschied zur Model-Version: Es wird genau EIN Part ausgewählt und gefeuert.
]]

local PartSelector = {}
PartSelector.Name = "PartSelector"

function PartSelector.Init(Hub)
    local Players    = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UIS        = game:GetService("UserInputService")
    local Player     = Players.LocalPlayer
    local Mouse      = Player:GetMouse()

    local MODE_TAP   = "Tippen (Touch)"
    local MODE_CLICK = "Doppelklick (PC)"

    local S = {
        Enabled     = false,
        Mode        = UIS.TouchEnabled and MODE_TAP or MODE_CLICK,
        Loop        = false,
        Interval    = 1,
        ShowHud     = true,
        DoubleClick = 0.5,
    }

    local Selected = nil -- einzelner BasePart
    local lastClick, loopAcc = 0, 0
    local UpdateHud, SetLoop, selLabel, loopToggle

    local Outline = Instance.new("SelectionBox")
    Outline.Color3 = Color3.fromRGB(0, 255, 0)
    Outline.LineThickness = 0.05
    Outline.Parent = workspace.Terrain

    ------------------------------------------------------------
    -- Hilfsfunktionen
    ------------------------------------------------------------
    local function HasTouch(part)
        return part and part.Parent and part:FindFirstChild("TouchInterest") ~= nil
    end

    local function UpdateLabel()
        if not Selected then
            selLabel:Set("Ausgewählt: –")
        elseif HasTouch(Selected) then
            selLabel:Set("Ausgewählt: " .. Selected.Name .. " (Touch ✓)")
        else
            selLabel:Set("Ausgewählt: " .. Selected.Name .. " (kein TouchInterest!)")
        end
    end

    local function Deselect()
        Selected = nil
        Outline.Adornee = nil
        if SetLoop then SetLoop(false) end
        if selLabel then UpdateLabel() end
    end

    local function Select(part)
        if SetLoop then SetLoop(false) end -- neue Auswahl stoppt den Loop
        Selected = part
        Outline.Adornee = part
        UpdateLabel()
        if not HasTouch(part) then
            Hub:Notify(part.Name .. ": kein TouchInterest – feuern bringt hier nichts", 3)
        end
    end

    local function PickablePart(inst)
        if not inst or not inst:IsA("BasePart") or inst:IsA("Terrain") then return nil end
        local char = Player.Character
        if char and inst:IsDescendantOf(char) then return nil end
        return inst
    end

    -- gibt 1 (gefeuert), 0 (nichts), -1 (Executor unterstützt es nicht) zurück
    local function FireSelected()
        if not Selected or not Selected.Parent then
            if Selected then Deselect() end
            return 0
        end
        if type(firetouchinterest) ~= "function" then return -1 end
        if not HasTouch(Selected) then return 0 end
        local char = Player.Character
        local root = char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
        if not root then return 0 end
        pcall(function()
            firetouchinterest(root, Selected, 0)
            firetouchinterest(root, Selected, 1)
        end)
        return 1
    end

    local function DoFire()
        if not Selected then Hub:Notify("Erst einen Part auswählen", 2) return end
        local n = FireSelected()
        if n == -1 then
            Hub:Notify("firetouchinterest wird vom Executor nicht unterstützt", 4)
        elseif n == 0 then
            Hub:Notify("Nichts gefeuert (kein TouchInterest?)", 2)
        else
            Hub:Notify("Gefeuert: " .. Selected.Name, 1.5)
        end
    end

    ------------------------------------------------------------
    -- Touch-HUD
    ------------------------------------------------------------
    local Hud = Instance.new("Frame")
    Hud.Name = "PartSelectorHud"
    Hud.AnchorPoint = Vector2.new(1, 0.5)
    Hud.Position = UDim2.new(1, -172, 0.5, 0) -- links neben Grab- und Obby-HUD
    Hud.Size = UDim2.fromOffset(72, 3 * 44 + 2 * 6)
    Hud.BackgroundTransparency = 1
    Hud.Visible = false
    Hud.Parent = Hub.Gui

    local layout = Instance.new("UIListLayout", Hud)
    layout.Padding = UDim.new(0, 6)
    layout.SortOrder = Enum.SortOrder.LayoutOrder

    local function HudButton(text, order, color, callback)
        local b = Instance.new("TextButton")
        b.Text = text
        b.Font = Enum.Font.GothamBold
        b.TextSize = 14
        b.TextColor3 = Color3.new(1, 1, 1)
        b.BackgroundColor3 = color
        b.BackgroundTransparency = 0.25
        b.Size = UDim2.new(1, 0, 0, 44)
        b.BorderSizePixel = 0
        b.LayoutOrder = order
        b.AutoButtonColor = true
        b.Parent = Hud
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        Hub:Connect(b.Activated, callback)
        return b
    end

    local COL_FIRE = Color3.fromRGB(84, 200, 110)
    local COL_LOOP = Color3.fromRGB(84, 160, 220)
    local COL_STOP = Color3.fromRGB(220, 80, 80)
    local COL_IDLE = Color3.fromRGB(40, 42, 56)

    HudButton("Fire", 1, COL_FIRE, DoFire)
    local loopBtn = HudButton("Loop", 2, COL_IDLE, function()
        if not S.Loop and not Selected then Hub:Notify("Erst einen Part auswählen", 2) return end
        SetLoop(not S.Loop)
    end)
    HudButton("Weg", 3, COL_STOP, Deselect)

    function SetLoop(v)
        S.Loop = v and true or false
        loopAcc = S.Interval -- sofort beim Start feuern
        loopBtn.BackgroundColor3 = S.Loop and COL_LOOP or COL_IDLE
        loopBtn.Text = S.Loop and "Stopp" or "Loop"
        if loopToggle then loopToggle:Set(S.Loop, true) end
    end

    function UpdateHud()
        Hud.Visible = S.Enabled and S.ShowHud
    end

    ------------------------------------------------------------
    -- Eingaben
    ------------------------------------------------------------
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude

    -- Touch: Tipp wählt den Part, erneuter Tipp auf denselben Part hebt auf
    Hub:Connect(UIS.TouchTapInWorld, function(pos, processedByUI)
        if processedByUI or not S.Enabled or S.Mode ~= MODE_TAP then return end
        local cam = workspace.CurrentCamera
        rayParams.FilterDescendantsInstances = {Player.Character}
        local ray = cam:ScreenPointToRay(pos.X, pos.Y)
        local hit = workspace:Raycast(ray.Origin, ray.Direction * 2000, rayParams)
        local part = hit and PickablePart(hit.Instance)
        if not part then return end
        if part == Selected then Deselect() else Select(part) end
    end)

    -- PC: Doppelklick (ignoriert Klicks auf UI)
    Hub:Connect(UIS.InputBegan, function(input, gpe)
        if gpe or not S.Enabled or S.Mode ~= MODE_CLICK then return end
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        local now = os.clock()
        if now - lastClick <= S.DoubleClick then
            lastClick = 0
            local part = PickablePart(Mouse.Target)
            if part then Select(part) end
        else
            lastClick = now
        end
    end)

    ------------------------------------------------------------
    -- Loop
    ------------------------------------------------------------
    Hub:Connect(RunService.Heartbeat, function(dt)
        if not (S.Enabled and S.Loop) then return end
        loopAcc += dt
        if loopAcc >= S.Interval then
            loopAcc = 0
            if Selected and Selected.Parent then
                FireSelected()
            else
                Deselect()
            end
        end
    end)

    Hub:OnUnload(function()
        S.Loop = false
        Outline:Destroy()
        Hud:Destroy()
    end)

    ------------------------------------------------------------
    -- UI
    ------------------------------------------------------------
    local tab = Hub:CreateTab("Part Selector")

    local function Hint()
        return S.Mode == MODE_TAP
            and "Part antippen = auswählen, nochmal antippen = aufheben"
            or "Doppelklick auf einen Part = auswählen"
    end

    tab:AddSection("Steuerung")
    tab:AddToggle("Aktiv", false, function(v)
        S.Enabled = v
        if not v then SetLoop(false) end
        UpdateHud()
        if v then Hub:Notify(Hint(), 3) end
    end)
    tab:AddDropdown("Modus", {MODE_TAP, MODE_CLICK}, S.Mode, function(v)
        S.Mode = v
        lastClick = 0
        if S.Enabled then Hub:Notify(Hint(), 3) end
    end)
    tab:AddToggle("Touch-Buttons anzeigen", true, function(v)
        S.ShowHud = v
        UpdateHud()
    end)
    selLabel = tab:AddLabel("Ausgewählt: –")

    tab:AddSection("Feuern")
    tab:AddButton("Fire!", DoFire)
    loopToggle = tab:AddToggle("Loop Fire", false, function(v)
        if v and not Selected then
            Hub:Notify("Erst einen Part auswählen", 2)
            SetLoop(false)
            return
        end
        SetLoop(v)
    end)
    tab:AddSlider("Intervall (s)", 0.1, 5, S.Interval, function(v) S.Interval = v end, 0.1)
    tab:AddButton("Auswahl aufheben", Deselect)

    tab:AddLabel("Es wird genau der Part gefeuert, den du antippst/doppelklickst – nicht das ganze Model.")
end

return PartSelector
