--[[
    ╔══════════════════════════════════════════════╗
    ║              MinekralexHubUi v1.3                    ║
    ║  Modulares Hub-UI  |  1 Script  |  Delta OK          ║
    ╚══════════════════════════════════════════════╝
]]

-- Doppel-Ausführung verhindern
local genv = (getgenv and getgenv()) or _G
if genv.MinekralexHub and genv.MinekralexHub.Destroy then
    pcall(function() genv.MinekralexHub:Destroy() end)
end

--------------------------------------------------------------------
-- Services
--------------------------------------------------------------------
local Players         = game:GetService("Players")
local UIS             = game:GetService("UserInputService")
local TweenService    = game:GetService("TweenService")
local RunService      = game:GetService("RunService")
local HttpService     = game:GetService("HttpService")
local Lighting        = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local Workspace       = game:GetService("Workspace")
local LocalPlayer     = Players.LocalPlayer

--------------------------------------------------------------------
-- Theme
--------------------------------------------------------------------
local Theme = {
    Background = Color3.fromRGB(20, 21, 28),
    Topbar     = Color3.fromRGB(28, 30, 40),
    Sidebar    = Color3.fromRGB(24, 25, 34),
    Element    = Color3.fromRGB(34, 36, 48),
    ElementHi  = Color3.fromRGB(46, 49, 64),
    Accent     = Color3.fromRGB(84, 200, 110),
    Text       = Color3.fromRGB(235, 237, 245),
    SubText    = Color3.fromRGB(150, 155, 175),
    Danger     = Color3.fromRGB(220, 80, 80),
    Font       = Enum.Font.GothamMedium,
    FontBold   = Enum.Font.GothamBold,
}

--------------------------------------------------------------------
-- Helfer
--------------------------------------------------------------------
local Hub = {
    Name        = "MinekralexHubUi",
    Version     = "1.3",
    Tabs        = {},   -- [name] = Tab
    TabOrder    = {},
    Modules     = {},   -- [name] = Record
    _conns      = {},
    _tabCounter = 0,
    _noSave     = false,
}

local function Create(class, props, children)
    local obj = Instance.new(class)
    local parent
    for k, v in pairs(props or {}) do
        if k == "Parent" then parent = v else obj[k] = v end
    end
    for _, c in ipairs(children or {}) do c.Parent = obj end
    if parent then obj.Parent = parent end
    return obj
end

local function Corner(r) return Create("UICorner", {CornerRadius = UDim.new(0, r or 6)}) end
local function Padding(p)
    return Create("UIPadding", {
        PaddingTop = UDim.new(0, p), PaddingBottom = UDim.new(0, p),
        PaddingLeft = UDim.new(0, p), PaddingRight = UDim.new(0, p),
    })
end
local function Stroke(color, thickness)
    return Create("UIStroke", {
        Color = color, Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

local function Tween(obj, props, t)
    TweenService:Create(obj, TweenInfo.new(t or 0.15, Enum.EasingStyle.Quad), props):Play()
end

local function Safe(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, err = pcall(fn, ...)
    if not ok then warn("[MinekralexHub] Fehler: " .. tostring(err)) end
    return ok, err
end

function Hub:Connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(self._conns, c)
    return c
end

local function hasFS()
    return type(writefile) == "function" and type(readfile) == "function"
        and type(isfile) == "function"
end

--------------------------------------------------------------------
-- GUI Root
--------------------------------------------------------------------
local function getGuiParent()
    if type(gethui) == "function" then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    local ok, core = pcall(function() return game:GetService("CoreGui") end)
    if ok and core then return core end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local Gui = Create("ScreenGui", {
    Name = "MinekralexHubUi",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
})
if syn and syn.protect_gui then pcall(syn.protect_gui, Gui) end
Gui.Parent = getGuiParent()
Hub.Gui = Gui

local Window = Create("Frame", {
    Name = "Window",
    Size = UDim2.fromOffset(580, 370),
    Position = UDim2.new(0.5, -290, 0.5, -185),
    BackgroundColor3 = Theme.Background,
    BorderSizePixel = 0,
    Parent = Gui,
}, { Corner(10) })

local winStroke = Stroke(Theme.ElementHi, 1)
winStroke.Parent = Window

-- Topbar
local Topbar = Create("Frame", {
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundColor3 = Theme.Topbar,
    BorderSizePixel = 0,
    Parent = Window,
}, { Corner(10) })
Create("Frame", { -- untere Ecken glätten
    Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 1, -10),
    BackgroundColor3 = Theme.Topbar, BorderSizePixel = 0, Parent = Topbar,
})
Create("Frame", {
    Size = UDim2.fromOffset(4, 18), Position = UDim2.fromOffset(12, 10),
    BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Parent = Topbar,
}, { Corner(2) })
Create("TextLabel", {
    Text = "Minekralex<font color='rgb(84,200,110)'>Hub</font>",
    RichText = true,
    Font = Theme.FontBold, TextSize = 16, TextColor3 = Theme.Text,
    TextXAlignment = Enum.TextXAlignment.Left,
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(24, 0), Size = UDim2.new(0.5, 0, 1, 0),
    Parent = Topbar,
})

local function TopButton(text, xOffset, color)
    return Create("TextButton", {
        Text = text, Font = Theme.FontBold, TextSize = 14,
        TextColor3 = Theme.Text, BackgroundColor3 = color,
        Size = UDim2.fromOffset(26, 22),
        Position = UDim2.new(1, xOffset, 0, 8),
        AutoButtonColor = true, BorderSizePixel = 0, Parent = Topbar,
    }, { Corner(5) })
end
local CloseBtn = TopButton("X", -34, Theme.Danger)
local MinBtn   = TopButton("–", -66, Theme.Element)

-- Body
local Body = Create("Frame", {
    Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 1, -38),
    BackgroundTransparency = 1, Parent = Window,
})
local PINNED_H = 80 -- Höhe des angehefteten Bereichs (2 Tabs)

local Sidebar = Create("Frame", {
    Size = UDim2.new(0, 130, 1, 0),
    BackgroundColor3 = Theme.Sidebar, BorderSizePixel = 0,
    Parent = Body,
})

-- Oben fest: Main + Universal
local PinnedList = Create("Frame", {
    Size = UDim2.new(1, 0, 0, PINNED_H),
    BackgroundTransparency = 1, Parent = Sidebar,
}, {
    Padding(6),
    Create("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}),
})

-- Trennlinie
Create("Frame", {
    Size = UDim2.new(1, -12, 0, 1), Position = UDim2.fromOffset(6, PINNED_H),
    BackgroundColor3 = Theme.ElementHi, BorderSizePixel = 0, Parent = Sidebar,
})

-- Darunter scrollbar: alle Modul-Tabs
local ModuleTabList = Create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -(PINNED_H + 2)),
    Position = UDim2.fromOffset(0, PINNED_H + 2),
    BackgroundTransparency = 1, BorderSizePixel = 0,
    ScrollBarThickness = 2, ScrollBarImageColor3 = Theme.Accent,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    Parent = Sidebar,
}, {
    Padding(6),
    Create("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}),
})

