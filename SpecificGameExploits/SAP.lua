if not game:IsLoaded() then game.Loaded:Wait() end

local cloneref      = cloneref      or function(i) return i end
local clonefunction = clonefunction or function(f) return f end

local G = (getgenv and getgenv()) or _G

local Hub = G.MinekralexHub
if not Hub then
	return warn("[SAP] MinekralexHub nicht gefunden. Lade das Script über das Modul 'Game Exploits'.")
end

local Players   = cloneref(game:GetService("Players"))
local RunSvc    = cloneref(game:GetService("RunService"))
local HttpSvc   = cloneref(game:GetService("HttpService"))
local UIS       = cloneref(game:GetService("UserInputService"))
local RS        = cloneref(game:GetService("ReplicatedStorage"))
local plr       = Players.LocalPlayer

local TAB_NAME = "SAP"

local sap     = RS:WaitForChild("SAP", 15)
local Remotes = sap and sap:WaitForChild("Remotes", 15)
local SAPMap  = workspace:WaitForChild("SAPMap", 15)
if not (sap and Remotes and SAPMap) then
	return warn("[SAP] SAP-Remotes oder SAPMap nicht gefunden – falsches Spiel oder noch nicht geladen.")
end

local R = {
	Stole      = Remotes:WaitForChild("Stole", 10),
	Place      = Remotes:WaitForChild("Place", 10),
	Treadmill  = Remotes:WaitForChild("Treadmill", 10),
	ClaimIndex = Remotes:WaitForChild("ClaimAllIndex", 10),
	PenPanel   = Remotes:WaitForChild("PenPanel", 10),
	EquipWeapon = Remotes:WaitForChild("EquipWeapon", 10),
}

------------------------------------------------------------
-- Aufräumen (auch bei erneutem Ausführen)
------------------------------------------------------------
local function destroyInstance(inst)
	if type(inst) ~= "table" then return end
	inst.alive = false
	if inst.connections then
		for _, c in ipairs(inst.connections) do pcall(function() c:Disconnect() end) end
	end
	if inst.tabName then
		pcall(function() Hub:RemoveTab(inst.tabName) end)
	end
end

if G.SAP_Instance then
	destroyInstance(G.SAP_Instance)
	G.SAP_Instance = nil
end

-- Beim Entladen des gesamten Hubs mit aufräumen (nur einmal einhängen)
if not Hub._sapWrapped then
	Hub._sapWrapped = true
	local origDestroy = Hub.Destroy
	Hub.Destroy = function(self, ...)
		destroyInstance(G.SAP_Instance)
		G.SAP_Instance = nil
		return origDestroy(self, ...)
	end
end

------------------------------------------------------------
-- Tastenbelegung (Datei)
------------------------------------------------------------
local BIND_FILE = "SAP_KeyBinds.txt"
local CFG_FILE  = "SAP_Config.txt"
local hasFileIO = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

local function resolveKey(name, fallback)
	if type(name) ~= "string" or name == "" then return fallback end
	local ok, k = pcall(function() return Enum.KeyCode[name] end)
	if ok and typeof(k) == "EnumItem" then return k end
	return fallback
end

local BIND_DEFS = {
	{ key = "StealBind", default = Enum.KeyCode.K },
	{ key = "SellBind",  default = Enum.KeyCode.J },
	{ key = "TrainBind", default = Enum.KeyCode.L },
}

local function loadBinds()
	local result = {}
	for _, def in ipairs(BIND_DEFS) do result[def.key] = def.default end
	if hasFileIO then
		if not isfile(BIND_FILE) then
			local lines = {}
			for _, def in ipairs(BIND_DEFS) do
				table.insert(lines, def.key .. "=" .. def.default.Name)
			end
			pcall(writefile, BIND_FILE, table.concat(lines, "\n") .. "\n")
		else
			local okC, content = pcall(readfile, BIND_FILE)
			if okC and type(content) == "string" then
				for line in content:gmatch("[^\r\n]+") do
					local k, v = line:match("^%s*(%w+)%s*=%s*([%w_]+)%s*$")
					if k and v and result[k] then
						result[k] = resolveKey(v, result[k])
					end
				end
			end
		end
	end
	return result
end

