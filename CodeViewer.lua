local CodeViewer = {}
CodeViewer.Name = "Code Viewer"

function CodeViewer.Init(Hub)
    local HttpService = game:GetService("HttpService")
    local UIS         = game:GetService("UserInputService")

    local S = {
        LastUrl  = "",
        LastCode = "",
    }

    ------------------------------------------------------------
    -- URL aus Eingabe extrahieren
    ------------------------------------------------------------
    -- Erkennt:
    --   loadstring(game:HttpGet("URL"))()
    --   loadstring(game:HttpGet('URL'), "...")()
    --   einfach nur "URL"
    local function ExtractUrl(text)
        text = tostring(text or ""):match("^%s*(.-)%s*$")
        if text == "" then return nil end

        -- 1) Erst versuchen, den Inhalt von HttpGet("...") zu finden
        local inner = text:match('HttpGet%s*%(%s*"(.-)"')
            or text:match("HttpGet%s*%(%s*'(.-)'")
        if inner and inner ~= "" then return inner end

        -- 2) Sonst: erste http(s)-URL im Text, egal wie "drumherum"
        local url = text:match('(https?://[^%s"\')]+)')
        return url
    end

    -- GitHub-Blob-Links in Raw-Links umwandeln (wie im Hub beschrieben)
    local function ToRaw(url)
        local user, repo, branch, path =
            url:match("github%.com/([^/]+)/([^/]+)/blob/([^/]+)/(.+)")
        if user then
            return ("https://raw.githubusercontent.com/%s/%s/%s/%s"):format(user, repo, branch, path)
        end
        return url
    end

    ------------------------------------------------------------
    -- Code-Fenster (eigenes Overlay, da Tabs kein Mehrzeilen-Feld haben)
    ------------------------------------------------------------
    local Window = Instance.new("Frame")
    Window.Name = "CodeViewerWindow"
    Window.AnchorPoint = Vector2.new(0.5, 0.5)
    Window.Position = UDim2.fromScale(0.5, 0.5)
    Window.Size = UDim2.new(0, 520, 0, 420)
    Window.BackgroundColor3 = Color3.fromRGB(24, 25, 34)
    Window.BorderSizePixel = 0
    Window.Visible = false
    Window.ZIndex = 600
    Window.Parent = Hub.Gui
    Instance.new("UICorner", Window).CornerRadius = UDim.new(0, 10)
    local winStroke = Instance.new("UIStroke", Window)
    winStroke.Color = Color3.fromRGB(70, 72, 90)
    winStroke.Thickness = 1

    local TitleBar = Instance.new("Frame")
    TitleBar.Size = UDim2.new(1, 0, 0, 36)
    TitleBar.BackgroundColor3 = Color3.fromRGB(32, 34, 46)
    TitleBar.BorderSizePixel = 0
    TitleBar.ZIndex = 601
    TitleBar.Parent = Window
    Instance.new("UICorner", TitleBar).CornerRadius = UDim.new(0, 10)
    local TitleFix = Instance.new("Frame") -- deckt die untere Rundung der Titelleiste ab
    TitleFix.Size = UDim2.new(1, 0, 0, 10)
    TitleFix.Position = UDim2.new(0, 0, 1, -10)
    TitleFix.BackgroundColor3 = TitleBar.BackgroundColor3
    TitleFix.BorderSizePixel = 0
    TitleFix.ZIndex = 601
    TitleFix.Parent = TitleBar

    local TitleLbl = Instance.new("TextLabel")
    TitleLbl.BackgroundTransparency = 1
    TitleLbl.Font = Enum.Font.GothamBold
    TitleLbl.TextSize = 14
    TitleLbl.TextColor3 = Color3.fromRGB(235, 237, 245)
    TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
    TitleLbl.Text = "Code Viewer – nur Anzeige, wird nicht ausgeführt"
    TitleLbl.Size = UDim2.new(1, -44, 1, 0)
    TitleLbl.Position = UDim2.fromOffset(12, 0)
    TitleLbl.ZIndex = 602
    TitleLbl.Parent = TitleBar

    local CloseBtn = Instance.new("TextButton")
    CloseBtn.Text = "✕"
    CloseBtn.Font = Enum.Font.GothamBold
    CloseBtn.TextSize = 16
    CloseBtn.TextColor3 = Color3.new(1, 1, 1)
    CloseBtn.BackgroundTransparency = 1
    CloseBtn.AnchorPoint = Vector2.new(1, 0.5)
    CloseBtn.Position = UDim2.new(1, -8, 0.5, 0)
    CloseBtn.Size = UDim2.fromOffset(28, 28)
    CloseBtn.ZIndex = 602
    CloseBtn.Parent = TitleBar

    -- Fenster per Titelleiste verschiebbar
    do
        local dragging, dragStart, startPos = false, nil, nil
        Hub:Connect(TitleBar.InputBegan, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = i.Position
                startPos = Window.Position
            end
        end)
        Hub:Connect(UIS.InputChanged, function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
                or i.UserInputType == Enum.UserInputType.Touch) then
                local delta = i.Position - dragStart
                Window.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + delta.X,
                    startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end
        end)
        Hub:Connect(UIS.InputEnded, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end)
    end

    local InfoBar = Instance.new("TextLabel")
    InfoBar.BackgroundTransparency = 1
    InfoBar.Font = Enum.Font.Gotham
    InfoBar.TextSize = 12
    InfoBar.TextColor3 = Color3.fromRGB(170, 173, 190)
    InfoBar.TextXAlignment = Enum.TextXAlignment.Left
    InfoBar.TextTruncate = Enum.TextTruncate.AtEnd
    InfoBar.Text = "Noch kein Code geladen"
    InfoBar.Size = UDim2.new(1, -16, 0, 20)
    InfoBar.Position = UDim2.fromOffset(8, 40)
    InfoBar.ZIndex = 601
    InfoBar.Parent = Window

    local Scroll = Instance.new("ScrollingFrame")
    Scroll.Position = UDim2.fromOffset(8, 64)
    Scroll.Size = UDim2.new(1, -16, 1, -72)
    Scroll.BackgroundColor3 = Color3.fromRGB(16, 17, 24)
    Scroll.BorderSizePixel = 0
    Scroll.ScrollBarThickness = 6
    Scroll.CanvasSize = UDim2.fromOffset(0, 0)
    Scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    Scroll.ZIndex = 601
    Scroll.Parent = Window
    Instance.new("UICorner", Scroll).CornerRadius = UDim.new(0, 6)

    local CodeLbl = Instance.new("TextLabel")
    CodeLbl.BackgroundTransparency = 1
    CodeLbl.Font = Enum.Font.Code
    CodeLbl.TextSize = 13
    CodeLbl.TextColor3 = Color3.fromRGB(210, 215, 225)
    CodeLbl.TextXAlignment = Enum.TextXAlignment.Left
    CodeLbl.TextYAlignment = Enum.TextYAlignment.Top
    CodeLbl.TextWrapped = true
    CodeLbl.RichText = false
    CodeLbl.AutomaticSize = Enum.AutomaticSize.Y
    CodeLbl.Size = UDim2.new(1, -12, 0, 0)
    CodeLbl.Position = UDim2.fromOffset(6, 6)
    CodeLbl.Text = "Füge im Tab \"Code Viewer\" einen Link ein und tippe auf \"Code laden\"."
    CodeLbl.ZIndex = 602
    CodeLbl.Parent = Scroll

    -- Resize-Griff unten rechts
    local Resize = Instance.new("TextButton")
    Resize.Text = "↘"
    Resize.Font = Enum.Font.GothamBold
    Resize.TextSize = 14
    Resize.TextColor3 = Color3.fromRGB(150, 153, 170)
    Resize.BackgroundTransparency = 1
    Resize.AnchorPoint = Vector2.new(1, 1)
    Resize.Position = UDim2.new(1, -2, 1, -2)
    Resize.Size = UDim2.fromOffset(22, 22)
    Resize.ZIndex = 603
    Resize.Parent = Window
    do
        local resizing, dragStart, startSize = false, nil, nil
        Hub:Connect(Resize.InputBegan, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
                resizing = true
                dragStart = i.Position
                startSize = Window.Size
            end
        end)
        Hub:Connect(UIS.InputChanged, function(i)
            if resizing and (i.UserInputType == Enum.UserInputType.MouseMovement
                or i.UserInputType == Enum.UserInputType.Touch) then
                local delta = i.Position - dragStart
                Window.Size = UDim2.new(
                    0, math.max(320, startSize.X.Offset + delta.X),
                    0, math.max(220, startSize.Y.Offset + delta.Y))
            end
        end)
        Hub:Connect(UIS.InputEnded, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
                resizing = false
            end
        end)
    end

    local function OpenWindow() Window.Visible = true end
    local function CloseWindow() Window.Visible = false end
    Hub:Connect(CloseBtn.Activated, CloseWindow)

    ------------------------------------------------------------
    -- Code laden
    ------------------------------------------------------------
    local statusLabel, urlField

    -- Roblox-TextLabels vertragen nur eine begrenzte Zeichenzahl zuverlässig.
    -- Sehr große Dateien werden gekürzt, mit Hinweis und Zeilenzahl.
    local MAX_CHARS = 180000

    local function SetCode(code, sourceUrl)
        S.LastCode = code
        S.LastUrl = sourceUrl or S.LastUrl

        local lineCount = 0
        for _ in code:gmatch("\n") do lineCount += 1 end
        lineCount += 1

        local shown = code
        local truncated = false
        if #shown > MAX_CHARS then
            shown = shown:sub(1, MAX_CHARS)
            truncated = true
        end

        CodeLbl.Text = shown
        InfoBar.Text = ("%s%s | %d Zeichen, %d Zeilen"):format(
            sourceUrl or S.LastUrl, truncated and "  (gekürzt angezeigt, vollständig gespeichert/kopierbar)" or "",
            #code, lineCount)
    end

    local function LoadFromText(raw)
        local url = ExtractUrl(raw)
        if not url then
            Hub:Notify("Keine URL im Text gefunden", 3)
            if statusLabel then statusLabel:Set("Status: keine URL erkannt") end
            return
        end
        url = ToRaw(url)

        if statusLabel then statusLabel:Set("Status: lade …") end
        task.spawn(function()
            local ok, result = pcall(function() return game:HttpGet(url) end)
            if not ok then
                Hub:Notify("Laden fehlgeschlagen: " .. tostring(result), 4)
                if statusLabel then statusLabel:Set("Status: Fehler beim Laden") end
                return
            end
            SetCode(result, url)
            OpenWindow()
            if statusLabel then statusLabel:Set("Status: geladen (" .. #result .. " Zeichen)") end
            Hub:Notify("Code geladen", 2)
        end)
    end

    ------------------------------------------------------------
    -- Kopieren / Speichern
    ------------------------------------------------------------
    local function CopyToClipboard()
        if S.LastCode == "" then Hub:Notify("Erst Code laden", 2) return end
        if type(setclipboard) == "function" then
            local ok = pcall(setclipboard, S.LastCode)
            Hub:Notify(ok and "In Zwischenablage kopiert" or "Kopieren fehlgeschlagen", 2)
        else
            Hub:Notify("Executor unterstützt setclipboard nicht", 3)
        end
    end

    local function SaveToFile()
        if S.LastCode == "" then Hub:Notify("Erst Code laden", 2) return end
        local hasFS = type(writefile) == "function" and type(isfolder) == "function"
            and type(makefolder) == "function"
        if not hasFS then
            Hub:Notify("Executor unterstützt writefile nicht", 3)
            return
        end
        local dir = "MinekralexHub/CodeViewer"
        local ok, err = pcall(function()
            if not isfolder(dir) then makefolder(dir) end
            local name = (S.LastUrl:match("([^/]+)$") or "code"):gsub("[^%w%.%-_]", "_")
            if not name:find("%.") then name = name .. ".lua" end
            writefile(dir .. "/" .. name, S.LastCode)
        end)
        Hub:Notify(ok and ("Gespeichert: " .. dir) or ("Fehler: " .. tostring(err)), 3)
    end

    Hub:OnUnload(function()
        Window:Destroy()
    end)

    ------------------------------------------------------------
    -- UI (Tab)
    ------------------------------------------------------------
    local tab = Hub:CreateTab("Code Viewer")

    tab:AddSection("Link einfügen")
    tab:AddLabel("Funktioniert mit loadstring(game:HttpGet(\"...\"))() oder einem reinen Link. Github-Blob-Links werden automatisch zu Raw-Links.")
    urlField = tab:AddTextbox("Link / loadstring(...)", 'loadstring(game:HttpGet("https://..."))()', function(text, enter)
        if enter then LoadFromText(text) end
    end)
    tab:AddButton("Code laden", function() LoadFromText(urlField:Get()) end)
    statusLabel = tab:AddLabel("Status: –")

    tab:AddSection("Fenster")
    tab:AddButton("Anzeigen", OpenWindow)
    tab:AddButton("Verstecken", CloseWindow)
    tab:AddButton("In Zwischenablage kopieren", CopyToClipboard)
    tab:AddButton("Als Datei speichern", SaveToFile)
    tab:AddLabel("Der Code wird nur angezeigt. Dieses Modul führt nichts aus.")
end

function CodeViewer.Unload() end

return CodeViewer