local PINNED_TABS = {Main = true, Universal = true}
local Content = Create("Frame", {
    Position = UDim2.fromOffset(130, 0), Size = UDim2.new(1, -130, 1, 0),
    BackgroundTransparency = 1, ClipsDescendants = true, Parent = Body,
})

-- Dragging
local function MakeDraggable(handle, target)
    local dragging, dragStart, startPos = false
    Hub:Connect(handle.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPos = true, i.Position, target.Position
            local c; c = i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false; c:Disconnect()
                end
            end)
        end
    end)
    Hub:Connect(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
        or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                                        startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end
MakeDraggable(Topbar, Window)

-- Öffnen/Schließen (Mobile-Button + RightShift)
local OpenBtn = Create("TextButton", {
    Text = "M", Font = Theme.FontBold, TextSize = 18, TextColor3 = Theme.Background,
    BackgroundColor3 = Theme.Accent, Size = UDim2.fromOffset(42, 42),
    Position = UDim2.new(0, 12, 0.5, -21), Visible = false,
    BorderSizePixel = 0, Parent = Gui,
}, { Corner(21) })

local function SetOpen(open)
    Window.Visible = open
    OpenBtn.Visible = not open
end
Hub:Connect(MinBtn.Activated, function() SetOpen(false) end)
Hub:Connect(OpenBtn.Activated, function() SetOpen(true) end)
Hub:Connect(UIS.InputBegan, function(i, gpe)
    if not gpe and i.KeyCode == Enum.KeyCode.RightShift then
        SetOpen(not Window.Visible)
    end
end)

--------------------------------------------------------------------
-- Notifications
--------------------------------------------------------------------
local NotifyHolder = Create("Frame", {
    Size = UDim2.new(0, 260, 1, -20), Position = UDim2.new(1, -270, 0, 10),
    BackgroundTransparency = 1, Parent = Gui,
}, {
    Create("UIListLayout", {
        Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Bottom,
        SortOrder = Enum.SortOrder.LayoutOrder,
    }),
})

function Hub:Notify(text, duration)
    local n = Create("TextLabel", {
        Text = tostring(text), Font = Theme.Font, TextSize = 13,
        TextColor3 = Theme.Text, TextWrapped = true,
        BackgroundColor3 = Theme.Topbar, BackgroundTransparency = 1,
        TextTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0,
        Parent = NotifyHolder,
    }, { Corner(6), Padding(8), Stroke(Theme.Accent, 1) })
    Tween(n, {BackgroundTransparency = 0.05, TextTransparency = 0}, 0.2)
    task.delay(duration or 3, function()
        if n.Parent then
            Tween(n, {BackgroundTransparency = 1, TextTransparency = 1}, 0.2)
            task.wait(0.25)
            n:Destroy()
        end
    end)
end

--------------------------------------------------------------------
-- Tab-Klasse
--------------------------------------------------------------------
local Tab = {}
Tab.__index = Tab

function Tab:_Row(height)
    self._order = (self._order or 0) + 1
    return Create("Frame", {
        Size = UDim2.new(1, 0, 0, height or 34),
        BackgroundColor3 = Theme.Element, BorderSizePixel = 0,
        LayoutOrder = self._order, Parent = self.Page,
    }, { Corner(6) })
end

function Tab:AddSection(text)
    self._order = (self._order or 0) + 1
    return Create("TextLabel", {
        Text = string.upper(text), Font = Theme.FontBold, TextSize = 12,
        TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20),
        LayoutOrder = self._order, Parent = self.Page,
    })
end

function Tab:AddLabel(text)
    local row = self:_Row(30)
    local lbl = Create("TextLabel", {
        Text = tostring(text), Font = Theme.Font, TextSize = 13,
        TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true, BackgroundTransparency = 1,
        Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0),
        Parent = row,
    })
    return { Set = function(_, t) lbl.Text = tostring(t) end, Instance = row }
end

function Tab:AddButton(text, callback)
    local row = self:_Row(34)
    local btn = Create("TextButton", {
        Text = text, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        AutoButtonColor = false, Parent = row,
    })
    Hub:Connect(btn.MouseEnter, function() Tween(row, {BackgroundColor3 = Theme.ElementHi}) end)
    Hub:Connect(btn.MouseLeave, function() Tween(row, {BackgroundColor3 = Theme.Element}) end)
    Hub:Connect(btn.Activated, function() Safe(callback) end)
    return { Instance = row }
end

