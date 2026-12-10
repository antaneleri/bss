local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Import = ...
local Config = Import("core/Config.lua")
local ConfigManager = Import("core/ConfigManager.lua")
local State = Import("core/State.lua")
local Tween = Import("core/Tween.lua")
local HiveData = Import("modules/HiveData.lua")
local Teleport = Import("modules/Teleport.lua")

local ConstructEvent = ReplicatedStorage.Events:WaitForChild("ConstructHiveCellFromEgg")
local BeePopupEvent = ReplicatedStorage.Events:WaitForChild("BeePopup")
local PlayerSettingsEvent = ReplicatedStorage.Events:FindFirstChild("PlayerSettingsEvent")

local RARITY_RANK = { Common = 1, Rare = 2, Epic = 3, Legendary = 4, Mythic = 5, Event = 6 }

local SINGLE_JELLY_SETTINGS = {
	RollToLegendary = false,
	RollToMythic = false,
	RollToGifted = false,
	RollToMutation = false,
	RollToBeeType = false,
	RollToBeeTypeIgnoreHigher = false,
}

local AutoHiveBuilder = {
	Running = false,
	Status = "Idle",
	OnStatusChanged = nil,
	OnHiveChanged = nil,
	OnSacrificeChanged = nil,
}

local appliedSettings = {}
local hasAppliedSettings = false

local function setStatus(msg)
	AutoHiveBuilder.Status = msg
	State.SetStatus("Builder", msg)
	if AutoHiveBuilder.OnStatusChanged then
		pcall(AutoHiveBuilder.OnStatusChanged, msg)
	end
end

local function cleanBeeName(name)
	return tostring(name or ""):gsub("^%s*(.-)%s*$", "%1"):gsub("%s+Bee$", "")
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

local function applyJellySettings(desired)
	if not PlayerSettingsEvent then return false end
	local changed = false
	for k, v in pairs(desired) do
		if not hasAppliedSettings or appliedSettings[k] ~= v then
			pcall(PlayerSettingsEvent.FireServer, PlayerSettingsEvent, k, v)
			appliedSettings[k] = v
			changed = true
		end
	end
	hasAppliedSettings = true
	if changed then
		task.wait(0.15)
	end
	return changed
end

local function resetJellySettings()
	if not PlayerSettingsEvent or not hasAppliedSettings then return end
	local cleanState = {
		RollToLegendary = false,
		RollToMythic = false,
		RollToGifted = false,
		RollToMutation = false,
		RollToBeeType = false,
		RollToBeeTypeIgnoreHigher = false,
	}
	for k, v in pairs(cleanState) do
		if appliedSettings[k] ~= v then
			pcall(PlayerSettingsEvent.FireServer, PlayerSettingsEvent, k, v)
			appliedSettings[k] = v
		end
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

local function forceSubtractTargetForSacrifice(cfg, snapBefore, beeType, isGifted)
	if cfg.FreeRollMode or not beeType then return end
	local nTarget, gTarget = readTargetCounts(cfg.TargetBees[beeType])
	if (nTarget + gTarget) <= 0 then return end

	local nOwned, gOwned = 0, 0
	for _, c in ipairs(snapBefore.bees or {}) do
		if c.beeType == beeType then
			if c.gifted then gOwned = gOwned + 1 else nOwned = nOwned + 1 end
		end
	end

	local changed = false
	if isGifted then
		local remGForNorm = math.max(0, gOwned - gTarget)
		local normUncovered = math.max(0, nTarget - nOwned)
		local totalMatchedGifted = gTarget + math.min(remGForNorm, normUncovered)
		if gOwned <= totalMatchedGifted then
			if gTarget > 0 and gOwned <= gTarget then
				gTarget = gTarget - 1
				changed = true
			elseif nTarget > 0 then
				nTarget = nTarget - 1
				changed = true
			end
		end
	else
		local giftedSurplus = math.max(0, gOwned - gTarget)
		local remNormNeed = math.max(0, nTarget - giftedSurplus)
		if nOwned <= remNormNeed and nTarget > 0 then
			nTarget = nTarget - 1
			changed = true
		end
	end

	if changed then
		writeTargetEntry(cfg.TargetBees, beeType, nTarget, gTarget)
		cfg.HasCustomTargets = true
	end
end

