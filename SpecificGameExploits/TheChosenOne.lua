if not game:IsLoaded() then game.Loaded:Wait() end

local cloneref      = cloneref      or function(i) return i end
local clonefunction = clonefunction or function(f) return f end

local G = (getgenv and getgenv()) or _G

local Hub = G.MinekralexHub
if not Hub then
	return warn("[TheChosenOne] MinekralexHub nicht gefunden. Lade das Script über das Modul 'Game Exploits'.")
end

local Players  = cloneref(game:GetService("Players"))
local RunSvc   = cloneref(game:GetService("RunService"))
local HttpSvc  = cloneref(game:GetService("HttpService"))
local UIS      = cloneref(game:GetService("UserInputService"))
local RS       = cloneref(game:GetService("ReplicatedStorage"))
local plr      = Players.LocalPlayer

local TAB_NAME = "The Chosen One"

------------------------------------------------------------
-- Aufräumen (auch bei erneutem Ausführen)
------------------------------------------------------------
local function destroyInstance(inst)
	if type(inst) ~= "table" then return end
	inst.alive = false
	inst.gen = (inst.gen or 0) + 1
	if inst.connections then
		for _, c in ipairs(inst.connections) do pcall(function() c:Disconnect() end) end
	end
	if inst.created then
		for _, o in ipairs(inst.created) do pcall(function() o:Destroy() end) end
	end
	if inst.tabName then
		pcall(function() Hub:RemoveTab(inst.tabName) end)
	end
end

if G.TCO_Instance then
	destroyInstance(G.TCO_Instance)
	G.TCO_Instance = nil
end

if not Hub._tcoWrapped then
	Hub._tcoWrapped = true
	local origDestroy = Hub.Destroy
	Hub.Destroy = function(self, ...)
		destroyInstance(G.TCO_Instance)
		G.TCO_Instance = nil
		return origDestroy(self, ...)
	end
end

------------------------------------------------------------
-- Tastenbelegung (Datei)
------------------------------------------------------------
local BIND_FILE = "TheChosenOne_KeyBinds.txt"
local CFG_FILE  = "TheChosenOne_Config.txt"
local hasFileIO = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

local function resolveKey(name, fallback)
	if type(name) ~= "string" or name == "" then return fallback end
	local ok, k = pcall(function() return Enum.KeyCode[name] end)
	if ok and typeof(k) == "EnumItem" then return k end
	return fallback
end

local BIND_DEFS = {
	{ key = "FlingBind", default = Enum.KeyCode.K },
	{ key = "AuraBind",  default = Enum.KeyCode.J },
}

local function loadBinds()
	local result = {}
	for _, def in ipairs(BIND_DEFS) do result[def.key] = def.default end
	if hasFileIO then
		if not isfile(BIND_FILE) then
			local lines = {}
			for _, def in ipairs(BIND_DEFS) do table.insert(lines, def.key .. "=" .. def.default.Name) end
			pcall(writefile, BIND_FILE, table.concat(lines, "\n") .. "\n")
		else
			local okC, content = pcall(readfile, BIND_FILE)
			if okC and type(content) == "string" then
				for line in content:gmatch("[^\r\n]+") do
					local k, v = line:match("^%s*(%w+)%s*=%s*([%w_]+)%s*$")
					if k and v and result[k] then result[k] = resolveKey(v, result[k]) end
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
		table.insert(lines, def.key .. "=" .. (typeof(k) == "EnumItem" and k.Name or def.default.Name))
	end
	pcall(writefile, BIND_FILE, table.concat(lines, "\n") .. "\n")
end

local loaded = loadBinds()

------------------------------------------------------------
-- GEFAHRENZONE: Erlaubte Ziele für Griefing-Features
-- Jede griefingfähige Funktion ruft isAllowedTarget(player) auf und bricht
-- ab, wenn das Ergebnis false ist. Trag hier deinen 2. Account ein.
------------------------------------------------------------
local ALLOWED_TARGETS = {
	"The_JoCraft3",
	-- "WeitererName",
}