function Tab:AddToggle(text, default, callback)
    local row = self:_Row(34)
    local state = default and true or false
    Create("TextLabel", {
        Text = text, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -70, 1, 0), Position = UDim2.fromOffset(10, 0), Parent = row,
    })
    local track = Create("Frame", {
        Size = UDim2.fromOffset(38, 18), Position = UDim2.new(1, -48, 0.5, -9),
        BackgroundColor3 = Theme.ElementHi, BorderSizePixel = 0, Parent = row,
    }, { Corner(9) })
    local knob = Create("Frame", {
        Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(2, 2),
        BackgroundColor3 = Theme.Text, BorderSizePixel = 0, Parent = track,
    }, { Corner(7) })
    local click = Create("TextButton", {
        Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = row,
    })
    local obj = {}
    local function render()
        Tween(track, {BackgroundColor3 = state and Theme.Accent or Theme.ElementHi})
        Tween(knob, {Position = state and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2)})
    end
    function obj:Set(v, silent)
        state = v and true or false
        render()
        if not silent then Safe(callback, state) end
    end
    function obj:Get() return state end
    Hub:Connect(click.Activated, function() obj:Set(not state) end)
    render()
    if state then Safe(callback, state) end
    return obj
end

function Tab:AddSlider(text, min, max, default, callback, step)
    step = step or 1
    local row = self:_Row(46)
    Create("TextLabel", {
        Text = text, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -70, 0, 24), Position = UDim2.fromOffset(10, 2), Parent = row,
    })
    local valLbl = Create("TextLabel", {
        Font = Theme.FontBold, TextSize = 13, TextColor3 = Theme.Accent,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(56, 24), Position = UDim2.new(1, -66, 0, 2), Parent = row,
    })
    local bar = Create("Frame", {
        Size = UDim2.new(1, -20, 0, 6), Position = UDim2.new(0, 10, 1, -14),
        BackgroundColor3 = Theme.ElementHi, BorderSizePixel = 0, Parent = row,
    }, { Corner(3) })
    local fill = Create("Frame", {
        Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0, Parent = bar,
    }, { Corner(3) })
    -- Größere, unsichtbare Trefferfläche (gut für Mobile)
    local hit = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 1, -26),
        BackgroundTransparency = 1, BorderSizePixel = 0, Parent = row,
    })

    local value = default or min
    local obj = {}
    function obj:Set(v, silent)
        v = math.clamp(v, min, max)
        v = math.floor(v / step + 0.5) * step
        v = tonumber(string.format("%.3f", v))
        value = v
        fill.Size = UDim2.fromScale((max == min) and 0 or (v - min) / (max - min), 1)
        valLbl.Text = tostring(v)
        if not silent then Safe(callback, v) end
    end
    function obj:Get() return value end

    local dragging = false
    local function fromX(x)
        local rel = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
        obj:Set(min + (max - min) * rel)
    end
    Hub:Connect(hit.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true; fromX(i.Position.X)
        end
    end)
    Hub:Connect(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
        or i.UserInputType == Enum.UserInputType.Touch) then fromX(i.Position.X) end
    end)
    Hub:Connect(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
    obj:Set(value, true)
    return obj
end

function Tab:AddTextbox(text, placeholder, callback)
    local row = self:_Row(34)
    Create("TextLabel", {
        Text = text, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(0.35, 0, 1, 0), Position = UDim2.fromOffset(10, 0), Parent = row,
    })
    local box = Create("TextBox", {
        Text = "", PlaceholderText = placeholder or "", ClearTextOnFocus = false,
        Font = Theme.Font, TextSize = 13, TextColor3 = Theme.Text,
        PlaceholderColor3 = Theme.SubText, BackgroundColor3 = Theme.Background,
        Size = UDim2.new(0.65, -16, 0, 24), Position = UDim2.new(0.35, 6, 0.5, -12),
        BorderSizePixel = 0, TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = row,
    }, { Corner(5), Create("UIPadding", {PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6)}) })
    Hub:Connect(box.FocusLost, function(enter) Safe(callback, box.Text, enter) end)
    return {
        Set = function(_, t) box.Text = tostring(t) end,
        Get = function() return box.Text end,
        Instance = box,
    }
end