local function getNextEventGiftTarget(snap, cfg)
	if not cfg.AutoUseStarTreat then return nil, nil end
	local order = cfg.EventGiftOrder
	if type(order) ~= "table" or #order == 0 then return nil, nil end

	local byType = {}
	for _, cell in ipairs(snap.bees) do
		byType[cell.beeType] = cell
	end

	for _, rawName in ipairs(order) do
		local beeName = cleanBeeName(rawName)
		local cell = byType[beeName]
		if not cell then
			-- Strict order: wait until this Event bee is in the hive before gifting later ones
			return nil, beeName
		elseif not cell.gifted then
			return cell, beeName
		end
	end
	return nil, nil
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
		if cfg.KeepFirstGifted and (giftedCounts[clean] or 0) <= 1 then
			return true
		end
	end
	return false
end

local function getMinProtectedRarityRank(cfg)
	local minRank = 6
	for rName, active in pairs(cfg.NeverSkipRarities or {}) do
		if active and rName ~= "Event" then
			local rk = RARITY_RANK[rName]
			if rk and rk < minRank then minRank = rk end
		end
	end
	for beeName, active in pairs(cfg.NeverSkipBees or {}) do
		if active then
			local rName = HiveData.GetRarity(beeName)
			if rName ~= "Event" then
				local rk = RARITY_RANK[rName]
				if rk and rk < minRank then minRank = rk end
			end
		end
	end
	return minRank
end

local function getFastRollStopRarity(beeName, configuredStop)
	if configuredStop == "Epic" or configuredStop == "Legendary" or configuredStop == "Mythic" then
		return configuredStop
	end
	local rk = RARITY_RANK[HiveData.GetRarity(beeName)] or 1
	if rk <= 2 then
		return "Epic"
	elseif rk == 3 then
		return "Legendary"
	end
	return "Mythic"
end

local function computeJellySettings(remNormal, remGifted, cfg)
	local base = {
		RollToLegendary = false,
		RollToMythic = false,
		RollToGifted = false,
		RollToMutation = false,
		RollToBeeType = false,
		RollToBeeTypeIgnoreHigher = false,
	}

	if (cfg.EggType or "RoyalJelly") ~= "RoyalJelly" then
		return base, false, nil
	end

	-- 1. Fast Roll (Auto-Jelly Until Bee Type)
	if cfg.FastRoll then
		local fastBee = nil
		if cfg.FastRollBee and cfg.FastRollBee ~= "" and cfg.FastRollBee ~= "Auto" then
			fastBee = cleanBeeName(cfg.FastRollBee)
		else
			for beeName, nNeed in pairs(remNormal) do
				if nNeed > 0 and beeName ~= "Basic" and HiveData.GetRarity(beeName) ~= "Event" then
					fastBee = beeName
					break
				end
			end
			if not fastBee then
				for beeName, gNeed in pairs(remGifted) do
					if gNeed > 0 and beeName ~= "Basic" and HiveData.GetRarity(beeName) ~= "Event" then
						fastBee = beeName
						break
					end
				end
			end
		end

		if not fastBee or fastBee == "Basic" or HiveData.GetRarity(fastBee) == "Event" then
			return nil, false, (fastBee == "Basic") and "Basic Bee requires Basic Egg" or "Pick a valid bee for Fast Roll"
		end

		base.RollToBeeType = fastBee
		base.RollToBeeTypeIgnoreHigher = (cfg.FastRollStopHigher == false)
		base.RollToBeeTypeStopRarity = getFastRollStopRarity(fastBee, cfg.FastRollStopRarity)
		return base, true, nil
	end

	local minProtRank = getMinProtectedRarityRank(cfg)

	-- 2. Free Roll (strictly respects FreeUntil = None/Legendary/Mythic + RequireGifted)
	if cfg.FreeRollMode then
		local untilMode = cfg.FreeRollUntil or "None"
		local reqGifted = (cfg.FreeRollRequireGifted == true)

		if untilMode == "None" then
			if reqGifted and minProtRank >= 4 then
				base.RollToGifted = true
				return base, true, nil
			end
			return base, false, nil
		end

		if minProtRank <= 3 then
			return base, false, nil
		end

		local untilRank = (untilMode == "Mythic") and 5 or 4
		local effRank = math.min(untilRank, minProtRank)
		if effRank == 4 then
			base.RollToLegendary = true
		elseif effRank == 5 then
			base.RollToMythic = true
		end
		-- Note: on BSS servers RollToLegendary + RollToGifted acts as AND (Gifted Legendary+)
		if reqGifted then
			base.RollToGifted = true
		end
		return base, true, nil
	end

	-- 3. Smart Roll (Target Build)
	if not cfg.SmartRoll then
		return base, false, nil
	end

	local hasNormalNeed, minNormalRank = false, 6
	local hasGiftedNeed, minGiftedRank = false, 6

	for beeName, nNeed in pairs(remNormal) do
		if nNeed > 0 and beeName ~= "Basic" then
			local rName = HiveData.GetRarity(beeName)
			if rName ~= "Event" then
				hasNormalNeed = true
				local rk = RARITY_RANK[rName] or 1
				if rk < minNormalRank then minNormalRank = rk end
			end
		end
	end
	for beeName, gNeed in pairs(remGifted) do
		if gNeed > 0 and beeName ~= "Basic" then
			local rName = HiveData.GetRarity(beeName)
			if rName ~= "Event" then
				hasGiftedNeed = true
				local rk = RARITY_RANK[rName] or 1
				if rk < minGiftedRank then minGiftedRank = rk end
			end
		end
	end

	if hasNormalNeed then
		local eff = math.min(minNormalRank, minProtRank)
		if eff <= 3 then
			return base, false, nil
		elseif eff == 4 then
			base.RollToLegendary = true
			return base, true, nil
		else
			base.RollToMythic = true
			return base, true, nil
		end
	elseif hasGiftedNeed then
		if minProtRank <= 3 then
			return base, false, nil
		elseif minGiftedRank >= 5 then
			base.RollToMythic = true
			base.RollToGifted = (minProtRank > 5)
			return base, true, nil
		elseif minGiftedRank == 4 then
			base.RollToLegendary = true
			base.RollToGifted = (minProtRank > 4)
			return base, true, nil
		else
			if minProtRank >= 6 then
				base.RollToGifted = true
				return base, true, nil
			end
			return base, false, nil
		end
	end

	return base, false, nil
