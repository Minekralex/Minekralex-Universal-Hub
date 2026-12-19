if not game:IsLoaded() then game.Loaded:Wait() end

local cloneref      = cloneref      or function(i) return i end
local clonefunction = clonefunction or function(f) return f end

local G = (getgenv and getgenv()) or _G

local Hub = G.MinekralexHub
if not Hub then
	return warn("[BuildABoat] MinekralexHub nicht gefunden. Lade das Script über das Modul 'Game Exploits'.")
end

local Players  = cloneref(game:GetService("Players"))
local HttpSvc  = cloneref(game:GetService("HttpService"))
local UIS      = cloneref(game:GetService("UserInputService"))
local plr      = Players.LocalPlayer

local TAB_NAME = "Build A Boat"

local shopRemote = workspace:WaitForChild("ItemBoughtFromShop", 15)
if not shopRemote then
	return warn("[BuildABoat] workspace.ItemBoughtFromShop nicht gefunden – falsches Spiel oder noch nicht geladen.")
end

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

if G.BABFT_Instance then
	destroyInstance(G.BABFT_Instance)
	G.BABFT_Instance = nil
end

-- Beim Entladen des gesamten Hubs mit aufräumen (nur einmal einhängen)
if not Hub._babftWrapped then
	Hub._babftWrapped = true
	local origDestroy = Hub.Destroy
	Hub.Destroy = function(self, ...)
		destroyInstance(G.BABFT_Instance)
		G.BABFT_Instance = nil
		return origDestroy(self, ...)
	end
end

------------------------------------------------------------
-- Tastenbelegung (Datei)
------------------------------------------------------------
local BIND_FILE = "BuildABoat_KeyBinds.txt"
local CFG_FILE  = "BuildABoat_Config.txt"
local hasFileIO = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

local function resolveKey(name, fallback)
	if type(name) ~= "string" or name == "" then return fallback end
	local ok, k = pcall(function() return Enum.KeyCode[name] end)
	if ok and typeof(k) == "EnumItem" then return k end
	return fallback
end