-- Gibt true zurück, wenn "player" dein 2. Account (oder ein eingetragener
-- Account) ist, und false für jeden anderen Spieler (inkl. dich selbst).
local function isAllowedTarget(player)
	if not player or player == plr then return false end
	for _, name in ipairs(ALLOWED_TARGETS) do
		if player.Name == name then return true end
	end
	return false
end

-- Für Features, die statt eines Players einen Build-Besitzernamen
-- (workspace.Bricks.<Name>) oder einen Spielernamen als String bekommen.
local function isAllowedTargetName(name)
	if not name or name == "" then return false end
	if name == plr.Name then return false end
	for _, n in ipairs(ALLOWED_TARGETS) do
		if n == name then return true end
	end
	return false
end

local function notifyBlocked()
	Hub:Notify("Ziel nicht erlaubt (kein eingetragener Account)", 3)
end

------------------------------------------------------------
-- Einstellungen (bleiben beim erneuten Ausführen erhalten)
------------------------------------------------------------
G.TCO = G.TCO or {}
local C = G.TCO

C.autoSave     = C.autoSave == true
C.selTarget    = type(C.selTarget) == "string" and C.selTarget or ""
C.auraRange    = tonumber(C.auraRange) or 35
C.flyspeed     = tonumber(C.flyspeed)  or 50
C.flingKey = (typeof(C.flingKey) == "EnumItem") and C.flingKey or loaded.FlingBind
C.auraKey  = (typeof(C.auraKey)  == "EnumItem") and C.auraKey  or loaded.AuraBind
C.flingKeyName, C.auraKeyName = C.flingKey.Name, C.auraKey.Name

local function currentBindMap()
	return { FlingBind = C.flingKey, AuraBind = C.auraKey }
end

local instance = {
	connections = {},
	created     = {},
	alive       = true,
	tabName     = TAB_NAME,
	gen         = 0,
}
G.TCO_Instance = instance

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
local function getHum()
	local char = plr.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function getSelected()
	if C.selTarget == "" then return nil end
	return Players:FindFirstChild(C.selTarget)
end

local function playerNames()
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr then table.insert(out, p.Name) end
	end
	return out
end

local function sendChat(msg)
	pcall(function()
		local tcs = game:GetService("TextChatService")
		if tcs.ChatVersion == Enum.ChatVersion.TextChatService then
			local ch = tcs.TextChannels and tcs.TextChannels:FindFirstChild("RBXGeneral")
			if ch then ch:SendAsync(msg) return end
		end
		local ev = RS:FindFirstChild("DefaultChatSystemChatEvents")
		if ev and ev:FindFirstChild("SayMessageRequest") then
			ev.SayMessageRequest:FireServer(msg, "All")
		end
	end)
end

------------------------------------------------------------
-- Build-Werkzeuge (Delete/Build/Sign/Paint) ansprechen
------------------------------------------------------------
local toolRemoteCache, toolRemoteAt = {}, {}

local function findToolAny(toolName)
	local char, bag = getChar(), plr:FindFirstChild("Backpack")
	local t = char and char:FindFirstChild(toolName)
	if t then return t end
	return bag and bag:FindFirstChild(toolName)
end

local function fireToolRemote(toolName, ...)
	local char, bag = getChar(), plr:FindFirstChild("Backpack")
	if not (char and bag) then return false end
	local now = tick()
	local cache, at = toolRemoteCache[toolName], toolRemoteAt[toolName] or 0
	local tool = findToolAny(toolName)
	if not tool then return false end
	if (not cache) or (now - at > 3) then
		pcall(function() if tool.Parent == bag then tool.Parent = char task.wait() end end)
		tool = findToolAny(toolName) or tool
		cache = {
			inv = tool and tool:FindFirstChild("origevent"),
			ev  = tool and tool:FindFirstChild("Script") and tool.Script:FindFirstChild("Event"),
		}
		toolRemoteCache[toolName], toolRemoteAt[toolName] = cache, now
		pcall(function()
			local t2 = findToolAny(toolName)
			if t2 and t2.Parent == char then t2.Parent = bag end
		end)
	end
	if not (cache.inv or cache.ev) then toolRemoteCache[toolName] = nil return false end
	local args = { ... }
	return pcall(function()
		if cache.inv then cache.inv:Invoke(table.unpack(args)) else cache.ev:FireServer(table.unpack(args)) end
	end)