end

local function applyMilestonesIfReady(snap)
	local cfg = Config.AutoHiveBuilder
	local beeCount = #snap.bees
	local anyApplied = false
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
			anyApplied = true
		end
	end
	if anyApplied then
		cfg.HasCustomTargets = true
		ConfigManager.ScheduleAutoSave()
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

local function buildPlan(snap, activeFreeCell)
	local cfg = Config.AutoHiveBuilder
	local remNormal, remGifted = {}, {}
	local totalConfigured = 0

	if cfg.FreeRollMode then
		-- Continue finishing the currently rolled sacrifice slot until free-roll stop criteria are met
		if activeFreeCell then
			for _, cell in ipairs(snap.bees) do
				if cell.col == activeFreeCell.col and cell.row == activeFreeCell.row then
					return remNormal, remGifted, cell, 1, nil, 0, nil
				end
			end
		end

		-- Only pick cells explicitly listed in SacrificePriority
		for sacIdx, sac in ipairs(cfg.SacrificePriority or {}) do
			local sBee = cleanBeeName(type(sac) == "table" and sac.bee or tostring(sac))
			local sGifted = type(sac) == "table" and (sac.gifted == true) or false
			for _, cell in ipairs(snap.bees) do
				if cell.beeType == sBee and cell.gifted == sGifted then
					return remNormal, remGifted, cell, 1, nil, 0, sacIdx
				end
			end
		end

		return remNormal, remGifted, nil, 1, nil, 0, nil
	end

	for beeName, entry in pairs(cfg.TargetBees or {}) do
		local nCnt, gCnt = readTargetCounts(entry)
		if nCnt > 0 then remNormal[beeName] = nCnt end
		if gCnt > 0 then remGifted[beeName] = gCnt end
		totalConfigured = totalConfigured + nCnt + gCnt
	end

	local nonTargetCells = {}
	local inHive = {}
	local totalNeeded = 0
	local nonEventNeeded = 0
	local missingEventBee = nil
	local ungiftedEventBee = nil

	do
		-- 1. Match Gifted targets with Gifted bees
		local matched = {}
		for i, cell in ipairs(snap.bees) do
			inHive[cell.beeType] = true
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

		for beeName, nNeed in pairs(remNormal) do
			if nNeed > 0 then
				totalNeeded = totalNeeded + nNeed
				if HiveData.GetRarity(beeName) == "Event" then
					if not inHive[beeName] and not missingEventBee then
						missingEventBee = beeName
					end
				else
					nonEventNeeded = nonEventNeeded + nNeed
				end
			end
		end
		for beeName, gNeed in pairs(remGifted) do
			if gNeed > 0 then
				totalNeeded = totalNeeded + gNeed
				if HiveData.GetRarity(beeName) == "Event" then
					if not inHive[beeName] and not missingEventBee then
						missingEventBee = beeName
					elseif inHive[beeName] and not ungiftedEventBee then
						ungiftedEventBee = beeName
					end
				else
					nonEventNeeded = nonEventNeeded + gNeed
				end
			end
		end

		if totalNeeded == 0 then
			return remNormal, remGifted, nil, 0, nil, totalConfigured, nil, nil, 0
		end
	end

	-- Empty unlocked slot takes priority
	local emptySlot = findEmptySlot(snap)
	if emptySlot then
		return remNormal, remGifted, emptySlot, totalNeeded, missingEventBee, totalConfigured, nil
	end

	local giftedCounts = getGiftedCounts(snap.bees)

	-- 1. Unprotected filler cells
	for _, cell in ipairs(nonTargetCells) do
		if not isProtected(cell.beeType, cell.gifted, giftedCounts) then
			return remNormal, remGifted, cell, totalNeeded, missingEventBee, totalConfigured, nil, ungiftedEventBee, nonEventNeeded
		end
	end

	-- 2. SacrificePriority (strictly checks both beeType AND gifted status; consumes 1 entry per sacrifice)
	for sacIdx, sac in ipairs(cfg.SacrificePriority or {}) do
		local sBee = cleanBeeName(type(sac) == "table" and sac.bee or tostring(sac))
		local sGifted = type(sac) == "table" and (sac.gifted == true) or false
		for _, cell in ipairs(snap.bees) do
			if cell.beeType == sBee and cell.gifted == sGifted then
				return remNormal, remGifted, cell, totalNeeded, missingEventBee, totalConfigured, sacIdx, ungiftedEventBee, nonEventNeeded
			end
		end
	end

	return remNormal, remGifted, nil, totalNeeded, missingEventBee, totalConfigured, nil, ungiftedEventBee, nonEventNeeded
