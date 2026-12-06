local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Import = ...
local Config = Import("core/Config.lua")
local State = Import("core/State.lua")
local HiveData = Import("modules/HiveData.lua")
local Teleport = Import("modules/Teleport.lua")

local ConstructEvent = ReplicatedStorage.Events:WaitForChild("ConstructHiveCellFromEgg")
local BeePopupEvent = ReplicatedStorage.Events:WaitForChild("BeePopup")

local AutoHiveBuilder = {
	Running = false,
	Status = "Idle",
	OnStatusChanged = nil,
	OnHiveChanged = nil,
}

local function setStatus(msg)
	AutoHiveBuilder.Status = msg
	if AutoHiveBuilder.OnStatusChanged then
		pcall(AutoHiveBuilder.OnStatusChanged, msg)
	end
end

local function getGiftedCounts(bees)
	local counts = {}
	for _, cell in ipairs(bees) do
		if cell.gifted then
			counts[cell.beeType] = (counts[cell.beeType] or 0) + 1
		end
	end
	return counts
end

local function cleanBeeName(name)
	return tostring(name or ""):gsub("^%s*(.-)%s*$", "%1"):gsub("%s+Bee$", "")
end

local function isProtected(beeType, isGifted, giftedCounts)
	local cfg = Config.AutoHiveBuilder
	local clean = cleanBeeName(beeType)
	local rarity = HiveData.GetRarity(clean)
	if cfg.NeverSkipBees and (cfg.NeverSkipBees[clean] or cfg.NeverSkipBees[beeType]) then return true end
	if cfg.NeverSkipRarities and cfg.NeverSkipRarities[rarity] then return true end

	if isGifted then
		if cfg.KeepGiftedDupes and (cfg.KeepGiftedDupes[clean] or cfg.KeepGiftedDupes[beeType]) then
			return true
		end
		-- Keep 1st unique Gifted copy if KeepFirstGifted is enabled
		if cfg.KeepFirstGifted and (giftedCounts[clean] or 0) <= 1 then
			return true
		end
	end
	return false
end

local function readTargetCounts(entry)
	if type(entry) ~= "table" then
		return tonumber(entry) or 0, 0
	end
	if type(entry.gifted) == "boolean" then
		local c = tonumber(entry.count) or 0
		return entry.gifted and 0 or c, entry.gifted and c or 0
	end
	return tonumber(entry.normal) or 0, tonumber(entry.gifted) or 0
end

local function writeTargetEntry(tbl, beeName, nCount, gCount)
	nCount = math.max(0, math.floor(nCount or 0))
	gCount = math.max(0, math.floor(gCount or 0))
	if nCount == 0 and gCount == 0 then
		tbl[beeName] = nil
	else
		tbl[beeName] = { normal = nCount, gifted = gCount }
	end
end

local function applyMilestonesIfReady(snap)
	local cfg = Config.AutoHiveBuilder
	local beeCount = #snap.bees
	for _, rule in ipairs(cfg.PlannedMilestones or {}) do
		if not rule.applied and beeCount >= (tonumber(rule.atBees) or 999) then
			if rule.action == "Replace" and rule.fromBee and rule.toBee then
				local fn, fg = readTargetCounts(cfg.TargetBees[rule.fromBee])
				if rule.fromGifted and fg > 0 then
					fg = fg - 1
				elseif fn > 0 then
					fn = fn - 1
				elseif fg > 0 then
					fg = fg - 1
				end
				writeTargetEntry(cfg.TargetBees, rule.fromBee, fn, fg)
			end
			if rule.toBee then
				local tn, tg = readTargetCounts(cfg.TargetBees[rule.toBee])
				local maxLim = (HiveData.GetRarity(rule.toBee) == "Event") and 1 or snap.unlockedSlots
				if (tn + tg) < maxLim then
					if rule.toGifted then tg = tg + 1 else tn = tn + 1 end
					writeTargetEntry(cfg.TargetBees, rule.toBee, tn, tg)
				end
			end
			rule.applied = true
		end
	end
end

local function findEmptySlot(snap)
	local occupied = {}
	for _, c in ipairs(snap.bees) do
		occupied[c.col .. ":" .. c.row] = true
	end
	local count = 0
	for row = 1, 10 do
		for col = 1, 5 do
			count = count + 1
			if count > snap.unlockedSlots then return nil end
			if not occupied[col .. ":" .. row] then
				return { col = col, row = row }
			end
		end
	end
	return nil