end

local function fireBuildAt(pos, sizeMode)
	if not findToolAny("Build") then return false end
	return fireToolRemote("Build", workspace.Terrain, Enum.NormalId.Top, pos, sizeMode or "detailed")
end

local function fireSignAt(pos)
	if not findToolAny("Sign") then return false end
	return fireToolRemote("Sign", workspace.Terrain, Enum.NormalId.Top, pos, "normal")
end

local function fireDelete(part)
	if not part or not part.Parent then return false end
	local hrp = getRoot()
	return fireToolRemote("Delete", part, hrp and hrp.Position or part.Position)
end

local function fireDeleteBurst(parts, limit)
	if not parts or #parts == 0 then return 0 end
	local count = 0
	for i, part in ipairs(parts) do
		if limit and count >= limit then break end
		if part.Parent and fireDelete(part) then count = count + 1 end
		if count > 0 and count % 12 == 0 then task.wait() end
	end
	return count
end

------------------------------------------------------------
-- Build-Besitzer (workspace.Bricks.<Name>) ermitteln
------------------------------------------------------------
local function ownerKey(part)
	local bricks = workspace:FindFirstChild("Bricks")
	local folder = part.Parent
	while folder and folder ~= workspace do
		if folder.Parent == bricks then return folder.Name end
		folder = folder.Parent
	end
	return nil
end

local function findBuildFolder(name)
	local bricks = workspace:FindFirstChild("Bricks")
	return bricks and bricks:FindFirstChild(name)
end

local function ownerList()
	local out = {}
	local bricks = workspace:FindFirstChild("Bricks")
	if bricks then
		for _, f in ipairs(bricks:GetChildren()) do
			if f.Name ~= plr.Name and #f:GetChildren() > 0 then table.insert(out, f.Name) end
		end
	end
	table.sort(out)
	return out
end