end

local function useItemOnCell(col, row, itemName, liveStats)
	local gotBee, gotGifted, done = nil, false, false
	local conn
	conn = BeePopupEvent.OnClientEvent:Connect(function(newBee, _, _, newGifted, success, cCol, cRow)
		if tonumber(cCol) == col and tonumber(cRow) == row then
			if success ~= false and newBee then
				gotBee = cleanBeeName(newBee)
				gotGifted = (newGifted == true)
			end
			done = true
		end
	end)

	local ok, newEggCount, rollSuccess, newHoneycomb = pcall(function()
		return ConstructEvent:InvokeServer(col, row, itemName, 1, false)
	end)

	if ok and rollSuccess then
		local t0 = os.clock()
		while not done and (os.clock() - t0) < 0.5 do
			task.wait(0.02)
		end
	end
	if conn then conn:Disconnect() end

	if ok and rollSuccess then
		State.ApplyConstructResult(itemName, newEggCount, newHoneycomb)
		if not gotBee and type(newHoneycomb) == "table" then
			local colTbl = newHoneycomb["x" .. tostring(col)]
			local cellTbl = type(colTbl) == "table" and colTbl["y" .. tostring(row)]
			if type(cellTbl) == "table" and (cellTbl.Type or cellTbl.Bee) then
				gotBee = cleanBeeName(cellTbl.Type or cellTbl.Bee)
				gotGifted = (cellTbl.Gifted == true)
				if type(cellTbl.Traits) == "table" then
					for _, tr in pairs(cellTbl.Traits) do
						if tr == "Gifted" then gotGifted = true end
					end
				end
			end
		end
		if gotBee then
			State.PatchCell(col, row, gotBee, gotGifted)
		end
		if AutoHiveBuilder.OnHiveChanged then
			pcall(AutoHiveBuilder.OnHiveChanged, col, row, gotBee, gotGifted)
		end
		return gotBee, gotGifted, false
	end

	return nil, false, true
