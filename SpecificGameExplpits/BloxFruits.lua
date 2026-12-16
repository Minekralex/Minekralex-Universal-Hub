if not game:IsLoaded() then game.Loaded:Wait() end

local cloneref      = cloneref      or function(i) return i end
local clonefunction = clonefunction or function(f) return f end

local G = (getgenv and getgenv()) or _G

local Hub = G.MinekralexHub
if not Hub then
	return warn("[BloxFruits] MinekralexHub nicht gefunden. Lade das Script über das Modul 'Game Exploits'.")
end

local PID    = game.PlaceId
local World1 = PID == 2753915549
local World2 = PID == 4442272183
local World3 = PID == 7449423635
if not (World1 or World2 or World3) then
	return warn("[BloxFruits] Dieses Modul läuft nur in Blox Fruits (Sea 1-3).")
end

local Players        = cloneref(game:GetService("Players"))
local TweenService   = cloneref(game:GetService("TweenService"))
local RunSvc         = cloneref(game:GetService("RunService"))
local TeleportSvc    = cloneref(game:GetService("TeleportService"))
local HttpSvc        = cloneref(game:GetService("HttpService"))
local UIS            = cloneref(game:GetService("UserInputService"))
local RS             = cloneref(game:GetService("ReplicatedStorage"))
local Lighting       = cloneref(game:GetService("Lighting"))
local VIM            = cloneref(game:GetService("VirtualInputManager"))
local VirtualUser    = cloneref(game:GetService("VirtualUser"))
local CollectionSvc  = cloneref(game:GetService("CollectionService"))
local plr            = Players.LocalPlayer

local TAB_NAME = "Blox Fruits"

local Remotes = RS:WaitForChild("Remotes", 15)
local CommF   = Remotes and Remotes:WaitForChild("CommF_", 15)
local Enemies = workspace:WaitForChild("Enemies", 15)
if not (CommF and Enemies) then
	return warn("[BloxFruits] Remotes/Enemies nicht gefunden – Spiel evtl. noch nicht geladen.")
end

------------------------------------------------------------
-- Aufräumen (auch bei erneutem Ausführen)
------------------------------------------------------------
local function destroyInstance(inst)
	if type(inst) ~= "table" then return end
	inst.alive = false
	inst.runId = (inst.runId or 0) + 1
	if inst.connections then
		for _, c in ipairs(inst.connections) do pcall(function() c:Disconnect() end) end
	end
	if inst.created then
		for _, o in ipairs(inst.created) do pcall(function() o:Destroy() end) end
	end
	if inst.tween then pcall(function() inst.tween:Cancel() end) end
	pcall(function()
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local clip = root and root:FindFirstChild("BodyClip")
		if clip then clip:Destroy() end
	end)
	pcall(function() workspace.Map["WaterBase-Plane"].Size = Vector3.new(1000, 80, 1000) end)
	if inst.tabName then
		pcall(function() Hub:RemoveTab(inst.tabName) end)
	end
end

if G.BF_Instance then
	destroyInstance(G.BF_Instance)
	G.BF_Instance = nil
end

-- Beim Entladen des gesamten Hubs mit aufräumen (nur einmal einhängen)
if not Hub._bfWrapped then
	Hub._bfWrapped = true
	local origDestroy = Hub.Destroy
	Hub.Destroy = function(self, ...)
		destroyInstance(G.BF_Instance)
		G.BF_Instance = nil
		return origDestroy(self, ...)
	end
end

------------------------------------------------------------
-- Tastenbelegung (Datei)
------------------------------------------------------------
local BIND_FILE = "BloxFruits_KeyBinds.txt"
local CFG_FILE  = "BloxFruits_Config.txt"
local hasFileIO = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

local function resolveKey(name, fallback)
	if type(name) ~= "string" or name == "" then return fallback end
	local ok, k = pcall(function() return Enum.KeyCode[name] end)
	if ok and typeof(k) == "EnumItem" then return k end
	return fallback
end

local BIND_DEFS = {
	{ key = "FarmBind",  default = Enum.KeyCode.K },
	{ key = "AuraBind",  default = Enum.KeyCode.J },
	{ key = "SkillBind", default = Enum.KeyCode.L },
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
G.BF = G.BF or {}
local C = G.BF

C.autoFarm     = C.autoFarm     == true      -- Farm Level
C.useQuest     = C.useQuest     ~= false
C.mobAura      = C.mobAura      == true      -- Kill Near
C.farmChest    = C.farmChest    == true
C.fastAttack   = C.fastAttack   ~= false
C.bringMob     = C.bringMob     ~= false
C.autoBuso     = C.autoBuso     ~= false
C.walkWater    = C.walkWater    ~= false
C.infJump      = C.infJump      == true
C.antiAfk      = C.antiAfk      ~= false
C.autoSave     = C.autoSave     == true
C.autoStat     = C.autoStat     == true
C.statMelee    = C.statMelee    == true
C.statDefense  = C.statDefense  == true
C.statSword    = C.statSword    == true
C.statGun      = C.statGun      == true
C.statFruit    = C.statFruit    == true
C.skillZ, C.skillX, C.skillC, C.skillV, C.skillF =
	C.skillZ ~= false, C.skillX == true, C.skillC == true, C.skillV == true, C.skillF == true
C.espChest, C.espFruit, C.espPlayer = C.espChest == true, C.espFruit == true, C.espPlayer == true
C.weapon         = type(C.weapon) == "string" and C.weapon or "Melee"
C.island         = type(C.island) == "string" and C.island or ""
C.code           = type(C.code)   == "string" and C.code   or ""
C.statPoints     = tonumber(C.statPoints)     or 3
C.farmHeight     = tonumber(C.farmHeight)     or 30
C.auraRange      = tonumber(C.auraRange)      or 300
C.attackDistance = tonumber(C.attackDistance) or 60
C.attackDelay    = tonumber(C.attackDelay)    or 0.05
C.tweenSpeed     = tonumber(C.tweenSpeed)     or 300
C.farmKey  = (typeof(C.farmKey)  == "EnumItem") and C.farmKey  or loaded.FarmBind
C.auraKey  = (typeof(C.auraKey)  == "EnumItem") and C.auraKey  or loaded.AuraBind
C.skillKey = (typeof(C.skillKey) == "EnumItem") and C.skillKey or loaded.SkillBind
C.farmKeyName  = C.farmKey.Name
C.auraKeyName  = C.auraKey.Name
C.skillKeyName = C.skillKey.Name

local function currentBindMap()
	return { FarmBind = C.farmKey, AuraBind = C.auraKey, SkillBind = C.skillKey }
end

local instance = {
	connections = {},
	created     = {},
	runId       = 0,
	alive       = true,
	tabName     = TAB_NAME,
	tween       = nil,
	traveling   = false,
	hasTarget   = false,
}
G.BF_Instance = instance

local function addConn(c) table.insert(instance.connections, c); return c end

local function farmActive()
	return C.autoFarm or C.mobAura or C.farmChest
end

------------------------------------------------------------
-- Hilfsfunktionen
------------------------------------------------------------
local function getChar() return plr.Character end
local function getRoot()
	local char = plr.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function isAliveModel(m)
	local h = m and m:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.Health > 0
end

local function pressKey(keyCode)
	pcall(function()
		VIM:SendKeyEvent(true, keyCode, false, game)
		task.wait(0.05)
		VIM:SendKeyEvent(false, keyCode, false, game)
	end)
end

local function clickAttack()
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:Button1Down(Vector2.new(1280, 672))
	end)
end