------------------------------------------------------------
-- Auswahl-Textboxen (wie bei den anderen Modulen)
------------------------------------------------------------
local function pickBox(tab, label, list, field, onPick)
	local box
	box = tab:AddTextbox(label, table.concat(list, " / "):sub(1, 40), function(text)
		local t = tostring(text or ""):match("^%s*(.-)%s*$")
		local hit
		for _, v in ipairs(list) do if v:lower() == t:lower() then hit = v break end end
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

------------------------------------------------------------
-- UI
------------------------------------------------------------
local tab = Hub:CreateTab(TAB_NAME)

------------------------------------------------------------
-- Ziel wählen
------------------------------------------------------------
tab:AddSection("Ziel")
pickBox(tab, "Spieler", playerNames(), "selTarget")
tab:AddButton("Spielerliste anzeigen", function() notify(table.concat(playerNames(), ", "), 8) end)
tab:AddSlider("Aura-Reichweite", 5, 150, C.auraRange, function(v) C.auraRange = v end, 5)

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

------------------------------------------------------------
-- Fling-Funktionen (alle über isAllowedTarget gegated)
------------------------------------------------------------
local function flingHold(targetHRP, durationSec)
	durationSec = durationSec or 0
	local t0 = tick()
	repeat
		pcall(function()
			local my = getRoot()
			if not my or not targetHRP or not targetHRP.Parent then return end
			my.CFrame = targetHRP.CFrame
			local v = Vector3.new((math.random() - 0.5) * 3e4, 3e4, (math.random() - 0.5) * 3e4)
			targetHRP.AssemblyLinearVelocity = v
			pcall(function() targetHRP.Velocity = v end)
		end)
		task.wait()
	until durationSec <= 0 or (tick() - t0) >= durationSec
end

local function softReturnHome(homeCF)
	if not homeCF then return end
	local my = getRoot()
	if my then
		my.AssemblyLinearVelocity = Vector3.zero
		my.CFrame = homeCF
	end
end

tab:AddSection("Fling")

tab:AddButton("Fling once (ausgewählt)", function()
	local p = getSelected()
	if not isAllowedTarget(p) then notifyBlocked() return end
	local th = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if not th then notify("Kein Charakter", 3) return end
	local home = getRoot() and getRoot().CFrame
	task.spawn(function() flingHold(th, 5); softReturnHome(home) end)
end)

local flingT = tab:AddToggle("Loop Fling (ausgewählt)", false, function(v)
	instance.gen = instance.gen + 1
	local gen = instance.gen
	if not v then return end
	local p = getSelected()
	if not isAllowedTarget(p) then notifyBlocked() flingT:Set(false) return end
	local home = getRoot() and getRoot().CFrame
	task.spawn(function()
		while instance.alive and instance.gen == gen do
			local target = getSelected()
			if isAllowedTarget(target) then -- Prüfung bei jedem Durchlauf
				local th = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
				if th then flingHold(th) end
			else
				break
			end
			task.wait()
		end
		softReturnHome(home)
	end)
end)

tab:AddButton("Kill Fling (ausgewählt, 5s)", function()
	local p = getSelected()
	if not isAllowedTarget(p) then notifyBlocked() return end
	local th = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if not th then notify("Kein Charakter", 3) return end
	local home = getRoot() and getRoot().CFrame
	task.spawn(function()
		local t0 = tick()
		while tick() - t0 < 5 do
			if not isAllowedTarget(getSelected()) then break end -- Prüfung bei jedem Durchlauf
			pcall(function()
				local my = getRoot()
				if not my or not th.Parent then return end
				local char = getChar()
				if char then for _, part in ipairs(char:GetDescendants()) do if part:IsA("BasePart") then part.CanCollide = false end end end
				my.CFrame = th.CFrame * CFrame.new(0, 0, 1)
				local v = Vector3.new((math.random() - 0.5) * 2e3, -8e3 - math.random() * 2e3, (math.random() - 0.5) * 2e3)
				th.AssemblyLinearVelocity = v
				pcall(function() th.Velocity = v end)
			end)
			task.wait()
		end
		softReturnHome(home)
	end)
end)

tab:AddButton("Fling Aura (um dich, 10s)", function()
	local home = getRoot() and getRoot().CFrame
	task.spawn(function()
		local t0 = tick()
		while tick() - t0 < 10 and instance.alive do
			pcall(function()
				local my = getRoot()
				if not my then return end
				for _, other in ipairs(Players:GetPlayers()) do
					if isAllowedTarget(other) and other.Character then -- Prüfung je Ziel
						local oh = other.Character:FindFirstChild("HumanoidRootPart")
						if oh and (oh.Position - my.Position).Magnitude <= C.auraRange then
							local v = Vector3.new((math.random() - 0.5) * 3e4, 3e4, (math.random() - 0.5) * 3e4)
							oh.AssemblyLinearVelocity = v
							pcall(function() oh.Velocity = v end)
						end
					end
				end
			end)
			task.wait(0.08)
		end
	end)
end)

bindBox("Fling-Taste (Fling once)", "flingKey", "flingKeyName")

------------------------------------------------------------
-- Chat-Abuse (Enlighten-Befehle), über isAllowedTarget gegated
------------------------------------------------------------
tab:AddSection("Chat-Abuse")

local abuseBusy = false
local function runAbuseOn(player)
	local cmds = {
		";mute " .. player.Name, ";glitch " .. player.Name, ";freeze " .. player.Name,
		";blind " .. player.Name, ";dumb " .. player.Name,
	}
	for _, cmd in ipairs(cmds) do
		if not isAllowedTarget(player) then break end -- Prüfung bei jedem Befehl
		sendChat(cmd)
		task.wait(1)
	end
end

tab:AddButton("Abuse (ausgewählt)", function()
	local p = getSelected()
	if not isAllowedTarget(p) then notifyBlocked() return end
	if abuseBusy then notify("Läuft bereits", 2) return end
	abuseBusy = true
	task.spawn(function() runAbuseOn(p) abuseBusy = false end)
end)

tab:AddButton("Chat: freeze", function()
	local p = getSelected()
	if not isAllowedTarget(p) then notifyBlocked() return end
	sendChat("freeze " .. p.Name)
end)
tab:AddButton("Chat: reset", function()
	local p = getSelected()
	if not isAllowedTarget(p) then notifyBlocked() return end
	sendChat("reset " .. p.Name)
end)

------------------------------------------------------------
-- Build-Grief: Build/Sign/Paint-Aura + Delete-Aura gegen ein Ziel
-- (Ziel = Besitzername des Build-Ordners workspace.Bricks.<Name>)
------------------------------------------------------------
tab:AddSection("Build-Grief (gegen Ziel-Build)")

pickBox(tab, "Build-Besitzer", ownerList(), "buildOwner")
tab:AddButton("Besitzerliste anzeigen", function() notify(table.concat(ownerList(), ", "), 8) end)

local buildAuraT
buildAuraT = tab:AddToggle("Build Aura auf Ziel-Build", false, function(v)
	instance.gen = instance.gen + 1
	local gen = instance.gen
	if not v then return end
	if not isAllowedTargetName(C.buildOwner) then notifyBlocked() buildAuraT:Set(false) return end
	task.spawn(function()
		while instance.alive and instance.gen == gen do
			if not isAllowedTargetName(C.buildOwner) then break end -- Prüfung bei jedem Durchlauf
			local folder = findBuildFolder(C.buildOwner)
			if folder then
				local p = folder:FindFirstChildWhichIsA("BasePart", true)
				local pos = p and p.Position or Vector3.new()
				pcall(function() fireBuildAt(pos + Vector3.new(math.random(-4, 4), 2, math.random(-4, 4))) end)
			end
			task.wait(0.1)
		end
	end)
end)

local deleteAuraT
deleteAuraT = tab:AddToggle("Delete Aura auf Ziel-Build", false, function(v)
	instance.gen = instance.gen + 1
	local gen = instance.gen
	if not v then return end
	if not isAllowedTargetName(C.buildOwner) then notifyBlocked() deleteAuraT:Set(false) return end
	task.spawn(function()
		while instance.alive and instance.gen == gen do
			if not isAllowedTargetName(C.buildOwner) then break end -- Prüfung bei jedem Durchlauf
			local folder = findBuildFolder(C.buildOwner)
			if folder then
				local parts = {}
				for _, part in ipairs(folder:GetChildren()) do
					if part:IsA("BasePart") then table.insert(parts, part) end
				end
				fireDeleteBurst(parts, 36)
			end
			task.wait(0.1)
		end
	end)
end)

tab:AddButton("Ziel-Build einmal wipen", function()
	if not isAllowedTargetName(C.buildOwner) then notifyBlocked() return end
	local folder = findBuildFolder(C.buildOwner)
	if not folder then notify("Build nicht gefunden", 3) return end
	local parts = {}
	for _, part in ipairs(folder:GetChildren()) do
		if part:IsA("BasePart") then table.insert(parts, part) end
	end
	local n = fireDeleteBurst(parts)
	notify("Gelöscht: " .. n, 3)
end)

------------------------------------------------------------
-- Jail Aura (sperrt den nächsten erlaubten Spieler ein)
------------------------------------------------------------
tab:AddSection("Jail Aura")

local jailT
jailT = tab:AddToggle("Jail Aura", false, function(v)
	instance.gen = instance.gen + 1
	local gen = instance.gen
	if not v then return end
	task.spawn(function()
		while instance.alive and instance.gen == gen do
			local myHrp = getRoot()
			local best, bestPlayer, bd = nil, nil, C.auraRange
			if myHrp then
				for _, p in ipairs(Players:GetPlayers()) do
					if isAllowedTarget(p) and p.Character then -- Prüfung je Kandidat
						local h = p.Character:FindFirstChild("HumanoidRootPart")
						if h then
							local d = (h.Position - myHrp.Position).Magnitude
							if d < bd then best, bestPlayer, bd = h, p, d end
						end
					end
				end
			end
			if best and bestPlayer and isAllowedTarget(bestPlayer) and findToolAny("Build") then -- Prüfung direkt vor dem Bauen
				local b = best.Position
				local half = 2
				for _, off in ipairs({
					Vector3.new(0, -half - 0.5, 0), Vector3.new(half, 0, 0), Vector3.new(-half, 0, 0),
					Vector3.new(0, 0, half), Vector3.new(0, 0, -half), Vector3.new(0, half + 0.5, 0),
				}) do
					if not isAllowedTarget(bestPlayer) then break end -- Prüfung bei jedem Block
					pcall(function() fireBuildAt(b + off, "detailed") end)
				end
			end
			task.wait(0.3)
		end
	end)
end)

------------------------------------------------------------
-- Join-Aktionen (Fling bei neuem Spieler, nur erlaubte Ziele)
------------------------------------------------------------
tab:AddSection("Beim Beitritt")
local joinFlingT = tab:AddToggle("Neuen erlaubten Account flingen (5s)", false, function(v) C.joinFling = v end)
addConn(Players.PlayerAdded:Connect(function(p)
	if not C.joinFling then return end
	task.wait(1)
	if not isAllowedTarget(p) then return end -- Prüfung vor dem Fling
	local home = getRoot() and getRoot().CFrame
	task.spawn(function()
		local t0 = tick()
		while tick() - t0 < 5 do
			if not isAllowedTarget(p) then break end -- Prüfung bei jedem Durchlauf
			local th = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if th then flingHold(th, 0.2) end
			task.wait()
		end
		softReturnHome(home)
	end)
end))

------------------------------------------------------------
-- Config speichern / laden
------------------------------------------------------------
local CFG_FIELDS = { "selTarget", "auraRange", "flyspeed", "buildOwner", "joinFling" }

local function saveConfig(silent)
	if not hasFileIO then
		if silent ~= true then notify("Dateizugriff nicht verfügbar", 3) end
		return
	end
	local data = {}
	for _, f in ipairs(CFG_FIELDS) do data[f] = C[f] end
	local ok = pcall(function() writefile(CFG_FILE, HttpSvc:JSONEncode(data)) end)
	if silent ~= true then notify(ok and "The Chosen One: Config gespeichert" or "Speichern fehlgeschlagen", 3) end
end

local function loadConfig()
	if not (hasFileIO and isfile(CFG_FILE)) then notify("Keine Config gefunden", 3) return end
	local ok, data = pcall(function() return HttpSvc:JSONDecode(readfile(CFG_FILE)) end)
	if not (ok and type(data) == "table") then notify("Config ungültig", 3) return end
	for _, f in ipairs(CFG_FIELDS) do if data[f] ~= nil then C[f] = data[f] end end
	notify("The Chosen One: Config geladen (Script neu ausführen, um die UI zu aktualisieren)", 5)
end

tab:AddSection("Config")
tab:AddToggle("Auto Save Config", C.autoSave, function(v) C.autoSave = v end)
tab:AddButton("Config speichern", function() saveConfig() end)
tab:AddButton("Config laden", loadConfig)

tab:AddSection("The Chosen One")
tab:AddButton("Erlaubte Ziele anzeigen", function() notify(table.concat(ALLOWED_TARGETS, ", "), 6) end)
tab:AddButton("Modul entladen", function()
	flingT:Set(false); buildAuraT:Set(false); deleteAuraT:Set(false); jailT:Set(false)
	destroyInstance(instance)
	if G.TCO_Instance == instance then G.TCO_Instance = nil end
	notify("The Chosen One entladen", 3)
end)

------------------------------------------------------------
-- Tastatur-Eingaben
------------------------------------------------------------
addConn(UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == C.flingKey then
		local p = getSelected()
		if isAllowedTarget(p) then
			local th = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if th then task.spawn(flingHold, th, 1) end
		else
			notifyBlocked()
		end
	elseif input.KeyCode == C.auraKey then
		flingT:Set(not flingT:Get())
	end
end))

-- Auto-Save alle 30 s
task.spawn(function()
	while instance.alive do
		task.wait(30)
		if C.autoSave and instance.alive then pcall(saveConfig, true) end
	end
end)

notify("The Chosen One geladen", 4)
