--[[
    Players (für MinekralexHubUi v1.5+)
]]

local PlayersModule = {Name = "Players"}

function PlayersModule.Init(api)
    local Players    = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local LP         = Players.LocalPlayer

    local S = {
        ESP       = false,
        Names     = true,
        Distance  = true,
        TeamColor = true,
        MaxDist   = 1000,
        Fill      = 0.65,
    }

    local ESP = {}              -- [Player] = {Char=, Hl=, Bb=, Lbl=}
    local Target                -- aktuell gewählter Spieler
    local Spectating = false
    local BackCFrame            -- Position vor dem letzten Teleport

    local Folder = Instance.new("Folder")
    Folder.Name = "MHPlayers"
    Folder.Parent = workspace.Terrain

    local targetLabel, targetDd, specToggle

    ------------------------------------------------------------
    -- Gespeicherte Einstellungen (modules/Players.json)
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

    ------------------------------------------------------------
    -- Helfer
    ------------------------------------------------------------
    local function MyRoot()
        local c = LP.Character
        return c and c:FindFirstChild("HumanoidRootPart")
    end

    local function RootOf(p)
        local c = p and p.Character
        return c and c:FindFirstChild("HumanoidRootPart")
    end

    local function PlayerColor(p)
        if S.TeamColor and p.Team then return p.TeamColor.Color end
        return Color3.fromRGB(255, 70, 70)
    end

    local function SortedTargets()
        local list = {}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then table.insert(list, p) end
        end
        table.sort(list, function(a, b) return a.Name:lower() < b.Name:lower() end)
        return list
    end

    local function UpdateTargetLabel()
        if not targetLabel then return end
        if not Target then
            targetLabel:Set("Ziel: –")
            return
        end
        local r, mine = RootOf(Target), MyRoot()
        local dist = (r and mine) and math.floor((r.Position - mine.Position).Magnitude) or nil
        targetLabel:Set("Ziel: " .. Target.DisplayName .. " (@" .. Target.Name .. ")"
            .. (dist and ("  |  " .. dist .. " Studs") or ""))
    end

    ------------------------------------------------------------
    -- ESP
    ------------------------------------------------------------
    local function ClearESP(p)
        local e = ESP[p]
        if e then
            pcall(function() e.Hl:Destroy() end)
            pcall(function() e.Bb:Destroy() end)
            ESP[p] = nil
        end
    end

    local function BuildESP(p)
        ClearESP(p)
        if not S.ESP or p == LP then return end
        local char = p.Character
        if not char then return end
        local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
        if not head then return end

        local hl = Instance.new("Highlight")
        hl.Adornee = char
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.FillTransparency = S.Fill
        hl.OutlineTransparency = 0
        hl.Parent = Folder

        local bb = Instance.new("BillboardGui")
        bb.Adornee = head
        bb.AlwaysOnTop = true
        bb.Size = UDim2.fromOffset(160, 34)
        bb.StudsOffset = Vector3.new(0, 2.6, 0)
        bb.Parent = Folder

        local lbl = Instance.new("TextLabel")
        lbl.BackgroundTransparency = 1
        lbl.Size = UDim2.fromScale(1, 1)
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 13
        lbl.TextStrokeTransparency = 0.4
        lbl.TextColor3 = Color3.new(1, 1, 1)
        lbl.Parent = bb

        ESP[p] = {Char = char, Hl = hl, Bb = bb, Lbl = lbl}
    end

    local function RebuildAll()
        for p in pairs(ESP) do ClearESP(p) end
        if S.ESP then
            for _, p in ipairs(Players:GetPlayers()) do BuildESP(p) end
        end
    end

    local acc = 0
    api:Connect(RunService.Heartbeat, function(dt)
        acc += dt
        if acc < 0.15 then return end
        acc = 0

        local mine = MyRoot()

        for p, e in pairs(ESP) do
            if p.Character ~= e.Char then
                BuildESP(p)
            else
                local r = RootOf(p)
                if r and mine then
                    local dist = (r.Position - mine.Position).Magnitude
                    local visible = dist <= S.MaxDist
                    local color = PlayerColor(p)
                    e.Hl.Enabled = visible
                    e.Hl.FillColor = color
                    e.Hl.OutlineColor = color
                    e.Hl.FillTransparency = S.Fill
                    e.Bb.Enabled = visible and (S.Names or S.Distance)

                    local text = ""
                    if S.Names then text = p.DisplayName end
                    if S.Distance then
                        text ..= (text ~= "" and "\n" or "") .. math.floor(dist) .. " Studs"
                    end
                    e.Lbl.Text = text
                    e.Lbl.TextColor3 = color
                end
            end
        end

        if Target then UpdateTargetLabel() end
    end)

    ------------------------------------------------------------
    -- Spectate
    ------------------------------------------------------------
    local function ApplySpectate()
        local cam = workspace.CurrentCamera
        if not cam then return end
        if Spectating and Target and Target.Character then
            local hum = Target.Character:FindFirstChildOfClass("Humanoid")
            if hum and cam.CameraSubject ~= hum then cam.CameraSubject = hum end
        else
            local c = LP.Character
            local hum = c and c:FindFirstChildOfClass("Humanoid")
            if hum then cam.CameraSubject = hum end
        end
    end

    -- Ziel-Respawn nachführen
    local specAcc = 0
    api:Connect(RunService.Heartbeat, function(dt)
        if not Spectating then return end
        specAcc += dt
        if specAcc > 0.3 then
            specAcc = 0
            ApplySpectate()
        end
    end)

    local function SetTarget(p)
        Target = p
        UpdateTargetLabel()
        if p and targetDd then pcall(function() targetDd:Set(p.Name, true) end) end
        if Spectating then ApplySpectate() end
    end

    local function Cycle(step)
        local list = SortedTargets()
        if #list == 0 then
            SetTarget(nil)
            api:Notify("Keine anderen Spieler im Server", 2)
            return
        end
        local idx = 0
        for i, p in ipairs(list) do
            if p == Target then idx = i break end
        end
        idx = ((idx - 1 + step) % #list) + 1
        SetTarget(list[idx])
    end

    local function SelectNearest()
        local mine = MyRoot()
        if not mine then return end
        local best, bestD
        for _, p in ipairs(SortedTargets()) do
            local r = RootOf(p)
            if r then
                local d = (r.Position - mine.Position).Magnitude
                if not bestD or d < bestD then best, bestD = p, d end
            end
        end
        if best then SetTarget(best) else api:Notify("Kein Spieler gefunden", 2) end
    end

    ------------------------------------------------------------
    -- Teleport
    ------------------------------------------------------------
    local function TeleportToTarget()
        local mine, theirs = MyRoot(), RootOf(Target)
        if not Target then api:Notify("Erst ein Ziel wählen", 2) return end
        if not (mine and theirs) then api:Notify("Charakter nicht verfügbar", 2) return end
        BackCFrame = mine.CFrame
        mine.CFrame = theirs.CFrame * CFrame.new(0, 0, 3)
    end

    local function TeleportBack()
        local mine = MyRoot()
        if mine and BackCFrame then
            mine.CFrame = BackCFrame
        else
            api:Notify("Keine gespeicherte Position", 2)
        end
    end

    ------------------------------------------------------------
    -- Player-Events
    ------------------------------------------------------------
    local function HookPlayer(p)
        if p == LP then return end
        api:Connect(p.CharacterAdded, function()
            task.wait(0.3)
            if S.ESP then BuildESP(p) end
        end)
        if S.ESP then BuildESP(p) end
    end

    for _, p in ipairs(Players:GetPlayers()) do HookPlayer(p) end
    api:Connect(Players.PlayerAdded, HookPlayer)
    api:Connect(Players.PlayerRemoving, function(p)
        ClearESP(p)
        if Target == p then
            SetTarget(nil)
            if Spectating then
                Spectating = false
                ApplySpectate()
                if specToggle then specToggle:Set(false, true) end
            end
        end
    end)

    api:OnUnload(function()
        saveToken += 1 -- ausstehendes Speichern verwerfen und direkt schreiben
        api.SaveData(data)
        Spectating = false
        pcall(ApplySpectate)
        Folder:Destroy()
    end)

    ------------------------------------------------------------
    -- UI
    ------------------------------------------------------------
    local tab = api:CreateTab("Players")

    -- Helfer: Wert aus der Speicherdatei übernehmen, Änderungen speichern
    local function remember(key, v)
        S[key] = v
        settings[key] = v
        save()
    end
    local function flag(text, key)
        if type(settings[key]) == "boolean" then S[key] = settings[key] end
        return tab:AddToggle(text, S[key], function(v) remember(key, v) end)
    end
    local function numSlider(text, min, max, key, step)
        if type(settings[key]) == "number" then S[key] = math.clamp(settings[key], min, max) end
        return tab:AddSlider(text, min, max, S[key], function(v) remember(key, v) end, step)
    end

    tab:AddSection("ESP")
    tab:AddToggle("ESP aktiv", false, function(v)
        S.ESP = v
        RebuildAll()
    end)
    flag("Namen", "Names")
    flag("Distanz", "Distance")
    flag("Teamfarben", "TeamColor")
    numSlider("Max. Entfernung", 50, 3000, "MaxDist", 50)
    numSlider("Füllung (Transparenz)", 0, 1, "Fill", 0.05)

    tab:AddSection("Ziel wählen")
    targetLabel = tab:AddLabel("Ziel: –")
    targetDd = tab:AddPlayerDropdown("Spieler", function(v)
        local p = typeof(v) == "Instance" and v or Players:FindFirstChild(tostring(v))
        if p and p:IsA("Player") and p ~= LP then SetTarget(p) end
    end)
    tab:AddButton("◀ Vorheriger Spieler", function() Cycle(-1) end)
    tab:AddButton("Nächster Spieler ▶", function() Cycle(1) end)
    tab:AddButton("Nächsten in der Nähe wählen", SelectNearest)

    tab:AddSection("Aktionen")
    specToggle = tab:AddToggle("Spectate", false, function(v)
        if v and not Target then
            api:Notify("Erst ein Ziel wählen", 2)
            task.defer(function() specToggle:Set(false, true) end)
        end
        Spectating = v and Target ~= nil
        ApplySpectate()
    end)
    tab:AddButton("Zum Ziel teleportieren", TeleportToTarget)
    tab:AddButton("Zurück zur alten Position", TeleportBack)

    tab:AddParagraph("Tipp",
        "Mit Spectate siehst du die Kamera des Ziels. Ausschalten stellt deine Kamera wieder her.")
end

return PlayersModule