------------------------------------------------------------
-- Daten aus dem Original (Quests, Teleporter, Inseln, Codes)
------------------------------------------------------------
local Mon, LevelQuest, NameQuest, NameMon, CFrameQuest, CFrameMon, MyLevel
local SelectMonster = nil

     local function CheckQuest()
        MyLevel = game:GetService("Players").LocalPlayer.Data.Level.Value
        if World1 then
            if (MyLevel >= 1 and MyLevel <= 9) or SelectMonster == "Bandit" then
                Mon = "Bandit"
                LevelQuest = 1
                NameQuest = "BanditQuest1"
                NameMon = "Bandit"
                CFrameQuest = CFrame.new(1059.37195, 15.4495068, 1550.4231, 0.939700544, -0, -0.341998369, 0, 1, -0, 0.341998369, 0, 0.939700544)
                CFrameMon = CFrame.new(1045.962646484375, 27.00250816345215, 1560.8203125)
            elseif (MyLevel >= 10 and MyLevel <= 14) or SelectMonster == "Monkey" then
                Mon = "Monkey"
                LevelQuest = 1
                NameQuest = "JungleQuest"
                NameMon = "Monkey"
                CFrameQuest = CFrame.new(-1598.08911, 35.5501175, 153.377838, 0, 0, 1, 0, 1, -0, -1, 0, 0)
                CFrameMon = CFrame.new(-1448.51806640625, 67.85301208496094, 11.46579647064209)
            elseif (MyLevel >= 15 and MyLevel <= 29) or SelectMonster == "Gorilla" then
                Mon = "Gorilla"
                LevelQuest = 2
                NameQuest = "JungleQuest"
                NameMon = "Gorilla"
                CFrameQuest = CFrame.new(-1598.08911, 35.5501175, 153.377838, 0, 0, 1, 0, 1, -0, -1, 0, 0)
                CFrameMon = CFrame.new(-1129.8836669921875, 40.46354675292969, -525.4237060546875)
            elseif (MyLevel >= 30 and MyLevel <= 39) or SelectMonster == "Pirate" then
                Mon = "Pirate"
                LevelQuest = 1
                NameQuest = "BuggyQuest1"
                NameMon = "Pirate"
                CFrameQuest = CFrame.new(-1141.07483, 4.10001802, 3831.5498, 0.965929627, -0, -0.258804798, 0, 1, -0, 0.258804798, 0, 0.965929627)
                CFrameMon = CFrame.new(-1103.513427734375, 13.752052307128906, 3896.091064453125)
            elseif (MyLevel >= 40 and MyLevel <= 59) or SelectMonster == "Brute" then
                Mon = "Brute"
                LevelQuest = 2
                NameQuest = "BuggyQuest1"
                NameMon = "Brute"
                CFrameQuest = CFrame.new(-1141.07483, 4.10001802, 3831.5498, 0.965929627, -0, -0.258804798, 0, 1, -0, 0.258804798, 0, 0.965929627)
                CFrameMon = CFrame.new(-1140.083740234375, 14.809885025024414, 4322.92138671875)
            elseif (MyLevel >= 60 and MyLevel <= 74) or SelectMonster == "Desert Bandit" then
                Mon = "Desert Bandit"
                LevelQuest = 1
                NameQuest = "DesertQuest"
                NameMon = "Desert Bandit"
                CFrameQuest = CFrame.new(894.488647, 5.14000702, 4392.43359, 0.819155693, -0, -0.573571265, 0, 1, -0, 0.573571265, 0, 0.819155693)
                CFrameMon = CFrame.new(924.7998046875, 6.44867467880249, 4481.5859375)
            elseif (MyLevel >= 75 and MyLevel <= 89) or SelectMonster == "Desert Officer" then
                Mon = "Desert Officer"
                LevelQuest = 2
                NameQuest = "DesertQuest"
                NameMon = "Desert Officer"
                CFrameQuest = CFrame.new(894.488647, 5.14000702, 4392.43359, 0.819155693, -0, -0.573571265, 0, 1, -0, 0.573571265, 0, 0.819155693)
                CFrameMon = CFrame.new(1608.2822265625, 8.614224433898926, 4371.00732421875)
            elseif (MyLevel >= 90 and MyLevel <= 99) or SelectMonster == "Snow Bandit" then
                Mon = "Snow Bandit"
                LevelQuest = 1
                NameQuest = "SnowQuest"
                NameMon = "Snow Bandit"
                CFrameQuest = CFrame.new(1389.74451, 88.1519318, -1298.90796, -0.342042685, 0, 0.939684391, 0, 1, 0, -0.939684391, 0, -0.342042685)
                CFrameMon = CFrame.new(1354.347900390625, 87.27277374267578, -1393.946533203125)

            elseif (MyLevel >= 100 and MyLevel <= 119) or SelectMonster == "Snowman" then
                Mon = "Snowman"
                LevelQuest = 2
                NameQuest = "SnowQuest"
                NameMon = "Snowman"
                CFrameQuest = CFrame.new(1389.74451, 88.1519318, -1298.90796, -0.342042685, 0, 0.939684391, 0, 1, 0, -0.939684391, 0, -0.342042685)
                CFrameMon = CFrame.new(1201.6412353515625, 144.57958984375, -1550.0670166015625)
            elseif (MyLevel >= 120 and MyLevel <= 149) or SelectMonster == "Chief Petty Officer" then
                Mon = "Chief Petty Officer"
                LevelQuest = 1
                NameQuest = "MarineQuest2"
                NameMon = "Chief Petty Officer"
                CFrameQuest = CFrame.new(-5039.58643, 27.3500385, 4324.68018, 0, 0, -1, 0, 1, 0, 1, 0, 0)
                CFrameMon = CFrame.new(-4881.23095703125, 22.65204429626465, 4273.75244140625)
            elseif (MyLevel >= 150 and MyLevel <= 174) or SelectMonster == "Sky Bandit" then
                Mon = "Sky Bandit"
                LevelQuest = 1
                NameQuest = "SkyQuest"
                NameMon = "Sky Bandit"
                CFrameQuest = CFrame.new(-4839.53027, 716.368591, -2619.44165, 0.866007268, 0, 0.500031412, 0, 1, 0, -0.500031412, 0, 0.866007268)
                CFrameMon = CFrame.new(-4953.20703125, 295.74420166015625, -2899.22900390625)

            elseif (MyLevel >= 175 and MyLevel <= 189) or SelectMonster == "Dark Master" then
                Mon = "Dark Master"
                LevelQuest = 2
                NameQuest = "SkyQuest"
                NameMon = "Dark Master"
                CFrameQuest = CFrame.new(-4839.53027, 716.368591, -2619.44165, 0.866007268, 0, 0.500031412, 0, 1, 0, -0.500031412, 0, 0.866007268)
                CFrameMon = CFrame.new(-5259.8447265625, 391.3976745605469, -2229.035400390625)
            elseif (MyLevel >= 190 and MyLevel <= 209) or SelectMonster == "Prisoner" then
                Mon = "Prisoner"
                LevelQuest = 1
                NameQuest = "PrisonerQuest"
                NameMon = "Prisoner"
                CFrameQuest = CFrame.new(5308.93115, 1.65517521, 475.120514, -0.0894274712, -5.00292918e-09, -0.995993316, 1.60817859e-09, 1, -5.16744869e-09, 0.995993316, -2.06384709e-09, -0.0894274712)
                CFrameMon = CFrame.new(5098.9736328125, -0.3204058110713959, 474.2373352050781)
            elseif (MyLevel >= 210 and MyLevel <= 249) or SelectMonster == "Dangerous Prisone" then
                Mon = "Dangerous Prisoner"
                LevelQuest = 2
                NameQuest = "PrisonerQuest"
                NameMon = "Dangerous Prisoner"
                CFrameQuest = CFrame.new(5308.93115, 1.65517521, 475.120514, -0.0894274712, -5.00292918e-09, -0.995993316, 1.60817859e-09, 1, -5.16744869e-09, 0.995993316, -2.06384709e-09, -0.0894274712)
                CFrameMon = CFrame.new(5654.5634765625, 15.633401870727539, 866.2991943359375)
            elseif (MyLevel >= 250 and MyLevel <= 274) or SelectMonster == "Toga Warrior" then
                Mon = "Toga Warrior"
                LevelQuest = 1
                NameQuest = "ColosseumQuest"
                NameMon = "Toga Warrior"
                CFrameQuest = CFrame.new(-1580.04663, 6.35000277, -2986.47534, -0.515037298, 0, -0.857167721, 0, 1, 0, 0.857167721, 0, -0.515037298)
                CFrameMon = CFrame.new(-1820.21484375, 51.68385696411133, -2740.6650390625)
            elseif (MyLevel >= 275 and MyLevel <= 299) or SelectMonster == "Gladiator" then
                Mon = "Gladiator"
                LevelQuest = 2
                NameQuest = "ColosseumQuest"
                NameMon = "Gladiator"
                CFrameQuest = CFrame.new(-1580.04663, 6.35000277, -2986.47534, -0.515037298, 0, -0.857167721, 0, 1, 0, 0.857167721, 0, -0.515037298)
                CFrameMon = CFrame.new(-1292.838134765625, 56.380882263183594, -3339.031494140625)
            elseif (MyLevel >= 300 and MyLevel <= 324) or SelectMonster == "Military Soldier" then
                Mon = "Military Soldier"
                LevelQuest = 1
                NameQuest = "MagmaQuest"
                NameMon = "Military Soldier"
                CFrameQuest = CFrame.new(-5313.37012, 10.9500084, 8515.29395, -0.499959469, 0, 0.866048813, 0, 1, 0, -0.866048813, 0, -0.499959469)
                CFrameMon = CFrame.new(-5411.16455078125, 11.081554412841797, 8454.29296875)
            elseif (MyLevel >= 325 and MyLevel <= 374) or SelectMonster == "Military Spy" then
                Mon = "Military Spy"
                LevelQuest = 2
                NameQuest = "MagmaQuest"
                NameMon = "Military Spy"
                CFrameQuest = CFrame.new(-5313.37012, 10.9500084, 8515.29395, -0.499959469, 0, 0.866048813, 0, 1, 0, -0.866048813, 0, -0.499959469)
                CFrameMon = CFrame.new(-5802.8681640625, 86.26241302490234, 8828.859375)
            elseif (MyLevel >= 375 and MyLevel <= 399) or SelectMonster == "Fishman Warrior" then
                Mon = "Fishman Warrior"
                LevelQuest = 1
                NameQuest = "FishmanQuest"
                NameMon = "Fishman Warrior"
                CFrameQuest = CFrame.new(61122.65234375, 18.497442245483, 1569.3997802734)
                CFrameMon = CFrame.new(60878.30078125, 18.482830047607422, 1543.7574462890625)
                if C.autoFarm and (CFrameQuest.Position - game.Players.LocalPlayer.Character.HumanoidRootPart.Position).Magnitude > 10000 then
                    game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("requestEntrance",Vector3.new(61163.8515625, 11.6796875, 1819.7841796875))
                end
            elseif (MyLevel >= 400 and MyLevel <= 449) or SelectMonster == "Fishman Commando" then
                Mon = "Fishman Commando"
                LevelQuest = 2
                NameQuest = "FishmanQuest"
                NameMon = "Fishman Commando"
                CFrameQuest = CFrame.new(61122.65234375, 18.497442245483, 1569.3997802734)
                CFrameMon = CFrame.new(61922.6328125, 18.482830047607422, 1493.934326171875)
                if C.autoFarm and (CFrameQuest.Position - game.Players.LocalPlayer.Character.HumanoidRootPart.Position).Magnitude > 10000 then
                    game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("requestEntrance",Vector3.new(61163.8515625, 11.6796875, 1819.7841796875))
                end
            elseif (MyLevel >= 450 and MyLevel <= 474) or SelectMonster == "God's Guard" then
                Mon = "God's Guard"
                LevelQuest = 1
                NameQuest = "SkyExp1Quest"
                NameMon = "God's Guard"
                CFrameQuest = CFrame.new(-4721.88867, 843.874695, -1949.96643, 0.996191859, -0, -0.0871884301, 0, 1, -0, 0.0871884301, 0, 0.996191859)
                CFrameMon = CFrame.new(-4710.04296875, 845.2769775390625, -1927.3079833984375)
                if C.autoFarm and (CFrameQuest.Position - game.Players.LocalPlayer.Character.HumanoidRootPart.Position).Magnitude > 10000 then
                    game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("requestEntrance",Vector3.new(-4607.82275, 872.54248, -1667.55688))
                end
            elseif (MyLevel >= 475 and MyLevel <= 524) or SelectMonster == "Shanda" then
                Mon = "Shanda"
                LevelQuest = 2
                NameQuest = "SkyExp1Quest"
                NameMon = "Shanda"
                CFrameQuest = CFrame.new(-7859.09814, 5544.19043, -381.476196, -0.422592998, 0, 0.906319618, 0, 1, 0, -0.906319618, 0, -0.422592998)
                CFrameMon = CFrame.new(-7678.48974609375, 5566.40380859375, -497.2156066894531)
                if C.autoFarm and (CFrameQuest.Position - game.Players.LocalPlayer.Character.HumanoidRootPart.Position).Magnitude > 10000 then
                    game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("requestEntrance",Vector3.new(-7894.6176757813, 5547.1416015625, -380.29119873047))
                end
            elseif (MyLevel >= 525 and MyLevel <= 549) or SelectMonster == "Royal Squad" then
                Mon = "Royal Squad"
                LevelQuest = 1
                NameQuest = "SkyExp2Quest"
                NameMon = "Royal Squad"
                CFrameQuest = CFrame.new(-7906.81592, 5634.6626, -1411.99194, 0, 0, -1, 0, 1, 0, 1, 0, 0)
                CFrameMon = CFrame.new(-7624.25244140625, 5658.13330078125, -1467.354248046875)
            elseif (MyLevel >= 550 and MyLevel <= 624) or SelectMonster == "Royal Soldier" then
                Mon = "Royal Soldier"
                LevelQuest = 2
                NameQuest = "SkyExp2Quest"
                NameMon = "Royal Soldier"
                CFrameQuest = CFrame.new(-7906.81592, 5634.6626, -1411.99194, 0, 0, -1, 0, 1, 0, 1, 0, 0)
                CFrameMon = CFrame.new(-7836.75341796875, 5645.6640625, -1790.6236572265625)
            elseif (MyLevel >= 625 and MyLevel <= 649) or SelectMonster == "Galley Pirate" then
                Mon = "Galley Pirate"
                LevelQuest = 1
                NameQuest = "FountainQuest"
                NameMon = "Galley Pirate"
                CFrameQuest = CFrame.new(5259.81982, 37.3500175, 4050.0293, 0.087131381, 0, 0.996196866, 0, 1, 0, -0.996196866, 0, 0.087131381)
                CFrameMon = CFrame.new(5551.02197265625, 78.90135192871094, 3930.412841796875)
            elseif MyLevel >= 650 or SelectMonster == "Galley Captain" then
                Mon = "Galley Captain"
                LevelQuest = 2
                NameQuest = "FountainQuest"
                NameMon = "Galley Captain"
                CFrameQuest = CFrame.new(5259.81982, 37.3500175, 4050.0293, 0.087131381, 0, 0.996196866, 0, 1, 0, -0.996196866, 0, 0.087131381)
                CFrameMon = CFrame.new(5441.95166015625, 42.50205993652344, 4950.09375)
            end
           elseif World2 then
            if (MyLevel >= 700 and MyLevel <= 724) or SelectMonster == "Raider" then
                Mon = "Raider"
                LevelQuest = 1
                NameQuest = "Area1Quest"
                NameMon = "Raider"
                CFrameQuest = CFrame.new(-429.543518, 71.7699966, 1836.18188, -0.22495985, 0, -0.974368095, 0, 1, 0, 0.974368095, 0, -0.22495985)
                CFrameMon = CFrame.new(-728.3267211914062, 52.779319763183594, 2345.7705078125)
            elseif (MyLevel >= 725 and MyLevel <= 774) or SelectMonster == "Mercenary" then
                Mon = "Mercenary"
                LevelQuest = 2
                NameQuest = "Area1Quest"
                NameMon = "Mercenary"
                CFrameQuest = CFrame.new(-429.543518, 71.7699966, 1836.18188, -0.22495985, 0, -0.974368095, 0, 1, 0, 0.974368095, 0, -0.22495985)
                CFrameMon = CFrame.new(-1004.3244018554688, 80.15886688232422, 1424.619384765625)
            elseif (MyLevel >= 775 and MyLevel <= 799) or SelectMonster == "Swan Pirate" then
                Mon = "Swan Pirate"
                LevelQuest = 1
                NameQuest = "Area2Quest"
                NameMon = "Swan Pirate"
                CFrameQuest = CFrame.new(638.43811, 71.769989, 918.282898, 0.139203906, 0, 0.99026376, 0, 1, 0, -0.99026376, 0, 0.139203906)
                CFrameMon = CFrame.new(1068.664306640625, 137.61428833007812, 1322.1060791015625)
            elseif (MyLevel >= 800 and MyLevel <= 874) or SelectMonster == "Factory Staff" then
                Mon = "Factory Staff"
                NameQuest = "Area2Quest"
                LevelQuest = 2
                NameMon = "Factory Staff"
                CFrameQuest = CFrame.new(632.698608, 73.1055908, 918.666321, -0.0319722369, 8.96074881e-10, -0.999488771, 1.36326533e-10, 1, 8.92172336e-10, 0.999488771, -1.07732087e-10, -0.0319722369)
                CFrameMon = CFrame.new(73.07867431640625, 81.86344146728516, -27.470672607421875)
            elseif (MyLevel >= 875 and MyLevel <= 899) or SelectMonster == "Marine Lieutenant" then
                Mon = "Marine Lieutenant"
                LevelQuest = 1
                NameQuest = "MarineQuest3"
                NameMon = "Marine Lieutenant"
                CFrameQuest = CFrame.new(-2440.79639, 71.7140732, -3216.06812, 0.866007268, 0, 0.500031412, 0, 1, 0, -0.500031412, 0, 0.866007268)
                CFrameMon = CFrame.new(-2821.372314453125, 75.89727783203125, -3070.089111328125)
            elseif (MyLevel >= 900 and MyLevel <= 949) or SelectMonster == "Marine Captain" then
                Mon = "Marine Captain"
                LevelQuest = 2
                NameQuest = "MarineQuest3"
                NameMon = "Marine Captain"
                CFrameQuest = CFrame.new(-2440.79639, 71.7140732, -3216.06812, 0.866007268, 0, 0.500031412, 0, 1, 0, -0.500031412, 0, 0.866007268)
                CFrameMon = CFrame.new(-1861.2310791015625, 80.17658233642578, -3254.697509765625)
            elseif (MyLevel >= 950 and MyLevel <= 974) or SelectMonster == "Zombie" then
                Mon = "Zombie"
                LevelQuest = 1
                NameQuest = "ZombieQuest"
                NameMon = "Zombie"
                CFrameQuest = CFrame.new(-5497.06152, 47.5923004, -795.237061, -0.29242146, 0, -0.95628953, 0, 1, 0, 0.95628953, 0, -0.29242146)
                CFrameMon = CFrame.new(-5657.77685546875, 78.96973419189453, -928.68701171875)
            elseif (MyLevel >= 975 and MyLevel <= 999) or SelectMonster == "Vampire" then
                Mon = "Vampire"
                LevelQuest = 2
                NameQuest = "ZombieQuest"
                NameMon = "Vampire"
                CFrameQuest = CFrame.new(-5497.06152, 47.5923004, -795.237061, -0.29242146, 0, -0.95628953, 0, 1, 0, 0.95628953, 0, -0.29242146)
                CFrameMon = CFrame.new(-6037.66796875, 32.18463897705078, -1340.6597900390625)
            elseif (MyLevel >= 1000 and MyLevel <= 1049) or SelectMonster == "Snow Trooper" then
                Mon = "Snow Trooper"
                LevelQuest = 1
                NameQuest = "SnowMountainQuest"
                NameMon = "Snow Trooper"
                CFrameQuest = CFrame.new(609.858826, 400.119904, -5372.25928, -0.374604106, 0, 0.92718488, 0, 1, 0, -0.92718488, 0, -0.374604106)
                CFrameMon = CFrame.new(549.1473388671875, 427.3870544433594, -5563.69873046875)
            elseif (MyLevel >= 1050 and MyLevel <= 1099) or SelectMonster == "Winter Warrior" then
                Mon = "Winter Warrior"
                LevelQuest = 2
                NameQuest = "SnowMountainQuest"
                NameMon = "Winter Warrior"
                CFrameQuest = CFrame.new(609.858826, 400.119904, -5372.25928, -0.374604106, 0, 0.92718488, 0, 1, 0, -0.92718488, 0, -0.374604106)
                CFrameMon = CFrame.new(1142.7451171875, 475.6398010253906, -5199.41650390625)
            elseif (MyLevel >= 1100 and MyLevel <= 1124) or SelectMonster == "Lab Subordinate" then
                Mon = "Lab Subordinate"
                LevelQuest = 1
                NameQuest = "IceSideQuest"
                NameMon = "Lab Subordinate"
                CFrameQuest = CFrame.new(-6064.06885, 15.2422857, -4902.97852, 0.453972578, -0, -0.891015649, 0, 1, -0, 0.891015649, 0, 0.453972578)
                CFrameMon = CFrame.new(-5707.4716796875, 15.951709747314453, -4513.39208984375)
            elseif (MyLevel >= 1125 and MyLevel <= 1174) or SelectMonster == "Horned Warrior" then
                Mon = "Horned Warrior"
                LevelQuest = 2
                NameQuest = "IceSideQuest"
                NameMon = "Horned Warrior"
                CFrameQuest = CFrame.new(-6064.06885, 15.2422857, -4902.97852, 0.453972578, -0, -0.891015649, 0, 1, -0, 0.891015649, 0, 0.453972578)
                CFrameMon = CFrame.new(-6341.36669921875, 15.951770782470703, -5723.162109375)
            elseif (MyLevel >= 1175 and MyLevel <= 1199) or SelectMonster == "Magma Ninja" then
                Mon = "Magma Ninja"
                LevelQuest = 1
                NameQuest = "FireSideQuest"
                NameMon = "Magma Ninja"
                CFrameQuest = CFrame.new(-5428.03174, 15.0622921, -5299.43457, -0.882952213, 0, 0.469463557, 0, 1, 0, -0.469463557, 0, -0.882952213)
                CFrameMon = CFrame.new(-5449.6728515625, 76.65874481201172, -5808.20068359375)
            elseif (MyLevel >= 1200 and MyLevel <= 1249) or SelectMonster == "Lava Pirate" then
                Mon = "Lava Pirate"
                LevelQuest = 2
                NameQuest = "FireSideQuest"
                NameMon = "Lava Pirate"
                CFrameQuest = CFrame.new(-5428.03174, 15.0622921, -5299.43457, -0.882952213, 0, 0.469463557, 0, 1, 0, -0.469463557, 0, -0.882952213)
                CFrameMon = CFrame.new(-5213.33154296875, 49.73788070678711, -4701.451171875)
            elseif (MyLevel >= 1250 and MyLevel <= 1274) or SelectMonster == "Ship Deckhand" then
                Mon = "Ship Deckhand"
                LevelQuest = 1
                NameQuest = "ShipQuest1"
                NameMon = "Ship Deckhand"
                CFrameQuest = CFrame.new(1037.80127, 125.092171, 32911.6016)
                CFrameMon = CFrame.new(1212.0111083984375, 150.79205322265625, 33059.24609375)
                if C.autoFarm and (CFrameQuest.Position - game.Players.LocalPlayer.Character.HumanoidRootPart.Position).Magnitude > 10000 then
                    game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("requestEntrance",Vector3.new(923.21252441406, 126.9760055542, 32852.83203125))
                end
            elseif (MyLevel >= 1275 and MyLevel <= 1299) or SelectMonster == "Ship Engineer" then
                Mon = "Ship Engineer"
                LevelQuest = 2
                NameQuest = "ShipQuest1"
                NameMon = "Ship Engineer"
                CFrameQuest = CFrame.new(1037.80127, 125.092171, 32911.6016)
                CFrameMon = CFrame.new(919.4786376953125, 43.54401397705078, 32779.96875)
                if C.autoFarm and (CFrameQuest.Position - game.Players.LocalPlayer.Character.HumanoidRootPart.Position).Magnitude > 10000 then
                    game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("requestEntrance",Vector3.new(923.21252441406, 126.9760055542, 32852.83203125))
                end
            elseif (MyLevel >= 1300 and MyLevel <= 1324) or SelectMonster == "Ship Steward" then
                Mon = "Ship Steward"
                LevelQuest = 1
                NameQuest = "ShipQuest2"
                NameMon = "Ship Steward"
                CFrameQuest = CFrame.new(968.80957, 125.092171, 33244.125)
                CFrameMon = CFrame.new(919.4385375976562, 129.55599975585938, 33436.03515625)
                if C.autoFarm and (CFrameQuest.Position - game.Players.LocalPlayer.Character.HumanoidRootPart.Position).Magnitude > 10000 then
                    game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("requestEntrance",Vector3.new(923.21252441406, 126.9760055542, 32852.83203125))
                end
            elseif (MyLevel >= 1325 and MyLevel <= 1349) or SelectMonster == "Ship Officer" then
                Mon = "Ship Officer"
                LevelQuest = 2
                NameQuest = "ShipQuest2"
                NameMon = "Ship Officer"
                CFrameQuest = CFrame.new(968.80957, 125.092171, 33244.125)
                CFrameMon = CFrame.new(1036.0179443359375, 181.4390411376953, 33315.7265625)
                if C.autoFarm and (CFrameQuest.Position - game.Players.LocalPlayer.Character.HumanoidRootPart.Position).Magnitude > 10000 then
                    game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("requestEntrance",Vector3.new(923.21252441406, 126.9760055542, 32852.83203125))
                end
            elseif (MyLevel >= 1350 and MyLevel <= 1374) or SelectMonster == "Arctic Warrior" then
                Mon = "Arctic Warrior"
                LevelQuest = 1
                NameQuest = "FrostQuest"
                NameMon = "Arctic Warrior"
                CFrameQuest = CFrame.new(5667.6582, 26.7997818, -6486.08984, -0.933587909, 0, -0.358349502, 0, 1, 0, 0.358349502, 0, -0.933587909)
                CFrameMon = CFrame.new(5966.24609375, 62.97002029418945, -6179.3828125)
                if C.autoFarm and (CFrameQuest.Position - game.Players.LocalPlayer.Character.HumanoidRootPart.Position).Magnitude > 10000 then
                    game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("requestEntrance",Vector3.new(-6508.5581054688, 5000.034996032715, -132.83953857422))
                end
            elseif (MyLevel >= 1375 and MyLevel <= 1424) or SelectMonster == "Snow Lurker" then
                Mon = "Snow Lurker"
                LevelQuest = 2
                NameQuest = "FrostQuest"
                NameMon = "Snow Lurker"
                CFrameQuest = CFrame.new(5667.6582, 26.7997818, -6486.08984, -0.933587909, 0, -0.358349502, 0, 1, 0, 0.358349502, 0, -0.933587909)
                CFrameMon = CFrame.new(5407.07373046875, 69.19437408447266, -6880.88037109375)
            elseif (MyLevel >= 1425 and MyLevel <= 1449) or SelectMonster == "Sea Soldier" then
                Mon = "Sea Soldier"
                LevelQuest = 1
                NameQuest = "ForgottenQuest"
                NameMon = "Sea Soldier"
                CFrameQuest = CFrame.new(-3054.44458, 235.544281, -10142.8193, 0.990270376, -0, -0.13915664, 0, 1, -0, 0.13915664, 0, 0.990270376)
                CFrameMon = CFrame.new(-3028.2236328125, 64.67451477050781, -9775.4267578125)
            elseif MyLevel >= 1450 or SelectMonster == "Water Fighter" then
                Mon = "Water Fighter"
                LevelQuest = 2
                NameQuest = "ForgottenQuest"
                NameMon = "Water Fighter"
                CFrameQuest = CFrame.new(-3054.44458, 235.544281, -10142.8193, 0.990270376, -0, -0.13915664, 0, 1, -0, 0.13915664, 0, 0.990270376)
                CFrameMon = CFrame.new(-3352.9013671875, 285.01556396484375, -10534.841796875)
            end
                elseif World3 then
           if (MyLevel >= 1500 and MyLevel <= 1524) or SelectMonster == "Pirate Millionaire" then
                Mon = "Pirate Millionaire"
                LevelQuest = 1
                NameQuest = "PiratePortQuest"
                NameMon = "Pirate Millionaire"
                CFrameQuest = CFrame.new(-450.104645, 107.681458, 5950.72607, 0.957107544, -0, -0.289732844, 0, 1, -0, 0.289732844, 0, 0.957107544)
                CFrameMon = CFrame.new(-245.9963836669922, 47.30615234375, 5584.1005859375)
            elseif (MyLevel >= 1525 and MyLevel <= 1574) or SelectMonster == "Pistol Billionaire" then
                Mon = "Pistol Billionaire"
                LevelQuest = 2
                NameQuest = "PiratePortQuest"
                NameMon = "Pistol Billionaire"
                CFrameQuest = CFrame.new(-450.104645, 107.681458, 5950.72607, 0.957107544, -0, -0.289732844, 0, 1, -0, 0.289732844, 0, 0.957107544)
                CFrameMon = CFrame.new(-54.8110352, 83.7698746, 5947.84082, -0.965929747, 0, 0.258804798, 0, 1, 0, -0.258804798, 0, -0.965929747)
            elseif (MyLevel >= 1575 and MyLevel <= 1599) or SelectMonster == "Dragon Crew Warrior" then
                Mon = "Dragon Crew Warrior"
                LevelQuest = 1
                NameQuest = "DragonCrewQuest"
                NameMon = "Dragon Crew Warrior"
                CFrameQuest = CFrame.new(6750.4931640625, 127.44916534423828, -711.0308837890625)
                CFrameMon = CFrame.new(6709.76367, 52.3442993, -1139.02966, -0.763515472, 0, 0.645789504, 0, 1, 0, -0.645789504, 0, -0.763515472)
            elseif (MyLevel >= 1600 and MyLevel <= 1624) or SelectMonster == "Dragon Crew Archer" then
                Mon = "Dragon Crew Archer"
                NameQuest = "DragonCrewQuest"
                LevelQuest = 2
                NameMon = "Dragon Crew Archer"
                CFrameQuest = CFrame.new(6750.4931640625, 127.44916534423828, -711.0308837890625)
                CFrameMon = CFrame.new(6668.76172, 481.376923, 329.12207, -0.121787429, 0, -0.992556155, 0, 1, 0, 0.992556155, 0, -0.121787429)
            elseif (MyLevel >= 1625 and MyLevel <= 1649) or SelectMonster == "Hydra Enforcer" then
                Mon = "Hydra Enforcer"
                NameQuest = "VenomCrewQuest"
                LevelQuest = 1
                NameMon = "Hydra Enforcer"
                CFrameQuest = CFrame.new(5206.40185546875, 1004.10498046875, 748.3504638671875)
                CFrameMon = CFrame.new(4547.11523, 1003.10217, 334.194824, 0.388810456, -0, -0.921317935, 0, 1, -0, 0.921317935, 0, 0.388810456)
            elseif (MyLevel >= 1650 and MyLevel <= 1699) or SelectMonster == "Venomous Assailant" then
                Mon = "Venomous Assailant"
                NameQuest = "VenomCrewQuest"
                LevelQuest = 2
                NameMon = "Venomous Assailant"
                CFrameQuest = CFrame.new(5206.40185546875, 1004.10498046875, 748.3504638671875)
                CFrameMon = CFrame.new(4674.92676, 1134.82654, 996.308838, 0.731321394, -0, -0.682033002, 0, 1, -0, 0.682033002, 0, 0.731321394)
            elseif (MyLevel >= 1700 and MyLevel <= 1724) or SelectMonster == "Marine Commodore" then
                Mon = "Marine Commodore"
                LevelQuest = 1
                NameQuest = "MarineTreeIsland"
                NameMon = "Marine Commodore"
                CFrameQuest = CFrame.new(2481.09228515625, 74.27049255371094, -6779.640625)
                CFrameMon = CFrame.new(2577.25391, 75.6100006, -7739.87207, 0.499959469, 0, 0.866048813, 0, 1, 0, -0.866048813, 0, 0.499959469)
            elseif (MyLevel >= 1725 and MyLevel <= 1774) or SelectMonster == "Marine Rear Admiral" then
                Mon = "Marine Rear Admiral"
                LevelQuest = 2
                NameQuest = "MarineTreeIsland"
                NameMon = "Marine Rear Admiral"
                CFrameQuest = CFrame.new(2481.09228515625, 74.27049255371094, -6779.640625)
                CFrameMon = CFrame.new(3761.81006, 123.912003, -6823.52197, 0.961273968, 0, 0.275594592, 0, 1, 0, -0.275594592, 0, 0.961273968)
            elseif (MyLevel >= 1775 and MyLevel <= 1799) or SelectMonster == "Fishman Raider" then
                Mon = "Fishman Raider"
                LevelQuest = 1
                NameQuest = "DeepForestIsland3"
                NameMon = "Fishman Raider"
                CFrameQuest = CFrame.new(-10581.6563, 330.872955, -8761.18652, -0.882952213, 0, 0.469463557, 0, 1, 0, -0.469463557, 0, -0.882952213)
                CFrameMon = CFrame.new(-10407.5263671875, 331.76263427734375, -8368.5166015625)
            elseif (MyLevel >= 1800 and MyLevel <= 1824) or SelectMonster == "Fishman Captain" then
                Mon = "Fishman Captain"
                LevelQuest = 2
                NameQuest = "DeepForestIsland3"
                NameMon = "Fishman Captain"
                CFrameQuest = CFrame.new(-10581.6563, 330.872955, -8761.18652, -0.882952213, 0, 0.469463557, 0, 1, 0, -0.469463557, 0, -0.882952213)
                CFrameMon = CFrame.new(-10994.701171875, 352.38140869140625, -9002.1103515625)
            elseif (MyLevel >= 1825 and MyLevel <= 1849) or SelectMonster == "Forest Pirate" then
                Mon = "Forest Pirate"
                LevelQuest = 1
                NameQuest = "DeepForestIsland"
                NameMon = "Forest Pirate"
                CFrameQuest = CFrame.new(-13234.04, 331.488495, -7625.40137, 0.707134247, -0, -0.707079291, 0, 1, -0, 0.707079291, 0, 0.707134247)
                CFrameMon = CFrame.new(-13274.478515625, 332.3781433105469, -7769.58056640625)
            elseif (MyLevel >= 1850 and MyLevel <= 1899) or SelectMonster == "Mythological Pirate" then
                Mon = "Mythological Pirate"
                LevelQuest = 2
                NameQuest = "DeepForestIsland"
                NameMon = "Mythological Pirate"
                CFrameQuest = CFrame.new(-13234.04, 331.488495, -7625.40137, 0.707134247, -0, -0.707079291, 0, 1, -0, 0.707079291, 0, 0.707134247)
                CFrameMon = CFrame.new(-13680.607421875, 501.08154296875, -6991.189453125)
            elseif (MyLevel >= 1900 and MyLevel <= 1924) or SelectMonster == "Jungle Pirate" then
                Mon = "Jungle Pirate"
                LevelQuest = 1
                NameQuest = "DeepForestIsland2"
                NameMon = "Jungle Pirate"
                CFrameQuest = CFrame.new(-12680.3818, 389.971039, -9902.01953, -0.0871315002, 0, 0.996196866, 0, 1, 0, -0.996196866, 0, -0.0871315002)
                CFrameMon = CFrame.new(-12256.16015625, 331.73828125, -10485.8369140625)
            elseif (MyLevel >= 1925 and MyLevel <= 1974) or SelectMonster == "Musketeer Pirate" then
                Mon = "Musketeer Pirate"
                LevelQuest = 2
                NameQuest = "DeepForestIsland2"
                NameMon = "Musketeer Pirate"
                CFrameQuest = CFrame.new(-12680.3818, 389.971039, -9902.01953, -0.0871315002, 0, 0.996196866, 0, 1, 0, -0.996196866, 0, -0.0871315002)
                CFrameMon = CFrame.new(-13457.904296875, 391.545654296875, -9859.177734375)
            elseif (MyLevel >= 1975 and MyLevel <= 1999) or SelectMonster == "Reborn Skeleton" then
                Mon = "Reborn Skeleton"
                LevelQuest = 1
                NameQuest = "HauntedQuest1"
                NameMon = "Reborn Skeleton"
                CFrameQuest = CFrame.new(-9479.2168, 141.215088, 5566.09277, 0, 0, 1, 0, 1, -0, -1, 0, 0)
                CFrameMon = CFrame.new(-8763.7236328125, 165.72299194335938, 6159.86181640625)
            elseif (MyLevel >= 2000 and MyLevel <= 2024) or SelectMonster == "Living Zombie" then
                Mon = "Living Zombie"
                LevelQuest = 2
                NameQuest = "HauntedQuest1"
                NameMon = "Living Zombie"
                CFrameQuest = CFrame.new(-9479.2168, 141.215088, 5566.09277, 0, 0, 1, 0, 1, -0, -1, 0, 0)
                CFrameMon = CFrame.new(-10144.1318359375, 138.62667846679688, 5838.0888671875)
            elseif (MyLevel >= 2025 and MyLevel <= 2049) or SelectMonster == "Demonic Soul" then
                Mon = "Demonic Soul"
                LevelQuest = 1
                NameQuest = "HauntedQuest2"
                NameMon = "Demonic Soul"
                CFrameQuest = CFrame.new(-9516.99316, 172.017181, 6078.46533, 0, 0, -1, 0, 1, 0, 1, 0, 0)
                CFrameMon = CFrame.new(-9505.8720703125, 172.10482788085938, 6158.9931640625)
            elseif (MyLevel >= 2050 and MyLevel <= 2074) or SelectMonster == "Posessed Mummy" then
                Mon = "Posessed Mummy"
                LevelQuest = 2
                NameQuest = "HauntedQuest2"
                NameMon = "Posessed Mummy"
                CFrameQuest = CFrame.new(-9516.99316, 172.017181, 6078.46533, 0, 0, -1, 0, 1, 0, 1, 0, 0)
                CFrameMon = CFrame.new(-9582.0224609375, 6.251527309417725, 6205.478515625)
            elseif (MyLevel >= 2075 and MyLevel <= 2099) or SelectMonster == "Peanut Scout" then
                Mon = "Peanut Scout"
                LevelQuest = 1
                NameQuest = "NutsIslandQuest"
                NameMon = "Peanut Scout"
                CFrameQuest = CFrame.new(-2104.3908691406, 38.104167938232, -10194.21875, 0, 0, -1, 0, 1, 0, 1, 0, 0)
                CFrameMon = CFrame.new(-2143.241943359375, 47.72198486328125, -10029.9951171875)
            elseif (MyLevel >= 2100 and MyLevel <= 2124) or SelectMonster == "Peanut President" then
                Mon = "Peanut President"
                LevelQuest = 2
                NameQuest = "NutsIslandQuest"
                NameMon = "Peanut President"
                CFrameQuest = CFrame.new(-2104.3908691406, 38.104167938232, -10194.21875, 0, 0, -1, 0, 1, 0, 1, 0, 0)
                CFrameMon = CFrame.new(-1859.35400390625, 38.10316848754883, -10422.4296875)
            elseif (MyLevel >= 2125 and MyLevel <= 2149) or SelectMonster == "Ice Cream Chef" then
                Mon = "Ice Cream Chef"
                LevelQuest = 1
                NameQuest = "IceCreamIslandQuest"
                NameMon = "Ice Cream Chef"
                CFrameQuest = CFrame.new(-820.64825439453, 65.819526672363, -10965.795898438, 0, 0, -1, 0, 1, 0, 1, 0, 0)
                CFrameMon = CFrame.new(-872.24658203125, 65.81957244873047, -10919.95703125)
            elseif (MyLevel >= 2150 and MyLevel <= 2199) or SelectMonster == "Ice Cream Commander" then
                Mon = "Ice Cream Commander"
                LevelQuest = 2
                NameQuest = "IceCreamIslandQuest"
                NameMon = "Ice Cream Commander"
                CFrameQuest = CFrame.new(-820.64825439453, 65.819526672363, -10965.795898438, 0, 0, -1, 0, 1, 0, 1, 0, 0)
                CFrameMon = CFrame.new(-558.06103515625, 112.04895782470703, -11290.7744140625)
            elseif (MyLevel >= 2200 and MyLevel <= 2224) or SelectMonster == "Cookie Crafter" then
                Mon = "Cookie Crafter"
                LevelQuest = 1
                NameQuest = "CakeQuest1"
                NameMon = "Cookie Crafter"
                CFrameQuest = CFrame.new(-2021.32007, 37.7982254, -12028.7295, 0.957576931, -8.80302053e-08, 0.288177818, 6.9301187e-08, 1, 7.51931211e-08, -0.288177818, -5.2032135e-08, 0.957576931)
                CFrameMon = CFrame.new(-2374.13671875, 37.79826354980469, -12125.30859375)
            elseif (MyLevel >= 2225 and MyLevel <= 2249) or SelectMonster == "Cake Guard" then
                Mon = "Cake Guard"
                LevelQuest = 2
                NameQuest = "CakeQuest1"
                NameMon = "Cake Guard"
                CFrameQuest = CFrame.new(-2021.32007, 37.7982254, -12028.7295, 0.957576931, -8.80302053e-08, 0.288177818, 6.9301187e-08, 1, 7.51931211e-08, -0.288177818, -5.2032135e-08, 0.957576931)
                CFrameMon = CFrame.new(-1598.3070068359375, 43.773197174072266, -12244.5810546875)
            elseif (MyLevel >= 2250 and MyLevel <= 2274) or SelectMonster == "Baking Staff" then
                Mon = "Baking Staff"
                LevelQuest = 1
                NameQuest = "CakeQuest2"
                NameMon = "Baking Staff"
                CFrameQuest = CFrame.new(-1927.91602, 37.7981339, -12842.5391, -0.96804446, 4.22142143e-08, 0.250778586, 4.74911062e-08, 1, 1.49904711e-08, -0.250778586, 2.64211941e-08, -0.96804446)
                CFrameMon = CFrame.new(-1887.8099365234375, 77.6185073852539, -12998.3505859375)
            elseif (MyLevel >= 2275 and MyLevel <= 2299) or SelectMonster == "Head Baker" then
                Mon = "Head Baker"
                LevelQuest = 2
                NameQuest = "CakeQuest2"
                NameMon = "Head Baker"
                CFrameQuest = CFrame.new(-1927.91602, 37.7981339, -12842.5391, -0.96804446, 4.22142143e-08, 0.250778586, 4.74911062e-08, 1, 1.49904711e-08, -0.250778586, 2.64211941e-08, -0.96804446)
                CFrameMon = CFrame.new(-2216.188232421875, 82.884521484375, -12869.2939453125)
            elseif (MyLevel >= 2300 and MyLevel <= 2324) or SelectMonster == "Cocoa Warrior" then
                Mon = "Cocoa Warrior"
                LevelQuest = 1
                NameQuest = "ChocQuest1"
                NameMon = "Cocoa Warrior"
                CFrameQuest = CFrame.new(233.22836303710938, 29.876001358032227, -12201.2333984375)
                CFrameMon = CFrame.new(-21.55328369140625, 80.57499694824219, -12352.3876953125)
            elseif (MyLevel >= 2325 and MyLevel <= 2349) or SelectMonster == "Chocolate Bar Battler" then
                Mon = "Chocolate Bar Battler"
                LevelQuest = 2
                NameQuest = "ChocQuest1"
                NameMon = "Chocolate Bar Battler"
                CFrameQuest = CFrame.new(233.22836303710938, 29.876001358032227, -12201.2333984375)
                CFrameMon = CFrame.new(582.590576171875, 77.18809509277344, -12463.162109375)
            elseif (MyLevel >= 2350 and MyLevel <= 2374) or SelectMonster == "Sweet Thief" then
                Mon = "Sweet Thief"
                LevelQuest = 1
                NameQuest = "ChocQuest2"
                NameMon = "Sweet Thief"
                CFrameQuest = CFrame.new(150.5066375732422, 30.693693161010742, -12774.5029296875)
                CFrameMon = CFrame.new(165.1884765625, 76.05885314941406, -12600.8369140625)
            elseif (MyLevel >= 2375 and MyLevel <= 2399) or SelectMonster == "Candy Rebel" then
                Mon = "Candy Rebel"
                LevelQuest = 2
                NameQuest = "ChocQuest2"
                NameMon = "Candy Rebel"
                CFrameQuest = CFrame.new(150.5066375732422, 30.693693161010742, -12774.5029296875)
                CFrameMon = CFrame.new(134.86563110351562, 77.2476806640625, -12876.5478515625)
            elseif (MyLevel >= 2400 and MyLevel <= 2424) or SelectMonster == "Candy Pirate" then
                Mon = "Candy Pirate"
                LevelQuest = 1
                NameQuest = "CandyQuest1"
                NameMon = "Candy Pirate"
                CFrameQuest = CFrame.new(-1150.0400390625, 20.378934860229492, -14446.3349609375)
                CFrameMon = CFrame.new(-1310.5003662109375, 26.016523361206055, -14562.404296875)
            elseif (MyLevel >= 2425 and MyLevel <= 2449) or SelectMonster == "Snow Demon" then
                Mon = "Snow Demon"
                LevelQuest = 2
                NameQuest = "CandyQuest1"
                NameMon = "Snow Demon"
                CFrameQuest = CFrame.new(-1150.0400390625, 20.378934860229492, -14446.3349609375)
                CFrameMon = CFrame.new(-880.2006225585938, 71.24776458740234, -14538.609375)
            elseif (MyLevel >= 2450 and MyLevel <= 2474) or SelectMonster == "Isle Outlaw" then
                Mon = "Isle Outlaw"
                LevelQuest = 1
                NameQuest = "TikiQuest1"
                NameMon = "Isle Outlaw"
                CFrameQuest = CFrame.new(-16547.748046875, 61.13533401489258, -173.41360473632812)
                CFrameMon = CFrame.new(-16442.814453125, 116.13899993896484, -264.4637756347656)
            elseif (MyLevel >= 2475 and MyLevel <= 2524) or SelectMonster == "Island Boy" then
                Mon = "Island Boy"
                LevelQuest = 2
                NameQuest = "TikiQuest1"
                NameMon = "Island Boy"
                CFrameQuest = CFrame.new(-16547.748046875, 61.13533401489258, -173.41360473632812)
                CFrameMon = CFrame.new(-16901.26171875, 84.06756591796875, -192.88906860351562)
            elseif (MyLevel >= 2525 and MyLevel <= 2550) or SelectMonster == "Isle Champion" then
                Mon = "Isle Champion"
                LevelQuest = 2
                NameQuest = "TikiQuest2"
                NameMon = "Isle Champion"
                CFrameQuest = CFrame.new(-16539.078125, 55.68632888793945, 1051.5738525390625)
                CFrameMon = CFrame.new(-16641.6796875, 235.7825469970703, 1031.282958984375)
                elseif (MyLevel >= 2550 and MyLevel <= 2574) or SelectMonster == "Serpent Hunter" then
                Mon = "Serpent Hunter"
                LevelQuest = 1
                NameQuest = "TikiQuest3"
                NameMon = "Serpent Hunter"
                CFrameQuest = CFrame.new(-16665.1914, 104.596405, 1579.69434, 0.951068401, -0, -0.308980465, 0, 1, -0, 0.308980465, 0, 0.951068401)
                CFrameMon = CFrame.new(-16521.0625, 106.09285, 1488.78467, 0.469467044, 0, 0.882950008, 0, 1, 0, -0.882950008, 0, 0.469467044)
               elseif MyLevel >= 2575 or SelectMonster == "Skull Slayer" then
                Mon = "Skull Slayer"
                LevelQuest = 2
                NameQuest = "TikiQuest3"
                NameMon = "Skull Slayer"
                CFrameQuest = CFrame.new(-16665.1914, 104.596405, 1579.69434, 0.951068401, -0, -0.308980465, 0, 1, -0, 0.308980465, 0, 0.951068401)
                CFrameMon = CFrame.new(-16855.043, 122.457253, 1478.15308, -0.999392271, 0, -0.0348687991, 0, 1, 0, 0.0348687991, 0, -0.999392271)
            end
        end
    end