local function saveBinds(bindsTable)
	if not hasFileIO then return end
	local lines = {}
	for _, def in ipairs(BIND_DEFS) do
		local k = bindsTable[def.key] or def.default
		local name = typeof(k) == "EnumItem" and k.Name or def.default.Name
		table.insert(lines, def.key .. "=" .. name)
	end
	pcall(writefile, BIND_FILE, table.concat(lines, "\n") .. "\n")
end

local loaded = loadBinds()

------------------------------------------------------------
-- Zonen
------------------------------------------------------------
local ZONES = {
	"Grass", "Forest", "Mushroom", "Desert", "Swamp", "Snow", "Volcano", "Jungle", "Beach", "Cave",
	"Autumn", "Storm", "Cherry Blossom", "Prehistoric", "Pyramid", "Cosmic", "Hell", "Heaven",
	"Infinity", "Halloween", "Deep Sea Trench", "Enchanted", "Alien Planet", "Cyberspace",
	"Corrupted", "Candy Kingdom", "Wild West", "Steampunk",
}

local function zoneCount()
	local highest = 0
	local zones = SAPMap:FindFirstChild("Zones")
	if zones then
		for _, z in ipairs(zones:GetChildren()) do
			local n = tonumber(z.Name:match("%d+"))
			if n then highest = math.max(highest, n) end
		end
	end
	return math.max(highest, 1)
end

local function zoneNames()
	local out = {}
	for i = 1, zoneCount() do out[i] = ZONES[i] or ("Zone " .. i) end
	return out
end

local function zoneIdByName(name)
	for i, n in ipairs(zoneNames()) do
		if n:lower() == tostring(name):lower() then return i end
	end
	return nil
end

------------------------------------------------------------
-- Einstellungen (bleiben beim erneuten Ausführen erhalten)
------------------------------------------------------------
G.SAPCfg = G.SAPCfg or {}
local C = G.SAPCfg

C.autoSteal      = C.autoSteal      == true
C.autoSell       = C.autoSell       == true
C.autoTrain      = C.autoTrain      == true
C.autoUnbox      = C.autoUnbox      == true
C.autoPenUpgrade = C.autoPenUpgrade == true
C.autoIndex      = C.autoIndex      == true
C.autoSave       = C.autoSave       == true
C.zoneId         = tonumber(C.zoneId) or 1
C.zoneName       = type(C.zoneName) == "string" and C.zoneName or "Grass"
C.sellTarget     = type(C.sellTarget) == "string" and C.sellTarget or "Box"
C.stealKey = (typeof(C.stealKey) == "EnumItem") and C.stealKey or loaded.StealBind
C.sellKey  = (typeof(C.sellKey)  == "EnumItem") and C.sellKey  or loaded.SellBind
C.trainKey = (typeof(C.trainKey) == "EnumItem") and C.trainKey or loaded.TrainBind
C.stealKeyName, C.sellKeyName, C.trainKeyName = C.stealKey.Name, C.sellKey.Name, C.trainKey.Name

local function currentBindMap()
	return { StealBind = C.stealKey, SellBind = C.sellKey, TrainBind = C.trainKey }
end

local instance = {
	connections = {},
	alive       = true,
	tabName     = TAB_NAME,
}
G.SAP_Instance = instance

local function addConn(c) table.insert(instance.connections, c); return c end

local function notify(text, dur) Hub:Notify(text, dur or 3) end

------------------------------------------------------------
-- Hilfsfunktionen
------------------------------------------------------------
local function getChar() return plr.Character end
local function getRoot()
	local char = plr.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function plotModel()
	local idx = plr:GetAttribute("PlotIndex")
	if not idx then return nil end
	local plots = SAPMap:FindFirstChild("Plots")
	return plots and plots:FindFirstChild("Plot" .. idx)
end

-- Weltposition eines ProximityPrompts
local function promptPos(prompt)
	local parent = prompt.Parent
	if not parent then return nil end
	if parent:IsA("BasePart") then return parent.Position end
	if parent:IsA("Attachment") then return parent.WorldPosition end
	local model = parent:FindFirstAncestorWhichIsA("Model")
	if model then
		local ok, cf = pcall(function() return model:GetPivot() end)
		if ok and cf then return cf.Position end
	end
	return nil
end

local function firePrompt(prompt)
	if fireproximityprompt then
		pcall(fireproximityprompt, prompt)
	end
end