end

local function buildPlan(snap)
	local cfg = Config.AutoHiveBuilder
	local remNormal, remGifted = {}, {}
	local totalConfigured = 0

	for beeName, entry in pairs(cfg.TargetBees or {}) do
		local nCnt, gCnt = readTargetCounts(entry)
		if nCnt > 0 then remNormal[beeName] = nCnt end
		if gCnt > 0 then remGifted[beeName] = gCnt end
		totalConfigured = totalConfigured + nCnt + gCnt
	end

	-- 1. Match Gifted targets with Gifted bees
	local matched = {}
	for i, cell in ipairs(snap.bees) do
		local gNeed = remGifted[cell.beeType] or 0
		if gNeed > 0 and cell.gifted then
			remGifted[cell.beeType] = gNeed - 1
			matched[i] = true
		end
	end
	-- 2. Use remaining Gifted bees to satisfy Normal targets (Gifted >= Normal)
	for i, cell in ipairs(snap.bees) do
		if not matched[i] and cell.gifted then
			local nNeed = remNormal[cell.beeType] or 0
			if nNeed > 0 then
				remNormal[cell.beeType] = nNeed - 1
				matched[i] = true
			end
		end
	end
	-- 3. Match Normal bees with Normal targets
	local nonTargetCells = {}
	for i, cell in ipairs(snap.bees) do
		if not matched[i] then
			local nNeed = remNormal[cell.beeType] or 0
			if nNeed > 0 then
				remNormal[cell.beeType] = nNeed - 1
			else
				table.insert(nonTargetCells, cell)
			end
		end
	end

	local missingEventBee = nil
	local totalNeeded = 0
	for beeName, nNeed in pairs(remNormal) do
		if nNeed > 0 then
			totalNeeded = totalNeeded + nNeed
			if HiveData.GetRarity(beeName) == "Event" and not missingEventBee then
				missingEventBee = beeName
			end
		end
	end
	for beeName, gNeed in pairs(remGifted) do
		if gNeed > 0 then
			totalNeeded = totalNeeded + gNeed
			if HiveData.GetRarity(beeName) == "Event" and not missingEventBee then
				missingEventBee = beeName
			end
		end
	end

	if totalNeeded == 0 then
		return remNormal, remGifted, nil, 0, nil, totalConfigured
	end

	-- Empty unlocked slot takes priority
	local emptySlot = findEmptySlot(snap)
	if emptySlot then
		return remNormal, remGifted, emptySlot, totalNeeded, missingEventBee, totalConfigured
	end

	local giftedCounts = getGiftedCounts(snap.bees)

	-- 1. Unprotected filler cells
	for _, cell in ipairs(nonTargetCells) do
		if not isProtected(cell.beeType, cell.gifted, giftedCounts) then
			return remNormal, remGifted, cell, totalNeeded, missingEventBee, totalConfigured
		end
	end

	-- 2. SacrificePriority (strictly checks both beeType AND gifted status)
	for _, sac in ipairs(cfg.SacrificePriority or {}) do
		local sBee = type(sac) == "table" and sac.bee or tostring(sac)
		local sGifted = type(sac) == "table" and (sac.gifted == true) or false
		for _, cell in ipairs(snap.bees) do
			if cell.beeType == sBee and cell.gifted == sGifted then
				return remNormal, remGifted, cell, totalNeeded, missingEventBee, totalConfigured
			end
		end
	end

	return remNormal, remGifted, nil, totalNeeded, missingEventBee, totalConfigured
end

local function useItemOnCell(col, row, itemName, liveStats)
	local gotBee, gotGifted, done = nil, false, false
	local conn
	conn = BeePopupEvent.OnClientEvent:Connect(function(newBee, newGifted, _, _, success, cCol, cRow)
		if tonumber(cCol) == col and tonumber(cRow) == row then
			if success ~= false and newBee then
				gotBee = cleanBeeName(newBee)
				gotGifted = (newGifted == true)
			end
			done = true
		end
	end)

	local ok = pcall(function()
		ConstructEvent:InvokeServer(col, row, itemName, 1, false)
	end)

	local t0 = os.clock()
	while ok and not done and (os.clock() - t0) < 1.2 do
		task.wait(0.03)
	end
	if conn then conn:Disconnect() end

	if ok and gotBee then
		State.PatchCell(col, row, gotBee, gotGifted)
		if liveStats and liveStats.Eggs and liveStats.Eggs[itemName] then
			liveStats.Eggs[itemName] = math.max(0, liveStats.Eggs[itemName] - 1)
		end
		if AutoHiveBuilder.OnHiveChanged then
			pcall(AutoHiveBuilder.OnHiveChanged, col, row, gotBee, gotGifted)
		end
	elseif ok then
		State.RefreshStats()
		if AutoHiveBuilder.OnHiveChanged then
			pcall(AutoHiveBuilder.OnHiveChanged, col, row, nil, false)
		end
	end
	return gotBee, gotGifted