local function CheckNearestTeleporter(aI)
    local vcspos = aI.Position
    local minDist = math.huge
    local chosenTeleport = nil
    local y = game.PlaceId

    local TableLocations = {}

    if y == 2753915549 then
        TableLocations = {
            ["Sky3"] = Vector3.new(-7894, 5547, -380),
            ["Sky3Exit"] = Vector3.new(-4607, 874, -1667),
            ["UnderWater"] = Vector3.new(61163, 11, 1819),
            ["Underwater City"] = Vector3.new(61165.19140625, 0.18704631924629211, 1897.379150390625),
            ["Pirate Village"] = Vector3.new(-1242.4625244140625, 4.787059783935547, 3901.282958984375),
            ["UnderwaterExit"] = Vector3.new(4050, -1, -1814)
        }
    elseif y == 4442272183 then
        TableLocations = {
            ["Swan Mansion"] = Vector3.new(-390, 332, 673),
            ["Swan Room"] = Vector3.new(2285, 15, 905),
            ["Cursed Ship"] = Vector3.new(923, 126, 32852),
            ["Zombie Island"] = Vector3.new(-6509, 83, -133)
        }
    elseif y == 7449423635 then
        TableLocations = {
            ["Floating Turtle"] = Vector3.new(-12462, 375, -7552),
            ["Hydra Island"] = Vector3.new(5657.88623046875, 1013.0790405273438, -335.4996337890625),
            ["Mansion"] = Vector3.new(-12462, 375, -7552),
            ["Castle"] = Vector3.new(-5036, 315, -3179),
            ["Dimensional Shift"] = Vector3.new(-2097.3447265625, 4776.24462890625, -15013.4990234375),
            ["Beautiful Pirate"] = Vector3.new(5319, 23, -93),
            ["Beautiful Room"] = Vector3.new(5314.58203, 22.5364361, -125.942276, 1, 2.14762768e-08, -1.99111154e-13, -2.14762768e-08, 1, -3.0510602e-08, 1.98455903e-13, 3.0510602e-08, 1),
            ["Temple of Time"] = Vector3.new(28286, 14897, 103)
        }
    end

    for _, v in pairs(TableLocations) do
        local dist = (v - vcspos).Magnitude
        if dist < minDist then
            minDist = dist
            chosenTeleport = v
        end
    end

    local playerPos = game.Players.LocalPlayer.Character.HumanoidRootPart.Position
    if minDist <= (vcspos - playerPos).Magnitude then
        return chosenTeleport
    end