local function clickGui(btn)
	if not (btn and btn:IsA("GuiButton")) then return false end
	if getconnections then
		for _, c in pairs(getconnections(btn.MouseButton1Click)) do
			pcall(function() c:Fire() end)
		end
	else
		pcall(function() btn:Activate() end)
	end
	return true
end

------------------------------------------------------------
-- Auto Steal
------------------------------------------------------------
local function stealStep()
	local root = getRoot()
	if not root then return end

	local zones = SAPMap:FindFirstChild("Zones")
	local zone = zones and zones:FindFirstChild("Zone" .. tostring(C.zoneId or 1))
	local ambient = zone and zone:FindFirstChild("Ambient")
	if ambient then
		root.CFrame = ambient.CFrame
		task.wait(1)
	end
	local center = ambient and ambient.Position or root.Position

	local taken
	local boxes = workspace:FindFirstChild("SAPBoxes")
	if boxes then
		for _, box in ipairs(boxes:GetChildren()) do
			if not (C.autoSteal and instance.alive) then break end
			local part = box:FindFirstChild("Root")
			local prompt = part and part:FindFirstChild("StealPrompt")
			if prompt and (part.Position - center).Magnitude <= 250 then
				taken = box
				local pos = promptPos(prompt)
				root = getRoot() or root
				root.CFrame = pos and CFrame.new(pos + Vector3.new(0, 3, 0)) or (part.CFrame + Vector3.new(0, 3, 0))
				task.wait(0.2)
				if R.Stole then pcall(function() R.Stole:FireServer(box) end) end
				firePrompt(prompt)
				task.wait(0.4)
				break
			end
		end
	end

	if taken and C.autoSteal then
		local plot = plotModel()
		local floor = plot and plot:FindFirstChild("Floor")
		if floor then
			root = getRoot() or root
			root.CFrame = floor.CFrame + Vector3.new(0, 5, 0)
			task.wait(0.5)
			if R.Place then pcall(function() R.Place:InvokeServer(taken) end) end
		end
	end
	task.wait(0.5)
end

------------------------------------------------------------
-- Auto Sell
------------------------------------------------------------
local function sellStep()
	local root = getRoot()
	if not root then return end
	local hub = SAPMap:FindFirstChild("Hub")
	local stand = hub and hub:FindFirstChild("SellStand")
	if not stand then return end

	local origin = root.CFrame
	local part = stand.PrimaryPart or stand:FindFirstChildWhichIsA("BasePart")
	local cf = part and part.CFrame or stand:GetPivot()
	root.CFrame = cf + Vector3.new(0, 3, 0)
	task.wait(0.5)

	for _, d in ipairs(stand:GetDescendants()) do
		if d:IsA("ProximityPrompt") then firePrompt(d) end
	end
	task.wait(1)

	local gui = plr.PlayerGui:FindFirstChild("SAPGui")
	local window = gui and gui:FindFirstChild("Sell PCsWindow")
	if window then
		local frame = window:FindFirstChild("Frame")
		local tabs = frame and frame:FindFirstChild("SellTabs")
		if tabs then
			if clickGui(tabs:FindFirstChild(C.sellTarget == "PC" and "PCs" or "Boxes")) then task.wait(0.5) end
		end
		if clickGui(window:FindFirstChild("SelectAll", true)) then task.wait(0.5) end
		if clickGui(window:FindFirstChild("Sell", true)) then task.wait(0.5) end
	end

	root = getRoot()
	if root then root.CFrame = origin end
end

------------------------------------------------------------
-- Auto Train (Treadmill)
------------------------------------------------------------
local function trainStep()
	local root = getRoot()
	local plot = plotModel()
	local tm = plot and plot:FindFirstChild("Treadmill")
	if not (root and tm) then return end
	local part = tm.PrimaryPart or tm:FindFirstChildWhichIsA("BasePart")
	local cf = part and part.CFrame or tm:GetPivot()
	if (root.Position - cf.Position).Magnitude > 10 then
		root.CFrame = cf + Vector3.new(0, 3, 0)
		task.wait(0.5)
	end
	if R.Treadmill then pcall(function() R.Treadmill:FireServer() end) end
end

