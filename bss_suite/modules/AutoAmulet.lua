local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Import = ...
local Config = Import("core/Config.lua")
local State = Import("core/State.lua")

local AmuletsMod = require(ReplicatedStorage:WaitForChild("Amulets"))

local AutoAmulet = { Active = false }
local busy = false
local conns = {}

local TIER_RANK = { Bronze = 1, Silver = 2, Gold = 3, Diamond = 4, Supreme = 5 }

local function getGroup(amuletType)
	local ok, g = pcall(AmuletsMod.GetGroup, amuletType)
	return (ok and g) or tostring(amuletType):gsub("^%S+%s+", ""):gsub("%s+Amulet$", "")
end

local function formatParams(p)
	if type(p) ~= "table" or next(p) == nil then return "" end
	local keys = {}
	for k in pairs(p) do table.insert(keys, k) end
	table.sort(keys)
	local out = {}
	for _, k in ipairs(keys) do
		local v = p[k]
		if type(v) == "table" then
			local sub = {}
			for _, sv in pairs(v) do table.insert(sub, tostring(sv)) end
			table.sort(sub)
			table.insert(out, tostring(k) .. "=" .. table.concat(sub, ","))
		else
			table.insert(out, tostring(k) .. "=" .. tostring(v))
		end
	end
	return ":" .. table.concat(out, ";")
end

local function getModKey(m)
	return tostring(m.Type) .. formatParams(m.Params)
end

local function getMaxRolls(amuletType)
	local map = {}
	local ok, def = pcall(AmuletsMod.GetTypeDef, amuletType)
	if not ok or type(def) ~= "table" or type(def.Mods) ~= "table" then return map end
	local function walk(m)
		if type(m.Pool) == "table" then
			for _, sub in ipairs(m.Pool) do walk(sub) end
		elseif m.Type and m.Value then
			local maxV = type(m.Value) == "table" and (m.Value[2] or m.Value[1]) or m.Value
			if type(maxV) == "number" then
				map[getModKey(m)] = { max = maxV, op = m.Op }
			end
		end
	end
	for _, m in ipairs(def.Mods) do walk(m) end
	return map
end

local function scoreAmulet(amuletData, cfg)
	if not amuletData or type(amuletData.Mods) ~= "table" then return -1 end
	local maxMap = getMaxRolls(amuletData.Type)
	local total = 0
	for _, m in ipairs(amuletData.Mods) do
		local w = cfg.Weights and cfg.Weights[getModKey(m)]
		if w and type(m.Value) == "number" then
			local info = maxMap[getModKey(m)]
			local norm = 1
			if info and info.max then
				norm = (info.op == "Mul") and ((m.Value - 1) / math.max(0.001, info.max - 1)) or (m.Value / math.max(0.001, info.max))
			end
			total = total + math.clamp(norm, 0, 1.5) * w
		end
	end
	return total
end

function AutoAmulet.EvaluatePopup(popup, amuletFrame)
	if not AutoAmulet.Active or busy or not (popup.Visible and amuletFrame.Visible) then return end
	busy = true
	task.wait(0.2)

	local stats = State.GetStats()
	local incoming
	for _, inc in pairs(stats.IncomingAmulets or {}) do
		if type(inc) == "table" and inc.Type then incoming = inc break end
	end

	if incoming then
		local group = getGroup(incoming.Type)
		local cfg = Config.AutoAmulet.Amulets[group]
		if cfg and cfg.Enabled then
			local oldAmulet = stats.Amulets and stats.Amulets[group]
			local decision = "Keep Old"

			if not oldAmulet then
				decision = "Replace"
			else
				local oldT = TIER_RANK[tostring(oldAmulet.Type):match("^(%S+)")] or 0
				local newT = TIER_RANK[tostring(incoming.Type):match("^(%S+)")] or 0
				if cfg.AutoReplaceHigherTier and newT > oldT then
					decision = "Replace"
				elseif newT >= oldT then
					decision = (scoreAmulet(incoming, cfg) > scoreAmulet(oldAmulet, cfg)) and "Replace" or "Keep Old"
				end
			end

			local msg = string.format("%s -> %s%s", incoming.Type, decision, Config.AutoAmulet.DryRun and " (Dry)" or "")
			
  		    State.SetStatus("Amulet", msg)
  		    local wb = getgenv().BSS_Suite and getgenv().BSS_Suite.WebBridge
  		    if wb then wb.SendAlert(decision == "Replace" and "success" or "info", "Auto Amulet", msg) end
			print(string.format("[AutoAmulet] %s -> %s (DryRun=%s)", incoming.Type, decision, tostring(Config.AutoAmulet.DryRun)))
			if not Config.AutoAmulet.DryRun then
				local btn = (decision == "Replace") and popup:FindFirstChild("YesButton") or popup:FindFirstChild("NoButton")
				State.ClickButton(btn)
			end
		end
	end

	repeat task.wait(0.2) until not (popup.Visible and amuletFrame.Visible)
	busy = false
end

function AutoAmulet.Start()
	if AutoAmulet.Active then return end
	AutoAmulet.Active = true
	local popup = State.LocalPlayer.PlayerGui.ScreenGui.RewardsPopUp
	local af = popup.AmuletFrame
	table.insert(conns, popup:GetPropertyChangedSignal("Visible"):Connect(function() AutoAmulet.EvaluatePopup(popup, af) end))
	table.insert(conns, af:GetPropertyChangedSignal("Visible"):Connect(function() AutoAmulet.EvaluatePopup(popup, af) end))
end

function AutoAmulet.Stop()
	AutoAmulet.Active = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	table.clear(conns)
end

return AutoAmulet