end

local ISLANDS = {
	["WindMill"] = CFrame.new(979.79895019531, 16.516613006592, 1429.0466308594),
	["Marine"] = CFrame.new(-2566.4296875, 6.8556680679321, 2045.2561035156),
	["Middle Town"] = CFrame.new(-690.33081054688, 15.09425163269, 1582.2380371094),
	["Jungle"] = CFrame.new(-1612.7957763672, 36.852081298828, 149.12843322754),
	["Pirate Village"] = CFrame.new(-1181.3093261719, 4.7514905929565, 3803.5456542969),
	["Desert"] = CFrame.new(944.15789794922, 20.919729232788, 4373.3002929688),
	["Snow Island"] = CFrame.new(1347.8067626953, 104.66806030273, -1319.7370605469),
	["MarineFord"] = CFrame.new(-4914.8212890625, 50.963626861572, 4281.0278320313),
	["Sky Island 1"] = CFrame.new(-4869.1025390625, 733.46051025391, -2667.0180664063),
	["Magma Village"] = CFrame.new(-5247.7163085938, 12.883934020996, 8504.96875),
	["Fountain City"] = CFrame.new(5127.1284179688, 59.501365661621, 4105.4458007813),
	["Shank Room"] = CFrame.new(-1442.16553, 29.8788261, -28.3547478),
	["Mob Island"] = CFrame.new(-2850.20068, 7.39224768, 5354.99268),
	["The Cafe"] = CFrame.new(-380.47927856445, 77.220390319824, 255.82550048828),
	["Frist Spot"] = CFrame.new(-11.311455726624, 29.276733398438, 2771.5224609375),
	["Dark Area"] = CFrame.new(3780.0302734375, 22.652164459229, -3498.5859375),
	["Flamingo Mansion"] = CFrame.new(-483.73370361328, 332.0383605957, 595.32708740234),
	["Flamingo Room"] = CFrame.new(2284.4140625, 15.152037620544, 875.72534179688),
	["Factory"] = CFrame.new(424.12698364258, 211.16171264648, -427.54049682617),
	["Zombie Island"] = CFrame.new(-5622.033203125, 492.19604492188, -781.78552246094),
	["Two Snow Mountain"] = CFrame.new(753.14288330078, 408.23559570313, -5274.6147460938),
	["Punk Hazard"] = CFrame.new(-6127.654296875, 15.951762199402, -5040.2861328125),
	["Cursed Ship"] = CFrame.new(923.40197753906, 125.05712890625, 32885.875),
	["Ice Castle"] = CFrame.new(6148.4116210938, 294.38687133789, -6741.1166992188),
	["Forgotten Island"] = CFrame.new(-3032.7641601563, 317.89672851563, -10075.373046875),
	["Ussop Island"] = CFrame.new(4816.8618164063, 8.4599885940552, 2863.8195800781),
	["Mini Sky Island"] = CFrame.new(-288.74060058594, 49326.31640625, -35248.59375),
	["Great Tree"] = CFrame.new(2681.2736816406, 1682.8092041016, -7190.9853515625),
	["Castle On The Sea"] = CFrame.new(-5074.45556640625, 314.5155334472656, -2991.054443359375),
	["MiniSky"] = CFrame.new(-260.65557861328, 49325.8046875, -35253.5703125),
	["Port Town"] = CFrame.new(-290.7376708984375, 6.729952812194824, 5343.5537109375),
	["Hydra Island"] = CFrame.new(5255.1049, 1004.1949, 344.7700),
	["Floating Turtle"] = CFrame.new(-13274.528320313, 531.82073974609, -7579.22265625),
	["Haunted Castle"] = CFrame.new(-9515.3720703125, 164.00624084473, 5786.0610351562),
	["Ice Cream Island"] = CFrame.new(-902.56817626953, 79.93204498291, -10988.84765625),
	["Peanut Island"] = CFrame.new(-2062.7475585938, 50.473892211914, -10232.568359375),
	["Cake Island"] = CFrame.new(-1884.7747802734375, 19.327526092529297, -11666.8974609375),
	["Cocoa Island"] = CFrame.new(87.94276428222656, 73.55451202392578, -12319.46484375),
	["Candy Island"] = CFrame.new(-1014.4241943359375, 149.11068725585938, -14555.962890625),
	["Tiki Outpost"] = CFrame.new(-16218.6826, 9.08636189, 445.618408, -0.0610186495, 1.10512588e-09, -0.99813664, -1.83458475e-08, 1, 2.22871765e-09, 0.99813664, 1.84476558e-08, -0.0610186495),
}
local ISLAND_LISTS = {
	{ "WindMill", "Marine", "Middle Town", "Jungle", "Pirate Village", "Desert", "Snow Island", "MarineFord", "Colosseum", "Sky Island 1", "Sky Island 2", "Sky Island 3", "Prison", "Magma Village", "Under Water Island", "Fountain City", "Shank Room", "Mob Island" },
	{ "The Cafe", "Frist Spot", "Dark Area", "Flamingo Mansion", "Flamingo Room", "Green Zone", "Factory", "Colossuim", "Zombie Island", "Two Snow Mountain", "Punk Hazard", "Cursed Ship", "Ice Castle", "Forgotten Island", "Ussop Island", "Mini Sky Island" },
	{ "Mansion", "Port Town", "Great Tree", "Castle On The Sea", "MiniSky", "Hydra Island", "Floating Turtle", "Haunted Castle", "Ice Cream Island", "Peanut Island", "Cake Island", "Cocoa Island", "Candy Island", "Tiki Outpost" },
}