------------------------------------------------------------
-- Auto Unbox
------------------------------------------------------------
local function findUnboxPrompt()
	local plots = SAPMap:FindFirstChild("Plots")
	if plots then
		for _, plot in ipairs(plots:GetChildren()) do
			local contents = plot:FindFirstChild("Contents")
			if contents then
				for _, item in ipairs(contents:GetChildren()) do
					local root = item:FindFirstChild("Root")
					local prompt = root and root:FindFirstChild("UnboxPrompt")
					if prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled then
						local pos = promptPos(prompt)
						if pos then return prompt, pos end
					end
				end
			end
		end
	end
	local boxes = workspace:FindFirstChild("SAPBoxes")
	if boxes then
		for _, box in ipairs(boxes:GetChildren()) do
			local root = box:FindFirstChild("Root")
			local prompt = root and root:FindFirstChild("UnboxPrompt")
			if prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled then
				local pos = promptPos(prompt)
				if pos then return prompt, pos end
			end
		end
	end
	return nil
end

local function unboxStep()
	local root = getRoot()
	if not root then return end
	local prompt, pos = findUnboxPrompt()
	if prompt and pos then
		root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
		task.wait(0.2)
		if prompt.Parent then firePrompt(prompt) end
		task.wait(0.4)
	end
end

------------------------------------------------------------
-- Auto Pen Upgrade / Auto Index
------------------------------------------------------------
local function penStep()
	local plot = plotModel()
	local sign = plot and plot:FindFirstChild("UpgradeSign")
	local board = sign and sign:FindFirstChild("Board")
	local prompt = board and board:FindFirstChild("UpgradePrompt")
	if not (prompt and prompt:IsA("ProximityPrompt")) then return end

	local root = getRoot()
	if root then
		local pos = promptPos(prompt)
		if pos then
			root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
		else
			local base = board:FindFirstChildWhichIsA("BasePart")
			if base then root.CFrame = base.CFrame + Vector3.new(0, 3, 0) end
		end
		task.wait(0.3)
	end
	firePrompt(prompt)
	if R.PenPanel then pcall(function() R.PenPanel:InvokeServer("Upgrade") end) end
	task.wait(1)
end

local function indexStep()
	if not R.ClaimIndex then task.wait(3) return end
	local ok, res = pcall(function() return R.ClaimIndex:InvokeServer() end)
	task.wait((ok and res) and 10 or 3)
end

------------------------------------------------------------
-- Service-Loops (je Funktion ein Loop, gesteuert über die Schalter)
------------------------------------------------------------
local function loop(flag, step, waitTime)
	task.spawn(function()
		while instance.alive do
			if C[flag] then
				local ok, err = pcall(step)
				if not ok then warn("[SAP] " .. flag .. ": " .. tostring(err)) task.wait(1) end
			end
			task.wait(waitTime)
		end
	end)
end

loop("autoSteal",      stealStep, 0.1)
loop("autoSell",       sellStep,  1)
loop("autoTrain",      trainStep, 1)
loop("autoUnbox",      unboxStep, 1)
loop("autoPenUpgrade", penStep,   2)
loop("autoIndex",      indexStep, 0.1)

local function equipBest()
	if not R.EquipWeapon then notify("EquipWeapon-Remote nicht gefunden", 3) return end
	pcall(function() R.EquipWeapon:InvokeServer("best") end)
	notify("Beste Items ausgerüstet", 3)
end

------------------------------------------------------------
-- Config speichern / laden
------------------------------------------------------------
local CFG_FIELDS = {
	"autoSteal", "autoSell", "autoTrain", "autoUnbox", "autoPenUpgrade", "autoIndex",
	"zoneId", "zoneName", "sellTarget",
}

local function saveConfig(silent)
	if not hasFileIO then
		if silent ~= true then notify("Dateizugriff nicht verfügbar", 3) end
		return
	end
	local data = {}
	for _, f in ipairs(CFG_FIELDS) do data[f] = C[f] end
	local ok = pcall(function() writefile(CFG_FILE, HttpSvc:JSONEncode(data)) end)
	if silent ~= true then
		notify(ok and "SAP: Config gespeichert" or "SAP: Speichern fehlgeschlagen", 3)
	end
end

local function loadConfig()
	if not (hasFileIO and isfile(CFG_FILE)) then notify("Keine Config gefunden", 3) return end
	local ok, data = pcall(function() return HttpSvc:JSONDecode(readfile(CFG_FILE)) end)
	if not (ok and type(data) == "table") then notify("Config ungültig", 3) return end
	for _, f in ipairs(CFG_FIELDS) do
		if data[f] ~= nil then C[f] = data[f] end
	end
	notify("SAP: Config geladen (Script neu ausführen, um die UI zu aktualisieren)", 5)