local BIND_DEFS = {
	{ key = "BuyBind", default = Enum.KeyCode.K },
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
-- Einstellungen (bleiben beim erneuten Ausführen erhalten)
------------------------------------------------------------
G.BABFT = G.BABFT or {}
local C = G.BABFT

C.autoBuy       = C.autoBuy       == true
C.removeEffects = C.removeEffects ~= false
C.autoSave      = C.autoSave      == true
C.item          = type(C.item) == "string" and C.item ~= "" and C.item or "Winter Chest"
C.amount        = tonumber(C.amount) or 6
C.delay         = tonumber(C.delay)  or 0      -- Sekunden zwischen Käufen (0 = jeder Frame)
C.buyKey = (typeof(C.buyKey) == "EnumItem") and C.buyKey or loaded.BuyBind
C.buyKeyName = C.buyKey.Name

local function currentBindMap()
	return { BuyBind = C.buyKey }
end

local instance = {
	connections = {},
	alive       = true,
	tabName     = TAB_NAME,
	purchases   = 0,
}
G.BABFT_Instance = instance

local function addConn(c) table.insert(instance.connections, c); return c end
local function notify(text, dur) Hub:Notify(text, dur or 3) end

------------------------------------------------------------
-- Kauf-Effekte entfernen (wie im Original)
-- Hinweis: Zerstörte Scripts kommen erst nach einem Rejoin zurück.
------------------------------------------------------------
local function removeGainedScript()
	local gui = plr.PlayerGui:FindFirstChild("ItemGained")
	local scr = gui and gui:FindFirstChild("LocalScript", true)
	if scr then pcall(function() scr:Destroy() end) end
end

local function shouldRemove(obj)
	if obj.Name == "NoChestAnimation" then return true end
	local parent = obj.Parent
	return obj:IsA("LocalScript") and parent ~= nil and parent.Name == "DisplayGainedItem"
end

if C.removeEffects then removeGainedScript() end

addConn(plr.PlayerGui.DescendantAdded:Connect(function(obj)
	if not C.removeEffects then return end
	if shouldRemove(obj) then
		task.defer(function() pcall(function() obj:Destroy() end) end)
	end
end))

------------------------------------------------------------
-- Auto Buy
------------------------------------------------------------
task.spawn(function()
	while instance.alive do
		if C.autoBuy then
			-- pcall, weil der Server bei jedem Kauf einen Fehler werfen kann
			local ok = pcall(function() return shopRemote:InvokeServer(C.item, C.amount) end)
			if ok then instance.purchases = instance.purchases + 1 end
			if C.delay > 0 then task.wait(C.delay) else task.wait() end
		else
			task.wait(0.2)
		end
	end
end)

------------------------------------------------------------
-- Config speichern / laden
------------------------------------------------------------
local CFG_FIELDS = { "autoBuy", "removeEffects", "item", "amount", "delay" }

local function saveConfig(silent)
	if not hasFileIO then
		if silent ~= true then notify("Dateizugriff nicht verfügbar", 3) end
		return
	end
	local data = {}
	for _, f in ipairs(CFG_FIELDS) do data[f] = C[f] end
	local ok = pcall(function() writefile(CFG_FILE, HttpSvc:JSONEncode(data)) end)
	if silent ~= true then
		notify(ok and "Build A Boat: Config gespeichert" or "Speichern fehlgeschlagen", 3)
	end
end

local function loadConfig()
	if not (hasFileIO and isfile(CFG_FILE)) then notify("Keine Config gefunden", 3) return end
	local ok, data = pcall(function() return HttpSvc:JSONDecode(readfile(CFG_FILE)) end)
	if not (ok and type(data) == "table") then notify("Config ungültig", 3) return end
	for _, f in ipairs(CFG_FIELDS) do
		if data[f] ~= nil then C[f] = data[f] end
	end
	notify("Build A Boat: Config geladen (Script neu ausführen, um die UI zu aktualisieren)", 5)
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

local buyT

tab:AddSection("Auto Buy Chests")
buyT = tab:AddToggle("Auto Buy", C.autoBuy, function(v) C.autoBuy = v end)
tab:AddTextbox("Item-Name", "z.B. Winter Chest", function(text)
	local t = tostring(text or ""):match("^%s*(.-)%s*$")
	if t ~= "" then C.item = t end
end):Set(C.item)
tab:AddSlider("Menge pro Kauf", 1, 100, C.amount, function(v) C.amount = v end, 1)
tab:AddSlider("Pause zwischen Käufen (s)", 0, 5, C.delay, function(v) C.delay = v end, 0.1)
tab:AddButton("Käufe anzeigen", function()
	notify("Erfolgreiche Anfragen: " .. instance.purchases, 4)
end)
bindBox("Kauf-Taste", "buyKey", "buyKeyName")

tab:AddSection("Effekte")
tab:AddToggle("Kauf-Effekte entfernen", C.removeEffects, function(v)
	C.removeEffects = v
	if v then removeGainedScript() end
end)

tab:AddSection("Config")
tab:AddToggle("Auto Save Config", C.autoSave, function(v) C.autoSave = v end)
tab:AddButton("Config speichern", function() saveConfig() end)
tab:AddButton("Config laden", loadConfig)

tab:AddSection("Build A Boat For Treasure")
tab:AddButton("Modul entladen", function()
	C.autoBuy = false
	destroyInstance(instance)
	if G.BABFT_Instance == instance then G.BABFT_Instance = nil end
	notify("Build A Boat entladen", 3)
end)

------------------------------------------------------------
-- Tastatur-Eingaben
------------------------------------------------------------
addConn(UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == C.buyKey then
		buyT:Set(not buyT:Get())
	end
end))

-- Auto-Save alle 30 s
task.spawn(function()
	while instance.alive do
		task.wait(30)
		if C.autoSave and instance.alive then pcall(saveConfig, true) end
	end
end)

notify("Build A Boat geladen", 4)