local CODES = {
	"KITTGAMING",
	"ENYU_IS_PRO",
	"FUDD10",
	"BIGNEWS",
	"THEGREATACE",
	"SUB2GAMERROBOT_EXP1",
	"STRAWHATMAIME",
	"SUB2OFFICIALNOOBIE",
	"SUB2NOOBMASTER123",
	"SUB2DAIGROCK",
	"AXIORE",
	"TANTAIGAMIMG",
	"STRAWHATMAINE",
	"JCWK",
	"FUDD10_V2",
	"SUB2FER999",
	"MAGICBIS",
	"TY_FOR_WATCHING",
	"STARCODEHEO",
	"NOOB_REFUND",
	"SUB2GAMERROBOT_RESET1",
	"Sub2UncleKizaru",
}

------------------------------------------------------------
-- Bewegung (Tween + Noclip)
------------------------------------------------------------
local function requestEntrance(pos)
	pcall(function() CommF:InvokeServer("requestEntrance", pos) end)
	local root = getRoot()
	if root then root.CFrame = root.CFrame + Vector3.new(0, 50, 0) end
	task.wait(0.5)
end

local function stopTween()
	if instance.tween then pcall(function() instance.tween:Cancel() end) end
	instance.tween, instance.tweenGoal = nil, nil
	pcall(function()
		local root = getRoot()
		local clip = root and root:FindFirstChild("BodyClip")
		if clip then clip:Destroy() end
	end)