end

------------------------------------------------------------
-- UI (MinekralexHub-Tab)
------------------------------------------------------------
local tab = Hub:CreateTab(TAB_NAME)

local function bindBox(label, field, nameField)
	local box
	box = tab:AddTextbox(label, "z.B. K", function(text)
		local t = (tostring(text or ""):gsub("%s+", ""))
		local k = resolveKey(t, nil) or resolveKey(t:upper(), nil)
		if k then
			C[field], C[nameField] = k, k.Name
			saveBinds(currentBindMap())
		else
			notify("Ungültige Taste: " .. t, 3)
		end
		box:Set(C[nameField])
	end)
	box:Set(C[nameField])
	return box
end

local function pickBox(label, list, field, onPick)
	local box
	box = tab:AddTextbox(label, table.concat(list, " / "):sub(1, 40), function(text)
		local t = tostring(text or ""):match("^%s*(.-)%s*$")
		local hit
		for _, v in ipairs(list) do
			if v:lower() == t:lower() then hit = v break end
		end
		if hit then
			C[field] = hit
			if onPick then onPick(hit) end
		else
			notify("Ungültig: " .. t .. "  (" .. table.concat(list, ", "):sub(1, 150) .. ")", 6)
		end
		box:Set(C[field])
	end)
	box:Set(C[field])
	return box
end

local stealT, sellT, trainT

tab:AddSection("Auto Farm")
stealT = tab:AddToggle("Auto Steal", C.autoSteal, function(v)
	C.autoSteal = v
	if v then notify("Auto Steal: Zone " .. C.zoneName, 3) end
end)
pickBox("Zone", zoneNames(), "zoneName", function(name)
	C.zoneId = zoneIdByName(name) or 1
end)
tab:AddButton("Zonen anzeigen", function() notify(table.concat(zoneNames(), ", "), 10) end)
sellT = tab:AddToggle("Auto Sell (alles)", C.autoSell, function(v) C.autoSell = v end)
pickBox("Verkaufsziel", { "Box", "PC" }, "sellTarget")
trainT = tab:AddToggle("Auto Train (Treadmill)", C.autoTrain, function(v) C.autoTrain = v end)
tab:AddButton("Beste Items ausrüsten", equipBest)
bindBox("Steal-Taste", "stealKey", "stealKeyName")
bindBox("Sell-Taste", "sellKey", "sellKeyName")
bindBox("Train-Taste", "trainKey", "trainKeyName")

tab:AddSection("Upgrades & Belohnungen")
tab:AddToggle("Auto Unbox", C.autoUnbox, function(v) C.autoUnbox = v end)
tab:AddToggle("Auto Pen Upgrade", C.autoPenUpgrade, function(v) C.autoPenUpgrade = v end)
tab:AddToggle("Auto Index Claim", C.autoIndex, function(v) C.autoIndex = v end)

tab:AddSection("Config")
tab:AddToggle("Auto Save Config", C.autoSave, function(v) C.autoSave = v end)
tab:AddButton("Config speichern", function() saveConfig() end)
tab:AddButton("Config laden", loadConfig)

tab:AddSection("SAP")
tab:AddButton("Modul entladen", function()
	C.autoSteal, C.autoSell, C.autoTrain = false, false, false
	C.autoUnbox, C.autoPenUpgrade, C.autoIndex = false, false, false
	destroyInstance(instance)
	if G.SAP_Instance == instance then G.SAP_Instance = nil end
	notify("SAP entladen", 3)
end)

------------------------------------------------------------
-- Tastatur-Eingaben
------------------------------------------------------------
addConn(UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	local kc = input.KeyCode
	if kc == C.stealKey then
		stealT:Set(not stealT:Get())
	elseif kc == C.sellKey then
		sellT:Set(not sellT:Get())
	elseif kc == C.trainKey then
		trainT:Set(not trainT:Get())
	end
end))

-- Auto-Save alle 30 s
task.spawn(function()
	while instance.alive do
		task.wait(30)
		if C.autoSave and instance.alive then pcall(saveConfig, true) end
	end
end)

notify("SAP geladen", 4)