end

function AutoHiveBuilder.Start()
	if AutoHiveBuilder.Running then return end
	AutoHiveBuilder.Running = true
	setStatus("Tweening to hive...")

	task.spawn(function()
		Tween.AcquireAtlasLock("Builder")
		if not Teleport.To("Own Hive") then
			setStatus("Failed to reach hive")
			Tween.ReleaseAtlasLock("Builder")
			AutoHiveBuilder.Running = false
			return
		end

		setStatus("Syncing stats...")
		local liveStats = State.RefreshStats()
		local cfg = Config.AutoHiveBuilder
		local activeFreeCell = nil
		local activeBasicCell = nil
		local rolledAnyFree = false
		local rateLimitedAt = 0

		local receiveAlert = ReplicatedStorage.Events:FindFirstChild("ReceiveAlert")
		local alertConn = receiveAlert and receiveAlert.OnClientEvent:Connect(function(msg)
			local ml = tostring(msg or ""):lower()
			if ml:find("rate") or ml:find("slow") or ml:find("wait") or ml:find("cooldown") then
				rateLimitedAt = os.clock()
			end
		end) or nil

		while AutoHiveBuilder.Running do
			local snap = HiveData.GetHiveSnapshot(liveStats)
			if not cfg.FreeRollMode then
				applyMilestonesIfReady(snap)
			end

			local giftCell, giftName = getNextEventGiftTarget(snap, cfg)
			if giftCell then
				local treatKey = (liveStats.Eggs and liveStats.Eggs.StarTreat ~= nil and "StarTreat")
					or (liveStats.Eggs and liveStats.Eggs["Star Treat"] ~= nil and "Star Treat")
					or "StarTreat"
				if (liveStats.Eggs and liveStats.Eggs[treatKey] or 0) > 0 then
					setStatus(string.format("Gifting %s [Star Treat]...", giftName))
					local gotBee, _, rejected = useItemOnCell(giftCell.col, giftCell.row, treatKey, liveStats)
					liveStats = State.GetStats()
					if not gotBee and (rejected or (os.clock() - rateLimitedAt) < 1.0) then
						setStatus("Rate limited, waiting...")
						task.wait(1.0)
					else
						task.wait(math.max(0.05, tonumber(cfg.DelayBetweenRolls) or 0.45))
					end
					continue
				end
			end

			local remNormal, remGifted, targetCell, totalNeeded, missingEventBee, totalConfigured, sacIdx, ungiftedEventBee, nonEventNeeded = buildPlan(snap, activeFreeCell)
			if not cfg.FreeRollMode and totalConfigured > snap.unlockedSlots then
				setStatus(string.format("Too many targets (%d/%d)!", totalConfigured, snap.unlockedSlots))
				break
			end
			if totalNeeded == 0 then
				cfg.HasCustomTargets = false
  			    ConfigManager.ScheduleAutoSave()
  			    setStatus("Build complete!")
  			    local wb = getgenv().BSS_Suite and getgenv().BSS_Suite.WebBridge
  			    if wb then wb.SendAlert("success", "Auto Builder", "Build complete!") end
  			    break
  		    end

			if not targetCell then
				if cfg.FreeRollMode then
					if rolledAnyFree and #cfg.SacrificePriority == 0 then
						setStatus("Sacrifice roll complete!")
					elseif #cfg.SacrificePriority == 0 then
						setStatus("Sacrifice list empty")
					else
						setStatus("No matching bees in Sacrifice")
					end
				else
					setStatus("No replaceable cells")
				end
				break
			end

			if not cfg.FreeRollMode and not missingEventBee and (nonEventNeeded or 0) == 0 and ungiftedEventBee then
				setStatus("Need Star Treat: " .. ungiftedEventBee)
				break
			end

			-- If missing an Event bee, resolve actual Egg/Jelly key from inventory / EggTypes
			if missingEventBee then
				local eventEgg, eventJelly = HiveData.FindEventEggAndJelly(missingEventBee, liveStats)
				local hasEgg = (eventEgg ~= nil)
				local hasJelly = (eventJelly ~= nil)

				if hasEgg then
					setStatus("Hatching " .. eventEgg .. "...")
					local gotEvent = useItemOnCell(targetCell.col, targetCell.row, eventEgg, liveStats)
					if gotEvent and sacIdx then
						table.remove(cfg.SacrificePriority, sacIdx)
						forceSubtractTargetForSacrifice(cfg, snap, targetCell.beeType, targetCell.gifted)
						ConfigManager.ScheduleAutoSave()
						if AutoHiveBuilder.OnSacrificeChanged then pcall(AutoHiveBuilder.OnSacrificeChanged) end
					end
					liveStats = State.GetStats()
					task.wait(0.45)
					continue
				elseif hasJelly then
					if not targetCell.beeType then
						if (liveStats.Eggs and liveStats.Eggs.Basic or 0) > 0 then
							setStatus(string.format("Hatching Basic for %s [x%d:y%d]", missingEventBee, targetCell.col, targetCell.row))
							useItemOnCell(targetCell.col, targetCell.row, "Basic", liveStats)
							liveStats = State.GetStats()
							task.wait(0.45)
							continue
						else
							setStatus("Need Basic Egg for empty slot")
							break
						end
					else
						setStatus("Using " .. eventJelly .. "...")
						local gotEvent = useItemOnCell(targetCell.col, targetCell.row, eventJelly, liveStats)
						if gotEvent and sacIdx then
							table.remove(cfg.SacrificePriority, sacIdx)
							forceSubtractTargetForSacrifice(cfg, snap, targetCell.beeType, targetCell.gifted)
							ConfigManager.ScheduleAutoSave()
							if AutoHiveBuilder.OnSacrificeChanged then pcall(AutoHiveBuilder.OnSacrificeChanged) end
						end
						liveStats = State.GetStats()
						task.wait(0.45)
						continue
					end
				else
					setStatus("Missing " .. missingEventBee .. " Egg / Jelly")
					break
				end
			end

			local needGiftedBasic = (remGifted["Basic"] or 0) > 0
			local needNormalBasic = (remNormal["Basic"] or 0) > 0
			local otherNonBasicNeeded = 0
			for bName, cnt in pairs(remNormal) do
				if cnt > 0 and bName ~= "Basic" and HiveData.GetRarity(bName) ~= "Event" then
					otherNonBasicNeeded = otherNonBasicNeeded + cnt
				end
			end
			for bName, cnt in pairs(remGifted) do
				if cnt > 0 and bName ~= "Basic" and HiveData.GetRarity(bName) ~= "Event" then
					otherNonBasicNeeded = otherNonBasicNeeded + cnt
				end
			end
			local hasBasicEggs = (liveStats.Eggs and liveStats.Eggs.Basic or 0) > 0
			local shouldRunBasic = not cfg.FreeRollMode and (needGiftedBasic or needNormalBasic)
				and (hasBasicEggs or (needGiftedBasic and targetCell.beeType == "Basic" and not targetCell.gifted) or otherNonBasicNeeded == 0)

			if shouldRunBasic then
				local basicSlot, basicSacIdx = nil, nil
				if activeBasicCell then
					for _, cell in ipairs(snap.bees) do
						if cell.col == activeBasicCell.col and cell.row == activeBasicCell.row then
							basicSlot = cell
							break
						end
					end
					if not basicSlot then
						activeBasicCell = nil
					end
				end

				if not basicSlot then
					basicSlot = targetCell
					basicSacIdx = sacIdx
				end

				if basicSlot.beeType == "Basic" and not basicSlot.gifted then
					if (liveStats.Eggs and liveStats.Eggs.RoyalJelly or 0) <= 0 then
						setStatus("Out of RoyalJelly")
						break
					end
					applyJellySettings(SINGLE_JELLY_SETTINGS)
					setStatus(string.format("Clearing Basic [1 RJ] x%d:y%d...", basicSlot.col, basicSlot.row))
					local newBee, newGifted, rejected = useItemOnCell(basicSlot.col, basicSlot.row, "RoyalJelly", liveStats)

					if not newBee then
						activeBasicCell = { col = basicSlot.col, row = basicSlot.row }
						liveStats = State.GetStats()
						if rejected or (os.clock() - rateLimitedAt) < 1.0 then
							setStatus("Rate limited, waiting...")
							task.wait(1.0)
						else
							task.wait(0.25)
						end
					else
						if basicSacIdx then
							table.remove(cfg.SacrificePriority, basicSacIdx)
							forceSubtractTargetForSacrifice(cfg, snap, basicSlot.beeType, basicSlot.gifted)
							ConfigManager.ScheduleAutoSave()
							if AutoHiveBuilder.OnSacrificeChanged then pcall(AutoHiveBuilder.OnSacrificeChanged) end
						end
						liveStats = State.GetStats()

						local giftedCountsNow = getGiftedCounts(HiveData.GetHiveSnapshot(liveStats).bees)
						local protectedHit = isProtected(newBee, newGifted, giftedCountsNow)
						local wantBee = (newGifted and (remGifted[newBee] or 0) > 0) or ((remNormal[newBee] or 0) > 0)

						if protectedHit or wantBee then
							activeBasicCell = nil
							setStatus(string.format("Kept %s%s at [x%d:y%d]", newGifted and "Gifted " or "", newBee, basicSlot.col, basicSlot.row))
						else
							activeBasicCell = { col = basicSlot.col, row = basicSlot.row }
						end
					end
				else
					if not hasBasicEggs then
						setStatus("Out of Basic Eggs")
						break
					end
					setStatus(string.format("Hatching Basic [x%d:y%d]...", basicSlot.col, basicSlot.row))
					local gotBee, gotGifted, rejected = useItemOnCell(basicSlot.col, basicSlot.row, "Basic", liveStats)

					if not gotBee then
						activeBasicCell = { col = basicSlot.col, row = basicSlot.row }
						liveStats = State.GetStats()
						if rejected or (os.clock() - rateLimitedAt) < 1.0 then
							setStatus("Rate limited, waiting...")
							task.wait(1.0)
						else
							task.wait(0.25)
						end
					else
						if basicSacIdx then
							table.remove(cfg.SacrificePriority, basicSacIdx)
							forceSubtractTargetForSacrifice(cfg, snap, basicSlot.beeType, basicSlot.gifted)
							ConfigManager.ScheduleAutoSave()
							if AutoHiveBuilder.OnSacrificeChanged then pcall(AutoHiveBuilder.OnSacrificeChanged) end
						end
						liveStats = State.GetStats()

						local giftedCountsNow = getGiftedCounts(HiveData.GetHiveSnapshot(liveStats).bees)
						local protectedHit = isProtected(gotBee, gotGifted, giftedCountsNow)
						local gotWantedBasic = (gotBee == "Basic") and ((gotGifted and needGiftedBasic) or needNormalBasic)
						local wantOther = (gotBee ~= "Basic") and ((gotGifted and (remGifted[gotBee] or 0) > 0) or ((remNormal[gotBee] or 0) > 0))

						if gotWantedBasic then
							activeBasicCell = nil
							setStatus(string.format("Got %sBasic at [x%d:y%d]!", gotGifted and "Gifted " or "", basicSlot.col, basicSlot.row))
						elseif protectedHit or wantOther then
							activeBasicCell = nil
							setStatus(string.format("Kept %s%s at [x%d:y%d]", gotGifted and "Gifted " or "", gotBee, basicSlot.col, basicSlot.row))
						else
							activeBasicCell = { col = basicSlot.col, row = basicSlot.row }
						end
					end
				end

				task.wait(math.max(0.05, tonumber(cfg.DelayBetweenRolls) or 0.25))
				continue
			else
				activeBasicCell = nil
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

			local jellyDesired, isServerAuto, errMsg = computeJellySettings(remNormal, remGifted, cfg)
			if not jellyDesired then
				setStatus(errMsg or "Invalid roll settings")
				break
			end
			applyJellySettings(jellyDesired)

			local modeTag = cfg.FastRoll and ("Fast->" .. tostring(jellyDesired.RollToBeeType))
				or (jellyDesired.RollToMythic and (cfg.FreeRollMode and cfg.FreeRollRequireGifted and "G-Mythic" or "Mythic"))
				or (jellyDesired.RollToLegendary and (cfg.FreeRollMode and cfg.FreeRollRequireGifted and "G-Leg" or "Leg"))
				or (jellyDesired.RollToGifted and "Gifted")
				or "Single"

			setStatus(string.format("Rolling [%s] x%d:y%d...", modeTag, targetCell.col, targetCell.row))
			local newBee, newGifted, rejected = useItemOnCell(targetCell.col, targetCell.row, eggType, liveStats)

			if not newBee then
				if not cfg.FreeRollMode then
					activeFreeCell = nil
				end
				liveStats = State.GetStats()
				if rejected or (os.clock() - rateLimitedAt) < 1.0 then
					setStatus("Rate limited, waiting...")
					task.wait(1.0)
				else
					task.wait(0.25)
				end
			else
				if sacIdx then
					table.remove(cfg.SacrificePriority, sacIdx)
					forceSubtractTargetForSacrifice(cfg, snap, targetCell.beeType, targetCell.gifted)
					ConfigManager.ScheduleAutoSave()
					if AutoHiveBuilder.OnSacrificeChanged then pcall(AutoHiveBuilder.OnSacrificeChanged) end
				end
				liveStats = State.GetStats()

				local wantGifted = newGifted and (remGifted[newBee] or 0) > 0
				local wantNormal = (remNormal[newBee] or 0) > 0
				local snapNow = HiveData.GetHiveSnapshot(liveStats)
				local giftedCounts = getGiftedCounts(snapNow.bees)
				local protectedHit = isProtected(newBee, newGifted, giftedCounts)
				local isDuplicate = false
				if cfg.FreeRollSkipDupes then
					if newGifted then
						isDuplicate = (giftedCounts[newBee] or 0) > 1
					else
						local totalCount = 0
						for _, c in ipairs(snapNow.bees) do
							if c.beeType == newBee then
								totalCount = totalCount + 1
							end
						end
						isDuplicate = totalCount > 1
					end
				end
				local fastTarget = (cfg.FastRoll and jellyDesired and type(jellyDesired.RollToBeeType) == "string" and jellyDesired.RollToBeeType ~= "") and jellyDesired.RollToBeeType or nil
				local fastHit = fastTarget and (newBee == fastTarget)

				if cfg.FreeRollMode then
					rolledAnyFree = true
					local untilMode = cfg.FreeRollUntil or "None"
					local reqGifted = (cfg.FreeRollRequireGifted == true)
					local freeDone = false

					if cfg.FastRoll and fastTarget then
						local fastOk = reqGifted and (newBee == fastTarget and newGifted) or (not reqGifted and fastHit)
						freeDone = fastOk or protectedHit
					elseif untilMode ~= "None" or reqGifted then
						local rk = RARITY_RANK[HiveData.GetRarity(newBee)] or 1
						local minRk = (untilMode == "Mythic" and 5) or (untilMode == "Legendary" and 4) or 1
						local goalOk = (rk >= minRk) and (not reqGifted or newGifted)
						if cfg.FreeRollSkipDupes and isDuplicate and not protectedHit then
							goalOk = false
						end
						freeDone = goalOk or protectedHit
					else
						freeDone = protectedHit
					end

					if freeDone then
						activeFreeCell = nil
						setStatus(string.format("Kept %s%s at [x%d:y%d]", newGifted and "Gifted " or "", newBee, targetCell.col, targetCell.row))
					else
						activeFreeCell = { col = targetCell.col, row = targetCell.row }
					end
				else
					activeFreeCell = nil
					if wantGifted or wantNormal then
						setStatus(string.format("Got %s%s at [x%d:y%d]!", newGifted and "Gifted " or "", newBee, targetCell.col, targetCell.row))
					elseif protectedHit then
						setStatus(string.format("Kept %s%s at [x%d:y%d]", newGifted and "Gifted " or "", newBee, targetCell.col, targetCell.row))
					end
				end
			end

			if (os.clock() - rateLimitedAt) < 0.8 then
				task.wait(0.8)
			end
			task.wait(math.max(0.05, tonumber(cfg.DelayBetweenRolls) or 0.45))
		end

		if alertConn then alertConn:Disconnect() end
		resetJellySettings()
		AutoHiveBuilder.Running = false
		Tween.ReleaseAtlasLock("Builder")
	end)
end

function AutoHiveBuilder.Stop()
	AutoHiveBuilder.Running = false
	resetJellySettings()
	Tween.ReleaseAtlasLock("Builder")
	setStatus("Stopped")
end

return AutoHiveBuilder