end

local function topos(cf)
	local char, root = getChar(), getRoot()
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum and hum.Health > 0) then return end

	local dist = (cf.Position - root.Position).Magnitude
	if dist <= 60 then
		if instance.tween then pcall(function() instance.tween:Cancel() end); instance.tween = nil end
		root.CFrame = cf
		root.AssemblyLinearVelocity = Vector3.zero
		return
	end

	-- Teleporter (Eingänge) nutzen, wenn sie näher am Ziel liegen
	local ok, nearest = pcall(CheckNearestTeleporter, cf)
	if ok and nearest then requestEntrance(nearest) return end

	-- läuft bereits ein Tween zum (fast) selben Ziel? dann nicht neu starten
	if instance.tween and instance.tweenGoal and (instance.tweenGoal.Position - cf.Position).Magnitude < 5 then
		return
	end
	if instance.tween then pcall(function() instance.tween:Cancel() end) end
	instance.tweenGoal = cf
	instance.tween = TweenService:Create(
		root,
		TweenInfo.new(dist / math.max(C.tweenSpeed, 50), Enum.EasingStyle.Linear),
		{ CFrame = cf }
	)
	instance.tween:Play()
end

-- Noclip + BodyClip, solange etwas läuft
task.spawn(function()
	while instance.alive do
		task.wait(0.2)
		pcall(function()
			local root = getRoot()
			if not root then return end
			local clip = root:FindFirstChild("BodyClip")
			if farmActive() or instance.traveling then
				if not clip then
					clip = Instance.new("BodyVelocity")
					clip.Name = "BodyClip"
					clip.MaxForce = Vector3.new(100000, 100000, 100000)
					clip.Velocity = Vector3.zero
					clip.Parent = root
				end
			elseif clip then
				clip:Destroy()
			end
		end)
	end
end)

addConn(RunSvc.Stepped:Connect(function()
	if not (farmActive() or instance.traveling) then return end
	local char = plr.Character
	if not char then return end
	for _, v in ipairs(char:GetDescendants()) do
		if v:IsA("BasePart") then v.CanCollide = false end
	end
end))

------------------------------------------------------------
-- Waffe / Haki / Angriff
------------------------------------------------------------
local WEAPON_TYPES = { "Melee", "Sword", "Gun", "Blox Fruit" }

local function autoBuso()
	local char = plr.Character
	if char and not char:FindFirstChild("HasBuso") then
		pcall(function() CommF:InvokeServer("Buso") end)
	end
end

local function equipWeapon()
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local held = char:FindFirstChildOfClass("Tool")
	if held and held.ToolTip == C.weapon then return end
	local backpack = plr:FindFirstChild("Backpack")
	if not backpack then return end
	for _, t in ipairs(backpack:GetChildren()) do
		if t:IsA("Tool") and t.ToolTip == C.weapon then
			pcall(function() hum:EquipTool(t) end)
			return
		end
	end
end

local attackRemotes
local function getAttackRemotes()
	if attackRemotes then return attackRemotes end
	local mods = RS:FindFirstChild("Modules")
	local net  = mods and mods:FindFirstChild("Net")
	local a = net and net:FindFirstChild("RE/RegisterAttack")
	local h = net and net:FindFirstChild("RE/RegisterHit")
	if a and h then attackRemotes = { a, h } end
	return attackRemotes
end