function Tab:AddDropdown(text, options, default, callback)
    self._order = (self._order or 0) + 1
    local holder = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 34), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Element, BorderSizePixel = 0,
        LayoutOrder = self._order, Parent = self.Page,
    }, { Corner(6), Create("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder}) })

    local selected = default or options[1]
    local header = Create("TextButton", {
        Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34),
        LayoutOrder = 0, Parent = holder,
    })
    Create("TextLabel", {
        Text = text, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromOffset(10, 0), Parent = header,
    })
    local valLbl = Create("TextLabel", {
        Text = tostring(selected) .. "  ▾", Font = Theme.FontBold, TextSize = 13,
        TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Right,
        BackgroundTransparency = 1, Size = UDim2.new(0.5, -10, 1, 0),
        Position = UDim2.new(0.5, 0, 0, 0), Parent = header,
    })
    local list = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, Visible = false, LayoutOrder = 1, Parent = holder,
    }, { Create("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder}) })

    local obj = {}
    function obj:Set(v, silent)
        selected = v
        valLbl.Text = tostring(v) .. "  ▾"
        list.Visible = false
        if not silent then Safe(callback, v) end
    end
    function obj:Get() return selected end

    for idx, opt in ipairs(options) do
        local b = Create("TextButton", {
            Text = tostring(opt), Font = Theme.Font, TextSize = 13,
            TextColor3 = Theme.SubText, BackgroundColor3 = Theme.ElementHi,
            BackgroundTransparency = 0.5, Size = UDim2.new(1, 0, 0, 26),
            BorderSizePixel = 0, LayoutOrder = idx, Parent = list,
        })
        Hub:Connect(b.Activated, function() obj:Set(opt) end)
    end
    Hub:Connect(header.Activated, function() list.Visible = not list.Visible end)
    return obj
end

function Tab:Destroy()
    Hub:RemoveTab(self.Name)
end

--------------------------------------------------------------------
-- Tabs verwalten
--------------------------------------------------------------------
function Hub:SelectTab(tab)
    for _, t in pairs(self.Tabs) do
        local active = (t == tab)
        t.Page.Visible = active
        Tween(t.Button, {BackgroundColor3 = active and Theme.Element or Theme.Sidebar})
        t.Button.TextColor3 = active and Theme.Accent or Theme.SubText
        t.Indicator.Visible = active
    end
    self.CurrentTab = tab
end

function Hub:CreateTab(name)
    if self.Tabs[name] then return self.Tabs[name] end -- erweitern statt duplizieren

    self._tabCounter += 1
    local btn = Create("TextButton", {
        Text = "  " .. name, Font = Theme.Font, TextSize = 14,
        TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundColor3 = Theme.Sidebar, Size = UDim2.new(1, 0, 0, 32),
        AutoButtonColor = false, BorderSizePixel = 0,
        LayoutOrder = self._tabCounter,
        Parent = PINNED_TABS[name] and PinnedList or ModuleTabList,
    }, { Corner(6) })
    local indicator = Create("Frame", {
        Size = UDim2.fromOffset(3, 16), Position = UDim2.new(0, 0, 0.5, -8),
        BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Visible = false, Parent = btn,
    }, { Corner(2) })

    local page = Create("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false,
        ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Accent,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        BorderSizePixel = 0, Parent = Content,
    }, {
        Padding(10),
        Create("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}),
    })

    local tab = setmetatable({
        Name = name, Button = btn, Page = page, Indicator = indicator, _order = 0,
    }, Tab)
    self.Tabs[name] = tab
    table.insert(self.TabOrder, name)
    Hub:Connect(btn.Activated, function() Hub:SelectTab(tab) end)
    if not self.CurrentTab then self:SelectTab(tab) end
    return tab
end

function Hub:RemoveTab(name)
    local tab = self.Tabs[name]
    if not tab then return end
    local wasCurrent = (self.CurrentTab == tab)
    tab.Button:Destroy()
    tab.Page:Destroy()
    self.Tabs[name] = nil
    for i, n in ipairs(self.TabOrder) do
        if n == name then table.remove(self.TabOrder, i) break end
    end
    if wasCurrent then
        self.CurrentTab = nil
        local first = self.Tabs[self.TabOrder[1]]
        if first then self:SelectTab(first) end
    end
end

--------------------------------------------------------------------
-- Modul-System
--------------------------------------------------------------------
local SAVE_DIR  = "MinekralexHub"
local SAVE_FILE = SAVE_DIR .. "/modules.json"

local function normalizeUrl(url)
    url = tostring(url or "")
    url = (url:gsub("^%s+", ""))
    url = (url:gsub("%s+$", ""))
    -- github.com/user/repo/blob/branch/file -> raw.githubusercontent.com/user/repo/branch/file
    url = (url:gsub("^https?://github%.com/([^/]+)/([^/]+)/blob/",
        "https://raw.githubusercontent.com/%1/%2/"))
    return url
end

local function saveModuleList()
    if Hub._noSave or not hasFS() then return end
    local urls = {}
    for _, rec in pairs(Hub.Modules) do
        if rec.Url then table.insert(urls, rec.Url) end
    end
    pcall(function()
        if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder(SAVE_DIR) then
            makefolder(SAVE_DIR)
        end
        writefile(SAVE_FILE, HttpService:JSONEncode(urls))
    end)
end

local function readModuleList()
    if not hasFS() then return {} end
    local ok, data = pcall(function()
        if isfile(SAVE_FILE) then return HttpService:JSONDecode(readfile(SAVE_FILE)) end
    end)
    return (ok and type(data) == "table") and data or {}
end

-- Pro Modul eigene Schnittstelle (trackt Tabs, Connections, Cleanups)
function Hub:_MakeApi(rec)
    local api = setmetatable({}, {__index = Hub})
    api.Module = rec
    function api:CreateTab(name)
        local tab = Hub:CreateTab(name)
        if not PINNED_TABS[name] then rec.Tabs[name] = true end
        return tab
    end
    function api:Connect(signal, fn)
        local c = signal:Connect(fn)
        table.insert(rec.Conns, c)
        return c
    end
    function api:OnUnload(fn) table.insert(rec.Cleanups, fn) end
    return api
end

function Hub:UnloadModule(name)
    local rec = self.Modules[name]
    if not rec then return end
    if type(rec.Module) == "table" and type(rec.Module.Unload) == "function" then
        Safe(rec.Module.Unload)
    end
    for _, fn in ipairs(rec.Cleanups) do Safe(fn) end
    for _, c in ipairs(rec.Conns) do pcall(function() c:Disconnect() end) end
    for tabName in pairs(rec.Tabs) do
        if not PINNED_TABS[tabName] then self:RemoveTab(tabName) end
    end
    self.Modules[name] = nil
    saveModuleList()
    if self._RefreshList then self:_RefreshList() end
end

function Hub:RegisterModule(mod, hint)
    local tmod = type(mod)
    if tmod ~= "table" and tmod ~= "function" then
        self:Notify("Modul ungültig (muss table oder function zurückgeben)")
        return false
    end
    local url = (type(hint) == "string" and hint:find("^https?://")) and hint or nil
    local name = (tmod == "table" and mod.Name) or nil
    if not name and url then
        name = url:match("([^/]+)%.lua[u]?$") or url:match("([^/]+)$")
    end
    name = name or (type(hint) == "string" and hint) or "Module"
    if self.Modules[name] then self:UnloadModule(name) end

    local rec = {Name = name, Module = mod, Tabs = {}, Conns = {}, Cleanups = {}, Url = url}
    self.Modules[name] = rec

    local api = self:_MakeApi(rec)
    local init = (tmod == "function") and mod or mod.Init or mod.Load or mod.Build
    if type(init) ~= "function" then
        self.Modules[name] = nil
        self:Notify(name .. ": keine Init-Funktion gefunden")
        return false
    end
    -- api wird doppelt übergeben: funktioniert für Mod.Init(Hub) UND Mod:Init(Hub)
    local ok, err = pcall(init, api, api)
    if not ok then
        warn("[MinekralexHub] Init-Fehler in " .. name .. ": " .. tostring(err))
        self:UnloadModule(name)
        self:Notify(name .. " Init-Fehler: " .. tostring(err), 5)
        return false
    end
    saveModuleList()
    if self._RefreshList then self:_RefreshList() end
    self:Notify("Modul geladen: " .. name)
    return true
end

function Hub:LoadModule(url)
    url = normalizeUrl(url)
    if url == "" then self:Notify("Bitte URL eingeben") return false end
    local ok, src = pcall(function() return game:HttpGet(url) end)
    if not ok or type(src) ~= "string" or #src == 0 then
        self:Notify("Download fehlgeschlagen: " .. url, 4)
        return false
    end
    if src:sub(1, 3) == "404" then
        self:Notify("404 – Datei nicht gefunden", 4)
        return false
    end
    local fn, cerr = loadstring(src, "=" .. url)
    if not fn then
        self:Notify("Syntaxfehler: " .. tostring(cerr), 6)
        return false
    end
    local ok2, mod = pcall(fn)
    if not ok2 then
        self:Notify("Laufzeitfehler: " .. tostring(mod), 6)
        return false
    end
    return self:RegisterModule(mod, url)
end

--------------------------------------------------------------------
-- Tab: MAIN
--------------------------------------------------------------------
local Main = Hub:CreateTab("Main")
Main:AddSection("Modul laden (GitHub Raw)")

local urlBox = Main:AddTextbox("URL", "https://raw.githubusercontent.com/...", function() end)
Main:AddButton("Modul laden", function()
    local u = urlBox:Get()
    task.spawn(function() Hub:LoadModule(u) end)
end)

Main:AddSection("Geladene Module")
local listOrder = Main._order + 1
Main._order = listOrder
local ModuleList = Create("Frame", {
    Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1, LayoutOrder = listOrder, Parent = Main.Page,
}, { Create("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}) })

local listConns = {} -- Connections der Listeneinträge (werden bei Refresh freigegeben)

function Hub:_RefreshList()
    for _, c in ipairs(listConns) do pcall(function() c:Disconnect() end) end
    table.clear(listConns)
    for _, c in ipairs(ModuleList:GetChildren()) do
        if c:IsA("Frame") or c:IsA("TextLabel") then c:Destroy() end
    end
    local count = 0
    for name, rec in pairs(self.Modules) do
        count += 1
        local row = Create("Frame", {
            Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Theme.Element,
            BorderSizePixel = 0, LayoutOrder = count, Parent = ModuleList,
        }, { Corner(6) })
        Create("TextLabel", {
            Text = name, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Text,
            TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
            Size = UDim2.new(1, -130, 1, 0), Position = UDim2.fromOffset(10, 0),
            TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
        })
        local function small(text, x, color)
            return Create("TextButton", {
                Text = text, Font = Theme.FontBold, TextSize = 12, TextColor3 = Theme.Text,
                BackgroundColor3 = color, Size = UDim2.fromOffset(56, 22),
                Position = UDim2.new(1, x, 0.5, -11), BorderSizePixel = 0, Parent = row,
            }, { Corner(5) })
        end
        local reload = small("Reload", -124, Theme.ElementHi)
        local unload = small("Unload", -64, Theme.Danger)
        table.insert(listConns, unload.Activated:Connect(function()
            task.defer(function() Hub:UnloadModule(name) end)
        end))
        table.insert(listConns, reload.Activated:Connect(function()
            if rec.Url then
                task.spawn(function() Hub:LoadModule(rec.Url) end)
            else
                Hub:Notify("Reload nur für URL-Module")
            end
        end))
    end
    if count == 0 then
        Create("TextLabel", {
            Text = "Noch keine Module geladen.", Font = Theme.Font, TextSize = 13,
            TextColor3 = Theme.SubText, BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 24), Parent = ModuleList,
        })
    end
end
Hub:_RefreshList()

Main:AddSection("Hub")
Main:AddLabel("Toggle: RightShift  |  Mobile: Button 'M'")
Main:AddButton("Hub komplett entladen", function() Hub:Destroy() end)

--------------------------------------------------------------------
-- Tab: UNIVERSAL
--------------------------------------------------------------------
local Uni = Hub:CreateTab("Universal")

local function getHum()
    local c = LocalPlayer.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function getRoot()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

Uni:AddSection("Bewegung")
local wantSpeed, wantJump
Uni:AddSlider("WalkSpeed", 16, 200, 16, function(v)
    wantSpeed = v
    local h = getHum(); if h then h.WalkSpeed = v end
end)
Uni:AddSlider("JumpPower", 50, 300, 50, function(v)
    wantJump = v
    local h = getHum()
    if h then h.UseJumpPower = true; h.JumpPower = v end
end)
Hub:Connect(LocalPlayer.CharacterAdded, function(char)
    local h = char:WaitForChild("Humanoid", 5)
    if h then
        task.wait(0.2)
        if wantSpeed then h.WalkSpeed = wantSpeed end
        if wantJump then h.UseJumpPower = true; h.JumpPower = wantJump end
    end
end)

local infJump = false
Uni:AddToggle("Infinite Jump", false, function(s) infJump = s end)
Hub:Connect(UIS.JumpRequest, function()
    if infJump then
        local h = getHum()
        if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

local noclip = false
Uni:AddToggle("Noclip", false, function(s) noclip = s end)
Hub:Connect(RunService.Stepped, function()
    if noclip and LocalPlayer.Character then
        for _, p in ipairs(LocalPlayer.Character:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
        end
    end
end)

--------------------------------------------------------------------
-- Click TP (PC: Strg + Linksklick | Mobile: Tippen auf die Welt)
--------------------------------------------------------------------
local clickTp = false
Uni:AddToggle("Click TP", false, function(s) clickTp = s end)

local function doClickTp(x, y)
    local cam, root = Workspace.CurrentCamera, getRoot()
    if not cam or not root then return end
    local ray = cam:ViewportPointToRay(x, y)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {LocalPlayer.Character}
    local res = Workspace:Raycast(ray.Origin, ray.Direction * 3000, params)
    if res then
        local rot = root.CFrame - root.CFrame.Position -- Blickrichtung behalten
        root.CFrame = CFrame.new(res.Position + Vector3.new(0, 3, 0)) * rot
    end
end

-- PC
Hub:Connect(UIS.InputBegan, function(i, gpe)
    if gpe or not clickTp then return end
    if i.UserInputType == Enum.UserInputType.MouseButton1
    and (UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)) then
        local m = UIS:GetMouseLocation()
        doClickTp(m.X, m.Y)
    end
end)

-- Mobile (Tap auf die Spielwelt, nicht auf UI)
Hub:Connect(UIS.TouchTap, function(positions, gpe)
    if gpe or not clickTp or not positions[1] then return end
    doClickTp(positions[1].X, positions[1].Y)
end)

--------------------------------------------------------------------
-- Fly (PC: WASD + Space/E hoch, Shift/Q runter | Mobile: Thumbstick + ▲/▼)
--------------------------------------------------------------------
local flyOn       = false
local flySpeed    = 60
local flyUpHeld   = false   -- Mobile-Buttons
local flyDownHeld = false
local flyBV, flyBG

-- Mobile Auf/Ab-Buttons (nur sichtbar, wenn Fly an + Touchgerät)
local FlyPad = Create("Frame", {
    Name = "FlyPad", BackgroundTransparency = 1, Visible = false,
    Size = UDim2.fromOffset(64, 140), Position = UDim2.new(1, -84, 0.5, -20),
    Parent = Gui,
})
local function FlyBtn(text, y, flag)
    local b = Create("TextButton", {
        Text = text, Font = Theme.FontBold, TextSize = 24, TextColor3 = Theme.Text,
        BackgroundColor3 = Theme.Element, BackgroundTransparency = 0.15,
        Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(0, y),
        AutoButtonColor = false, BorderSizePixel = 0, Parent = FlyPad,
    }, { Corner(32), Stroke(Theme.Accent, 1.5) })
    local function down(i)
        if i.UserInputType == Enum.UserInputType.Touch
        or i.UserInputType == Enum.UserInputType.MouseButton1 then
            flag(true); Tween(b, {BackgroundColor3 = Theme.Accent})
        end
    end
    local function up(i)
        if i.UserInputType == Enum.UserInputType.Touch
        or i.UserInputType == Enum.UserInputType.MouseButton1 then
            flag(false); Tween(b, {BackgroundColor3 = Theme.Element})
        end
    end
    Hub:Connect(b.InputBegan, down)
    Hub:Connect(b.InputEnded, up)
    return b
end
FlyBtn("▲", 0,  function(v) flyUpHeld = v end)
FlyBtn("▼", 76, function(v) flyDownHeld = v end)

local function stopFly()
    flyUpHeld, flyDownHeld = false, false
    if flyBV then flyBV:Destroy() flyBV = nil end
    if flyBG then flyBG:Destroy() flyBG = nil end
    local h = getHum()
    if h then
        h.PlatformStand = false
        pcall(function() h:ChangeState(Enum.HumanoidStateType.GettingUp) end)
    end
end

local function startFly()
    local root, hum = getRoot(), getHum()
    if not root or not hum then return false end
    if flyBV then flyBV:Destroy() end
    if flyBG then flyBG:Destroy() end
    flyBV = Create("BodyVelocity", {
        Name = "MKFlyVel", MaxForce = Vector3.new(1e6, 1e6, 1e6),
        Velocity = Vector3.zero, P = 1e4, Parent = root,
    })
    flyBG = Create("BodyGyro", {
        Name = "MKFlyGyro", MaxTorque = Vector3.new(1e6, 1e6, 1e6),
        P = 1e4, D = 500, CFrame = root.CFrame, Parent = root,
    })
    hum.PlatformStand = true
    return true
end
Hub._flyStop = stopFly

Uni:AddToggle("Fly", false, function(s)
    flyOn = s
    FlyPad.Visible = s and UIS.TouchEnabled
    if s then
        if not startFly() then Hub:Notify("Charakter nicht gefunden") end
    else
        stopFly()
    end
end)
Uni:AddSlider("Fly Speed", 10, 300, 60, function(v) flySpeed = v end, 5)
Uni:AddLabel("PC: WASD, Space/E hoch, Shift/Q runter  |  Mobile: Stick + ▲▼")

Hub:Connect(RunService.RenderStepped, function()
    if not flyOn then return end
    local root, hum, cam = getRoot(), getHum(), Workspace.CurrentCamera
    if not root or not hum or not cam then return end

    -- Falls Objekte fehlen (z.B. nach Respawn), neu erstellen
    if not flyBV or flyBV.Parent ~= root or not flyBG or flyBG.Parent ~= root then
        startFly()
    end
    if not flyBV or not flyBG then return end
    if not hum.PlatformStand then hum.PlatformStand = true end

    -- Bewegung: Humanoid.MoveDirection deckt WASD UND Mobile-Thumbstick ab
    local md = hum.MoveDirection
    local look = cam.CFrame.LookVector
    local flatLook = Vector3.new(look.X, 0, look.Z)
    flatLook = flatLook.Magnitude > 0.01 and flatLook.Unit or Vector3.new(0, 0, -1)
    local right = cam.CFrame.RightVector
    local flatRight = Vector3.new(right.X, 0, right.Z)
    flatRight = flatRight.Magnitude > 0.01 and flatRight.Unit or Vector3.new(1, 0, 0)

    local fwdAmt  = md:Dot(flatLook)
    local sideAmt = md:Dot(flatRight)
    -- Kamera-Neigung wirkt aufs Vorwärtsfliegen (Blick nach oben = aufwärts)
    local dir = look * fwdAmt + flatRight * sideAmt

    -- Vertikal (Tasten nur wenn keine Textbox fokussiert ist)
    local vert = 0
    if not UIS:GetFocusedTextBox() then
        if UIS:IsKeyDown(Enum.KeyCode.Space) or UIS:IsKeyDown(Enum.KeyCode.E) then vert += 1 end
        if UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.Q) then vert -= 1 end
    end
    if flyUpHeld then vert += 1 end
    if flyDownHeld then vert -= 1 end
    vert = math.clamp(vert, -1, 1)

    flyBV.Velocity = dir * flySpeed + Vector3.new(0, vert * flySpeed, 0)
    flyBG.CFrame = CFrame.new(root.Position, root.Position + flatLook)
end)

Hub:Connect(LocalPlayer.CharacterAdded, function()
    flyBV, flyBG = nil, nil -- alte Objekte sind mit dem Charakter weg
    if flyOn then
        task.wait(0.6)
        if flyOn then startFly() end
    end
end)

-- Gravity (nur lokal bei dir, ändert die Physik auf deinem Client)
local DEFAULT_GRAVITY = Workspace.Gravity
local gravityOn = false
Uni:AddToggle("Custom Gravity", false, function(s)
    gravityOn = s
    if not s then Workspace.Gravity = DEFAULT_GRAVITY end
end)
Uni:AddSlider("Gravity", 0, 400, DEFAULT_GRAVITY, function(v)
    if gravityOn then Workspace.Gravity = v end
end, 1)

--------------------------------------------------------------------
-- Waypoints (4 Slots, lokal gespeichert pro Spiel/Place)
--------------------------------------------------------------------
Uni:AddSection("Waypoints")

local WP_FILE = SAVE_DIR .. "/waypoints_" .. tostring(game.PlaceId) .. ".json"
local Waypoints = {} -- ["slot"] = {X=,Y=,Z=}

local function saveWaypoints()
    if not hasFS() then return end
    pcall(function()
        if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder(SAVE_DIR) then
            makefolder(SAVE_DIR)
        end
        writefile(WP_FILE, HttpService:JSONEncode(Waypoints))
    end)
end

local function loadWaypointsFromDisk()
    if not hasFS() then return end
    local ok, data = pcall(function()
        if isfile(WP_FILE) then return HttpService:JSONDecode(readfile(WP_FILE)) end
    end)
    if ok and type(data) == "table" then Waypoints = data end
end
loadWaypointsFromDisk()

local wpLabels = {}
local function wpText(slot)
    local p = Waypoints[tostring(slot)] or Waypoints[slot]
    if p then
        return string.format("Slot %d: %.0f, %.0f, %.0f", slot, p.X, p.Y, p.Z)
    end
    return "Slot " .. slot .. ": leer"
end

for slot = 1, 4 do
    wpLabels[slot] = Uni:AddLabel(wpText(slot))
end

local function refreshWpLabels()
    for slot = 1, 4 do wpLabels[slot]:Set(wpText(slot)) end
end

for slot = 1, 4 do
    Uni:AddButton("Speichern: Slot " .. slot, function()
        local r = getRoot()
        if not r then Hub:Notify("Charakter nicht gefunden") return end
        Waypoints[tostring(slot)] = {X = r.Position.X, Y = r.Position.Y, Z = r.Position.Z}
        saveWaypoints()
        refreshWpLabels()
        Hub:Notify("Waypoint " .. slot .. " gespeichert")
    end)
    Uni:AddButton("Teleport: Slot " .. slot, function()
        local p = Waypoints[tostring(slot)] or Waypoints[slot]
        local r = getRoot()
        if not p then Hub:Notify("Slot " .. slot .. " ist leer") return end
        if not r then Hub:Notify("Charakter nicht gefunden") return end
        r.CFrame = CFrame.new(p.X, p.Y, p.Z)
    end)
end
Uni:AddButton("Alle Waypoints löschen", function()
    Waypoints = {}
    saveWaypoints()
    refreshWpLabels()
    Hub:Notify("Waypoints gelöscht")
end)

--------------------------------------------------------------------
-- Welt
--------------------------------------------------------------------
Uni:AddSection("Welt")
local lightBackup
Uni:AddToggle("Fullbright", false, function(s)
    if s then
        lightBackup = lightBackup or {
            Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime,
            FogEnd = Lighting.FogEnd, GlobalShadows = Lighting.GlobalShadows,
            Ambient = Lighting.Ambient,
        }
        Lighting.Brightness = 2; Lighting.ClockTime = 14
        Lighting.FogEnd = 1e6; Lighting.GlobalShadows = false
        Lighting.Ambient = Color3.new(1, 1, 1)
    elseif lightBackup then
        for k, v in pairs(lightBackup) do Lighting[k] = v end
    end
end)

--------------------------------------------------------------------
-- Part-Inspector (Klick/Tipp auf ein Objekt -> Name, Klasse, Pfad)
--------------------------------------------------------------------
Uni:AddSection("Part-Inspector")

local inspectOn = false
local inspectBox
local inspectName, inspectPath = "", ""

local inspRow = Uni:_Row(110)
local inspLabel = Create("TextLabel", {
    Text = "Inspector aktivieren, dann Objekt anklicken (PC) bzw. antippen (Mobile).",
    Font = Theme.Font, TextSize = 13, TextColor3 = Theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, BackgroundTransparency = 1,
    Size = UDim2.new(1, -20, 1, -12), Position = UDim2.fromOffset(10, 6),
    Parent = inspRow,
})

local function luaSegment(name)
    if name:match("^[%a_][%w_]*$") then return "." .. name end
    local esc = name:gsub("\\", "\\\\")
    esc = esc:gsub('"', '\\"')
    return '["' .. esc .. '"]'
end

local function getLuaPath(inst)
    local chain, cur = {}, inst
    while cur and cur ~= game do
        table.insert(chain, 1, cur)
        cur = cur.Parent
    end
    if cur ~= game or #chain == 0 then return inst:GetFullName() end
    local s = 'game:GetService("' .. chain[1].ClassName .. '")'
    for i = 2, #chain do s = s .. luaSegment(chain[i].Name) end
    return s
end

local function clearInspectBox()
    if inspectBox then inspectBox:Destroy() inspectBox = nil end
end

local function inspect(inst)
    inspectName = inst.Name
    inspectPath = getLuaPath(inst)
    inspLabel.TextColor3 = Theme.Text
    inspLabel.Text = string.format("Name: %s\nKlasse: %s\nPfad: %s",
        inst.Name, inst.ClassName, inspectPath)
    clearInspectBox()
    if inst:IsA("BasePart") and not inst:IsA("Terrain") then
        inspectBox = Create("SelectionBox", {
            Adornee = inst, Color3 = Theme.Accent, LineThickness = 0.03,
            SurfaceColor3 = Theme.Accent, SurfaceTransparency = 0.85,
            Parent = Gui,
        })
    end
end

local function pickAt(x, y)
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local ray = cam:ViewportPointToRay(x, y)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {LocalPlayer.Character}
    local res = Workspace:Raycast(ray.Origin, ray.Direction * 3000, params)
    if res and res.Instance then
        inspect(res.Instance)
    else
        Hub:Notify("Nichts getroffen")
    end
end

Uni:AddToggle("Part-Inspector", false, function(s)
    inspectOn = s
    if not s then clearInspectBox() end
end)

local function copyText(txt, what)
    if txt == "" then Hub:Notify("Noch nichts ausgewählt") return end
    if type(setclipboard) == "function" then
        setclipboard(txt)
        Hub:Notify(what .. " kopiert")
    else
        Hub:Notify("setclipboard wird vom Executor nicht unterstützt")
    end
end
Uni:AddButton("Pfad kopieren", function() copyText(inspectPath, "Pfad") end)
Uni:AddButton("Name kopieren", function() copyText(inspectName, "Name") end)

-- PC: normaler Linksklick (Strg + Klick bleibt für Click TP frei)
Hub:Connect(UIS.InputBegan, function(i, gpe)
    if gpe or not inspectOn then return end
    if i.UserInputType == Enum.UserInputType.MouseButton1
    and not UIS:IsKeyDown(Enum.KeyCode.LeftControl)
    and not UIS:IsKeyDown(Enum.KeyCode.RightControl) then
        local m = UIS:GetMouseLocation()
        pickAt(m.X, m.Y)
    end
end)

-- Mobile: Tippen auf die Spielwelt
Hub:Connect(UIS.TouchTap, function(positions, gpe)
    if gpe or not inspectOn or not positions[1] then return end
    pickAt(positions[1].X, positions[1].Y)
end)

Hub._inspStop = clearInspectBox

--------------------------------------------------------------------
-- Sonstiges
--------------------------------------------------------------------
Uni:AddSection("Sonstiges")
local afkOn = false
Uni:AddToggle("Anti-AFK", false, function(s) afkOn = s end)
Hub:Connect(LocalPlayer.Idled, function()
    if afkOn then
        local vu = game:GetService("VirtualUser")
        vu:CaptureController()
        vu:ClickButton2(Vector2.new())
    end
end)
Uni:AddButton("Charakter zurücksetzen", function()
    local h = getHum(); if h then h.Health = 0 end
end)
Uni:AddButton("Rejoin", function()
    TeleportService:Teleport(game.PlaceId, LocalPlayer)
end)

--------------------------------------------------------------------
-- Destroy / Start
--------------------------------------------------------------------
function Hub:Destroy()
    self._noSave = true -- Modulliste beim Entladen NICHT überschreiben
    flyOn = false
    if gravityOn then Workspace.Gravity = DEFAULT_GRAVITY end
    if self._flyStop then pcall(self._flyStop) end
    if self._inspStop then pcall(self._inspStop) end
    for name in pairs(self.Modules) do self:UnloadModule(name) end
    for _, c in ipairs(listConns) do pcall(function() c:Disconnect() end) end
    for _, c in ipairs(self._conns) do pcall(function() c:Disconnect() end) end
    table.clear(self._conns)
    if Gui then Gui:Destroy() end
    if genv.MinekralexHub == self then genv.MinekralexHub = nil end
end

Hub:Connect(CloseBtn.Activated, function() Hub:Destroy() end)

genv.MinekralexHub = Hub
Hub:SelectTab(Main)
Hub:Notify("MinekralexHubUi geladen")

-- Gespeicherte Module automatisch laden
task.spawn(function()
    local urls = readModuleList()
    Hub._noSave = true -- während Autoload nicht zwischenspeichern
    for _, url in ipairs(urls) do
        if type(url) == "string" then Hub:LoadModule(url) end
    end
    Hub._noSave = false
    saveModuleList()
    Hub:SelectTab(Main)
end)

return Hub