end

function AutoHiveBuilder.Start()
	if AutoHiveBuilder.Running then return end
	AutoHiveBuilder.Running = true
	setStatus("Tweening to hive...")

	task.spawn(function()
		if not Teleport.To("Own Hive") then
			setStatus("Failed to reach hive")
			AutoHiveBuilder.Running = false
			return
		end

		setStatus("Syncing stats...")
		local liveStats = State.RefreshStats()
		local cfg = Config.AutoHiveBuilder

		while AutoHiveBuilder.Running do
			local snap = HiveData.GetHiveSnapshot(liveStats)
			applyMilestonesIfReady(snap)

			local remNormal, remGifted, targetCell, totalNeeded, missingEventBee, totalConfigured = buildPlan(snap)
			if totalConfigured > snap.unlockedSlots then
				setStatus(string.format("Too many targets (%d/%d)!", totalConfigured, snap.unlockedSlots))
				break
			end
			if totalNeeded == 0 then
				setStatus("Build complete!")
				break
			end
			if not targetCell then
				setStatus("No replaceable cells")
				break
			end

			-- If missing an Event bee, hatch via "<Name> Bee Egg"
			if missingEventBee then
				local eventEgg = missingEventBee .. " Bee Egg"
				local hasEgg = (liveStats.Eggs and liveStats.Eggs[eventEgg] or 0) > 0
				if hasEgg then
					setStatus("Hatching " .. eventEgg .. "...")
					useItemOnCell(targetCell.col, targetCell.row, eventEgg, liveStats)
					task.wait(0.3)
					continue
				else
					setStatus("Missing " .. eventEgg)
					break
				end
			end

			-- Empty slot must hatch a Basic egg before rolling jelly
			if not targetCell.beeType then
				if (liveStats.Eggs and liveStats.Eggs.Basic or 0) > 0 then
					setStatus(string.format("Hatching Basic in [x%d:y%d]", targetCell.col, targetCell.row))
					useItemOnCell(targetCell.col, targetCell.row, "Basic", liveStats)
					task.wait(0.3)
					continue
				else
					setStatus("Need Basic Egg for empty slot")
					break
				end
			end

			local eggType = cfg.EggType or "RoyalJelly"
			if (liveStats.Eggs and liveStats.Eggs[eggType] or 0) <= 0 then
				setStatus("Out of " .. eggType)
				break
			end

			setStatus(string.format("Rolling [x%d:y%d] (%d left)...", targetCell.col, targetCell.row, totalNeeded))
			local newBee, newGifted = useItemOnCell(targetCell.col, targetCell.row, eggType, liveStats)
			if not newBee then
				liveStats = State.RefreshStats()
				task.wait(0.25)
			else
				local wantGifted = newGifted and (remGifted[newBee] or 0) > 0
				local wantNormal = (remNormal[newBee] or 0) > 0
				local giftedCounts = getGiftedCounts(HiveData.GetHiveSnapshot(liveStats).bees)
				if wantGifted or wantNormal then
					setStatus(string.format("Got %s%s at [x%d:y%d]!", newGifted and "Gifted " or "", newBee, targetCell.col, targetCell.row))
				elseif isProtected(newBee, newGifted, giftedCounts) then
					setStatus(string.format("Kept %s%s at [x%d:y%d]", newGifted and "Gifted " or "", newBee, targetCell.col, targetCell.row))
				end
			end

			task.wait(math.max(0.05, tonumber(cfg.DelayBetweenRolls) or 0.25))
		end

		AutoHiveBuilder.Running = false
	end)
end

function AutoHiveBuilder.Stop()
	AutoHiveBuilder.Running = false
	setStatus("Stopped")
end

return AutoHiveBuilder