-- Greift nur Gegner aus workspace.Enemies an (keine Spieler)
local function fastAttackTick()
	local char = plr.Character
	if not (char and isAliveModel(char)) then return end
	local tool = char:FindFirstChildOfClass("Tool")
	if not tool or tool.ToolTip == "Gun" then return end

	local list, basePart = {}, nil
	for _, e in ipairs(Enemies:GetChildren()) do
		local head = e:FindFirstChild("Head")
		if head and isAliveModel(e) and plr:DistanceFromCharacter(head.Position) < C.attackDistance then
			table.insert(list, { e, head })
			basePart = head
		end
	end
	if #list == 0 then return end

	local left = tool:FindFirstChild("LeftClickRemote")
	if left then
		for _, d in ipairs(list) do
			local hrp = d[1]:FindFirstChild("HumanoidRootPart")
			if hrp then
				pcall(function() left:FireServer((hrp.Position - char:GetPivot().Position).Unit, 1) end)
			end
		end
	else
		local r = getAttackRemotes()
		if r then
			pcall(function()
				r[1]:FireServer(0)
				r[2]:FireServer(basePart, list)
			end)
		end
	end
end

task.spawn(function()
	while instance.alive do
		task.wait(C.attackDelay)
		if C.fastAttack and farmActive() then pcall(fastAttackTick) end
	end
end)

------------------------------------------------------------
-- Mobs holen / Kill-Logik
------------------------------------------------------------
local PosMon, MonFarm, StartBring = nil, nil, false

local function prepareEnemy(e, size)
	local hrp = e:FindFirstChild("HumanoidRootPart")
	local hum = e:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) then return end
	pcall(function()
		hrp.Size = Vector3.new(size, size, size)
		hrp.CanCollide = false
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		local head = e:FindFirstChild("Head")
		if head then head.CanCollide = false end
	end)
end

task.spawn(function()
	while instance.alive do
		task.wait()
		if C.bringMob and StartBring and PosMon then
			pcall(function()
				local root = getRoot()
				if not root then return end
				for _, v in ipairs(Enemies:GetChildren()) do
					local hrp = v:FindFirstChild("HumanoidRootPart")
					if (v.Name == MonFarm or v.Name == Mon) and hrp and isAliveModel(v)
						and (hrp.Position - root.Position).Magnitude <= 350 then
						hrp.CFrame = PosMon
						hrp.CanCollide = false
						hrp.Transparency = 1
						local hum = v:FindFirstChildOfClass("Humanoid")
						hum.WalkSpeed, hum.JumpPower = 0, 0
						if sethiddenproperty then
							pcall(sethiddenproperty, plr, "SimulationRadius", math.huge)
						end
					end
				end
			end)
		end
	end
end)

-- Hovert über dem Gegner und kämpft, bis er tot ist oder stopFn() true liefert
local function killEnemy(id, enemy, stopFn, size)
	local started = os.clock()
	while instance.alive and instance.runId == id and enemy.Parent and isAliveModel(enemy)
		and os.clock() - started < 40 and not stopFn() do
		local hrp = enemy:FindFirstChild("HumanoidRootPart")
		if not hrp then break end
		if C.autoBuso then autoBuso() end
		equipWeapon()
		instance.hasTarget = true
		PosMon  = hrp.CFrame
		MonFarm = enemy.Name
		StartBring = true
		prepareEnemy(enemy, size or 70)
		topos(hrp.CFrame * CFrame.new(0, C.farmHeight, 0))
		if not C.fastAttack then clickAttack() end
		RunSvc.Heartbeat:Wait()
	end
	instance.hasTarget = false
	StartBring = false
end

------------------------------------------------------------
-- Auto Farm Level
------------------------------------------------------------
local function questState()
	local ok, visible, title = pcall(function()
		local q = plr.PlayerGui.Main.Quest
		return q.Visible, q.Container.QuestTitle.Title.Text
	end)
	if ok then return visible, title end
	return false, ""
end

local function findEnemy(name)
	local root = getRoot()
	local best, bd = nil, math.huge
	for _, v in ipairs(Enemies:GetChildren()) do
		local hrp = v:FindFirstChild("HumanoidRootPart")
		if v.Name == name and hrp and isAliveModel(v) then
			local d = root and (hrp.Position - root.Position).Magnitude or 0
			if d < bd then best, bd = v, d end
		end
	end
	return best
end

local function farmLevelStep(id)
	CheckQuest()
	if not Mon then return end
	local root = getRoot()
	if not root then return end

	if C.useQuest then
		local visible, title = questState()
		if visible and not title:find(NameMon, 1, true) then
			StartBring = false
			pcall(function() CommF:InvokeServer("AbandonQuest") end)
			return
		end
		if not visible then
			StartBring = false
			topos(CFrameQuest)
			if (root.Position - CFrameQuest.Position).Magnitude <= 20 then
				pcall(function() CommF:InvokeServer("StartQuest", NameQuest, LevelQuest) end)
				task.wait(0.3)
			end
			return
		end
	end

	local enemy = findEnemy(Mon)
	if enemy then
		killEnemy(id, enemy, function() return not C.autoFarm end, 70)
	else
		StartBring = false
		topos(CFrameMon)
		local spawned = RS:FindFirstChild(Mon)
		local srp = spawned and spawned:FindFirstChild("HumanoidRootPart")
		if srp then topos(srp.CFrame * CFrame.new(0, 20, 0)) end
	end
end

local function auraStep(id)
	local root = getRoot()
	if not root then return end
	local best, bd = nil, math.huge
	for _, v in ipairs(Enemies:GetChildren()) do
		local hrp = v:FindFirstChild("HumanoidRootPart")
		if hrp and isAliveModel(v) then
			local d = (hrp.Position - root.Position).Magnitude
			if d <= C.auraRange and d < bd then best, bd = v, d end
		end
	end
	if best then
		killEnemy(id, best, function() return not C.mobAura end, 60)
	else
		task.wait(0.2)
	end
end

local function chestStep()
	local root = getRoot()
	if not root then return end
	local best, bd = nil, math.huge
	for _, ch in ipairs(CollectionSvc:GetTagged("_ChestTagged")) do
		if not ch:GetAttribute("IsDisabled") then
			local d = (ch:GetPivot().Position - root.Position).Magnitude
			if d < bd then best, bd = ch, d end
		end
	end
	if best then topos(CFrame.new(best:GetPivot().Position)) else task.wait(0.5) end
end

local function startLoops()
	task.spawn(function()
		while instance.alive do
			task.wait()
			local id = instance.runId
			if C.autoFarm then
				local ok, err = pcall(farmLevelStep, id)
				if not ok then warn("[BloxFruits] Farm: " .. tostring(err)) task.wait(0.5) end
			elseif C.mobAura then
				pcall(auraStep, id)
			elseif C.farmChest then
				pcall(chestStep)
			else
				StartBring = false
				task.wait(0.2)
			end
		end
	end)
end

------------------------------------------------------------
-- Skills / Stats / Services
------------------------------------------------------------
local SKILLS = {
	{ field = "skillZ", key = Enum.KeyCode.Z },
	{ field = "skillX", key = Enum.KeyCode.X },
	{ field = "skillC", key = Enum.KeyCode.C },
	{ field = "skillV", key = Enum.KeyCode.V },
	{ field = "skillF", key = Enum.KeyCode.F },
}

local STAT_DEFS = {
	{ field = "statMelee",   name = "Melee" },
	{ field = "statDefense", name = "Defense" },
	{ field = "statSword",   name = "Sword" },
	{ field = "statGun",     name = "Gun" },
	{ field = "statFruit",   name = "Demon Fruit" },
}

local function startServices()
	-- Skills (nur mit Ziel in Reichweite)
	task.spawn(function()
		while instance.alive do
			task.wait(0.3)
			if farmActive() and instance.hasTarget then
				for _, s in ipairs(SKILLS) do
					if C[s.field] then pressKey(s.key); task.wait(0.05) end
				end
			end
		end
	end)

	-- Stats
	task.spawn(function()
		while instance.alive do
			task.wait(1)
			if C.autoStat then
				pcall(function()
					local points = plr.Data.Points.Value
					if points >= C.statPoints then
						for _, s in ipairs(STAT_DEFS) do
							if C[s.field] then
								CommF:InvokeServer("AddPoint", s.name, C.statPoints)
							end
						end
					end
				end)
			end
		end
	end)

	-- Walk on Water
	task.spawn(function()
		while instance.alive do
			task.wait(0.5)
			pcall(function()
				workspace.Map["WaterBase-Plane"].Size = Vector3.new(1000, C.walkWater and 112 or 80, 1000)
			end)
		end
	end)
end

addConn(UIS.JumpRequest:Connect(function()
	if not C.infJump then return end
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end) end
end))

addConn(plr.Idled:Connect(function()
	if not C.antiAfk then return end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end))

------------------------------------------------------------
-- Teleport
------------------------------------------------------------
local function travelToIsland(name)
	local cf = ISLANDS[name]
	if not cf then Hub:Notify("Unbekannte Insel: " .. tostring(name), 3) return end
	instance.runId = instance.runId + 1
	local id = instance.runId
	instance.traveling = true
	task.spawn(function()
		local started = os.clock()
		while instance.alive and instance.runId == id and os.clock() - started < 180 do
			local root = getRoot()
			if root and (root.Position - cf.Position).Magnitude < 15 then break end
			topos(cf)
			task.wait(0.1)
		end
		if instance.runId == id then
			instance.traveling = false
			stopTween()
		end
	end)
end

local function islandList()
	local out = {}
	for _, n in ipairs(ISLAND_LISTS[World1 and 1 or World2 and 2 or 3]) do
		if ISLANDS[n] then table.insert(out, n) end
	end
	return out
end

------------------------------------------------------------
-- Server
------------------------------------------------------------
local function serverHop()
	local placeId = game.PlaceId
	local candidates = {}
	local ok, response = pcall(function()
		local url = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?sortOrder=Asc&limit=100"
		return HttpSvc:JSONDecode(game:HttpGet(url))
	end)
	if ok and response and response.data then
		for _, s in ipairs(response.data) do
			if s.id ~= game.JobId and s.playing < s.maxPlayers then
				table.insert(candidates, s.id)
			end
		end
	end
	if #candidates > 0 then
		TeleportSvc:TeleportToPlaceInstance(placeId, candidates[math.random(#candidates)], plr)
	else
		TeleportSvc:Teleport(placeId, plr)
	end
end

local function redeemCode(code)
	pcall(function() Remotes.Redeem:InvokeServer(code) end)
end

local function fpsBoost()
	pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
	for _, v in ipairs(game:GetDescendants()) do
		if v:IsA("Part") or v:IsA("UnionOperation") or v:IsA("CornerWedgePart") or v:IsA("TrussPart") then
			pcall(function() v.Material = Enum.Material.Plastic; v.Reflectance = 0 end)
		elseif v:IsA("Decal") or v:IsA("Texture") then
			pcall(function() v.Transparency = 1 end)
		elseif v:IsA("ParticleEmitter") or v:IsA("Trail") then
			pcall(function() v.Lifetime = NumberRange.new(0) end)
		elseif v:IsA("Fire") or v:IsA("SpotLight") or v:IsA("Smoke") then
			pcall(function() v.Enabled = false end)
		end
	end
end

local function removeFog()
	pcall(function() Lighting.LightingLayers:Destroy() end)
	pcall(function() Lighting.Sky:Destroy() end)
	Lighting.FogEnd = 9e9
end

------------------------------------------------------------
-- ESP (Highlights)
------------------------------------------------------------
local espMarks = {}

local function mark(target, color, label)
	if not target or espMarks[target] then return end
	local hl = Instance.new("Highlight")
	hl.FillColor, hl.OutlineColor = color, color
	hl.FillTransparency = 0.6
	hl.Adornee = target
	hl.Parent = target
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(120, 20)
	bb.AlwaysOnTop = true
	bb.StudsOffset = Vector3.new(0, 3, 0)
	bb.Adornee = target:IsA("Model") and (target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart")) or target
	local t = Instance.new("TextLabel", bb)
	t.Size, t.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	t.TextColor3, t.TextStrokeTransparency, t.TextScaled = color, 0.4, true
	t.Text = label
	bb.Parent = target
	espMarks[target] = { hl, bb }
	table.insert(instance.created, hl)
	table.insert(instance.created, bb)
end

local function clearMarks(filter)
	for target, objs in pairs(espMarks) do
		if not filter or filter(target) then
			for _, o in ipairs(objs) do pcall(function() o:Destroy() end) end
			espMarks[target] = nil
		end
	end
end

task.spawn(function()
	while instance.alive do
		task.wait(1.5)
		pcall(function()
			if C.espChest then
				for _, ch in ipairs(CollectionSvc:GetTagged("_ChestTagged")) do
					if not ch:GetAttribute("IsDisabled") then mark(ch, Color3.fromRGB(255, 215, 0), "Chest") end
				end
			end
			if C.espFruit then
				for _, d in ipairs(workspace:GetChildren()) do
					if d.Name:find("Fruit") and (d:IsA("Tool") or d:IsA("Model")) then
						mark(d, Color3.fromRGB(255, 80, 200), d.Name)
					end
				end
			end
			if C.espPlayer then
				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= plr and p.Character then mark(p.Character, Color3.fromRGB(80, 200, 255), p.Name) end
				end
			end
			-- Verwaiste Marken entfernen
			clearMarks(function(t) return not t.Parent end)
		end)
	end
end)

------------------------------------------------------------
-- Config speichern / laden
------------------------------------------------------------
local CFG_FIELDS = {
	"autoFarm", "useQuest", "mobAura", "farmChest", "fastAttack", "bringMob", "autoBuso",
	"walkWater", "infJump", "antiAfk", "autoStat", "statMelee", "statDefense", "statSword",
	"statGun", "statFruit", "skillZ", "skillX", "skillC", "skillV", "skillF",
	"espChest", "espFruit", "espPlayer", "weapon", "island", "code", "statPoints",
	"farmHeight", "auraRange", "attackDistance", "attackDelay", "tweenSpeed",
}

local function saveConfig(silent)
	if not hasFileIO then
		if silent ~= true then Hub:Notify("Dateizugriff nicht verfügbar", 3) end
		return
	end
	local data = {}
	for _, f in ipairs(CFG_FIELDS) do data[f] = C[f] end
	local ok = pcall(function() writefile(CFG_FILE, HttpSvc:JSONEncode(data)) end)
	if silent ~= true then
		Hub:Notify(ok and "Blox Fruits: Config gespeichert" or "Blox Fruits: Speichern fehlgeschlagen", 3)
	end
end

local function loadConfig()
	if not (hasFileIO and isfile(CFG_FILE)) then Hub:Notify("Keine Config gefunden", 3) return end
	local ok, data = pcall(function() return HttpSvc:JSONDecode(readfile(CFG_FILE)) end)
	if not (ok and type(data) == "table") then Hub:Notify("Config ungültig", 3) return end
	for _, f in ipairs(CFG_FIELDS) do
		if data[f] ~= nil then C[f] = data[f] end
	end
	Hub:Notify("Blox Fruits: Config geladen (Script neu ausführen, um die UI zu aktualisieren)", 5)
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
			Hub:Notify("Ungültige Taste: " .. t, 3)
		end
		box:Set(C[nameField])
	end)
	box:Set(C[nameField])
	return box
end

-- Auswahl per Textbox mit Prüfung gegen eine Liste
local function pickBox(label, list, field, onChange)
	local box
	box = tab:AddTextbox(label, table.concat(list, " / "):sub(1, 40), function(text)
		local t = tostring(text or ""):match("^%s*(.-)%s*$")
		local hit
		for _, v in ipairs(list) do
			if v:lower() == t:lower() then hit = v break end
		end
		if hit then
			C[field] = hit
			if onChange then onChange(hit) end
		else
			Hub:Notify("Ungültig: " .. t .. "  (" .. table.concat(list, ", "):sub(1, 150) .. ")", 6)
		end
		box:Set(C[field])
	end)
	box:Set(C[field])
	return box
end

local farmT, auraT, skillT

local function setFarmFlag(field, v)
	C[field] = v
	instance.runId = instance.runId + 1
	if not farmActive() then
		stopTween()
		StartBring = false
	end
end

tab:AddSection("Auto Farm")
farmT = tab:AddToggle("Auto Farm Level", C.autoFarm, function(v) setFarmFlag("autoFarm", v) end)
tab:AddToggle("Quests annehmen", C.useQuest, function(v) C.useQuest = v end)
auraT = tab:AddToggle("Kill Near / Mob Aura", C.mobAura, function(v) setFarmFlag("mobAura", v) end)
tab:AddSlider("Aura-Reichweite", 50, 5000, C.auraRange, function(v) C.auraRange = v end, 50)
tab:AddToggle("Auto Farm Chests", C.farmChest, function(v) setFarmFlag("farmChest", v) end)
pickBox("Waffentyp", WEAPON_TYPES, "weapon")
tab:AddToggle("Mobs heranholen", C.bringMob, function(v) C.bringMob = v end)
tab:AddToggle("Fast Attack", C.fastAttack, function(v) C.fastAttack = v end)
tab:AddSlider("Angriffs-Reichweite", 20, 150, C.attackDistance, function(v) C.attackDistance = v end, 5)
tab:AddSlider("Farm-Höhe", 10, 60, C.farmHeight, function(v) C.farmHeight = v end, 1)
tab:AddSlider("Tween-Speed", 100, 400, C.tweenSpeed, function(v) C.tweenSpeed = v end, 10)
tab:AddToggle("Auto Buso Haki", C.autoBuso, function(v) C.autoBuso = v end)
bindBox("Farm-Taste", "farmKey", "farmKeyName")
bindBox("Aura-Taste", "auraKey", "auraKeyName")

tab:AddSection("Skills")
skillT = tab:AddToggle("Alle Skills", C.skillZ and C.skillX and C.skillC and C.skillV and C.skillF, function(v)
	for _, s in ipairs(SKILLS) do C[s.field] = v end
end)
for _, s in ipairs(SKILLS) do
	tab:AddToggle("Auto Skill " .. s.key.Name, C[s.field], function(v) C[s.field] = v end)
end
bindBox("Skill-Taste (alle an/aus)", "skillKey", "skillKeyName")

tab:AddSection("Stats")
for _, s in ipairs(STAT_DEFS) do
	tab:AddToggle(s.name, C[s.field], function(v) C[s.field] = v end)
end
tab:AddSlider("Punkte pro Upgrade", 1, 100, C.statPoints, function(v) C.statPoints = v end, 1)
tab:AddToggle("Auto Stats", C.autoStat, function(v) C.autoStat = v end)

tab:AddSection("Teleport")
local islands = islandList()
pickBox("Insel", #islands > 0 and islands or { "-" }, "island")
tab:AddButton("Inseln anzeigen", function() Hub:Notify(table.concat(islands, ", "), 10) end)
tab:AddButton("Zur Insel teleportieren", function()
	if C.island == "" then Hub:Notify("Erst eine Insel wählen", 3) return end
	travelToIsland(C.island)
end)
tab:AddButton("Teleport stoppen", function()
	instance.runId = instance.runId + 1
	instance.traveling = false
	stopTween()
end)
tab:AddButton("Sea 1", function() pcall(function() CommF:InvokeServer("TravelMain") end) end)
tab:AddButton("Sea 2", function() pcall(function() CommF:InvokeServer("TravelDressrosa") end) end)
tab:AddButton("Sea 3", function() pcall(function() CommF:InvokeServer("TravelZou") end) end)

tab:AddSection("Bewegung")
tab:AddToggle("Auf Wasser laufen", C.walkWater, function(v) C.walkWater = v end)
tab:AddToggle("Infinite Jump", C.infJump, function(v) C.infJump = v end)
tab:AddToggle("Anti AFK", C.antiAfk, function(v) C.antiAfk = v end)

tab:AddSection("ESP")
tab:AddToggle("ESP Chests", C.espChest, function(v)
	C.espChest = v
	if not v then clearMarks(function(t) return CollectionSvc:HasTag(t, "_ChestTagged") end) end
end)
tab:AddToggle("ESP Früchte", C.espFruit, function(v)
	C.espFruit = v
	if not v then clearMarks(function(t) return t.Name:find("Fruit") ~= nil end) end
end)
tab:AddToggle("ESP Spieler", C.espPlayer, function(v)
	C.espPlayer = v
	if not v then clearMarks(function(t) return Players:GetPlayerFromCharacter(t) ~= nil end) end
end)

tab:AddSection("Shop")
tab:AddButton("Geppo kaufen", function() pcall(function() CommF:InvokeServer("BuyHaki", "Geppo") end) end)
tab:AddButton("Buso Haki kaufen", function() pcall(function() CommF:InvokeServer("BuyHaki", "Buso") end) end)
tab:AddButton("Soru kaufen", function() pcall(function() CommF:InvokeServer("BuyHaki", "Soru") end) end)
tab:AddButton("Observation Haki kaufen", function() pcall(function() CommF:InvokeServer("KenTalk", "Buy") end) end)

tab:AddSection("Misc")
tab:AddButton("Piraten beitreten", function() pcall(function() CommF:InvokeServer("SetTeam", "Pirates") end) end)
tab:AddButton("Marine beitreten", function() pcall(function() CommF:InvokeServer("SetTeam", "Marines") end) end)
tab:AddButton("Alle Codes einlösen", function()
	task.spawn(function()
		for _, code in ipairs(CODES) do redeemCode(code); task.wait(0.4) end
		Hub:Notify("Blox Fruits: Codes gesendet", 3)
	end)
end)
tab:AddTextbox("Code", "Code eingeben", function(text) C.code = tostring(text or "") end):Set(C.code)
tab:AddButton("Code einlösen", function()
	if C.code ~= "" then redeemCode(C.code) end
end)
tab:AddButton("FPS Boost", fpsBoost)
tab:AddButton("Nebel entfernen", removeFog)
tab:AddButton("Rejoin", function() TeleportSvc:Teleport(game.PlaceId, plr) end)
tab:AddButton("Server Hop", serverHop)

tab:AddSection("Config")
tab:AddToggle("Auto Save Config", C.autoSave, function(v) C.autoSave = v end)
tab:AddButton("Config speichern", function() saveConfig() end)
tab:AddButton("Config laden", loadConfig)

tab:AddSection("Blox Fruits")
tab:AddButton("Blox Fruits entladen", function()
	C.autoFarm, C.mobAura, C.farmChest = false, false, false
	destroyInstance(instance)
	if G.BF_Instance == instance then G.BF_Instance = nil end
	Hub:Notify("Blox Fruits entladen", 3)
end)

------------------------------------------------------------
-- Tastatur-Eingaben
------------------------------------------------------------
addConn(UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	local kc = input.KeyCode
	if kc == C.farmKey then
		farmT:Set(not farmT:Get())
	elseif kc == C.auraKey then
		auraT:Set(not auraT:Get())
	elseif kc == C.skillKey then
		skillT:Set(not skillT:Get())
	end
end))

-- Auto-Save alle 30 s
task.spawn(function()
	while instance.alive do
		task.wait(30)
		if C.autoSave and instance.alive then pcall(saveConfig, true) end
	end
end)

startServices()
startLoops()

Hub:Notify("Blox Fruits geladen", 4)
