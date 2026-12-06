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

local function applyMilestonesIfReady(snap)
	local cfg = Config.AutoHiveBuilder
	local beeCount = #snap.bees
	for _, rule in ipairs(cfg.PlannedMilestones or {}) do
		if not rule.applied and beeCount >= (tonumber(rule.atBees) or 999) then
			if rule.action == "Replace" and rule.fromBee and rule.toBee then
				local fromEntry = cfg.TargetBees[rule.fromBee]
				if fromEntry and fromEntry.count and fromEntry.count > 0 then
					fromEntry.count = fromEntry.count - 1
					if fromEntry.count <= 0 then cfg.TargetBees[rule.fromBee] = nil end
				end
			end
			if rule.toBee then
				local toEntry = cfg.TargetBees[rule.toBee]
				local cur = toEntry and toEntry.count or 0
				local maxLim = (HiveData.GetRarity(rule.toBee) == "Event") and 1 or snap.unlockedSlots
				if cur < maxLim then
					cfg.TargetBees[rule.toBee] = {
						count = cur + 1,
						gifted = (toEntry and toEntry.gifted) or (rule.toGifted == true),
					}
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
	local remaining = {}
	for beeName, entry in pairs(cfg.TargetBees or {}) do
		local cnt = type(entry) == "table" and (entry.count or 0) or (tonumber(entry) or 0)
		local reqGifted = type(entry) == "table" and entry.gifted == true
		if cnt > 0 then
			remaining[beeName] = { count = cnt, gifted = reqGifted, rarity = HiveData.GetRarity(beeName) }
		end
	end

	-- Match Gifted targets first, then use Gifted for Normal targets, then Normal
	local matched = {}
	for i, cell in ipairs(snap.bees) do
		local req = remaining[cell.beeType]
		if req and req.count > 0 and req.gifted and cell.gifted then
			req.count = req.count - 1
			matched[i] = true
		end
	end
	for i, cell in ipairs(snap.bees) do
		if not matched[i] then
			local req = remaining[cell.beeType]
			if req and req.count > 0 and not req.gifted and cell.gifted then
				req.count = req.count - 1
				matched[i] = true
			end
		end
	end
	local nonTargetCells = {}
	for i, cell in ipairs(snap.bees) do
		if not matched[i] then
			local req = remaining[cell.beeType]
			if req and req.count > 0 and not req.gifted then
				req.count = req.count - 1
			else
				table.insert(nonTargetCells, cell)
			end
		end
	end

	local missingEventBee = nil
	local totalNeeded = 0
	for beeName, req in pairs(remaining) do
		if req.count > 0 then
			totalNeeded = totalNeeded + req.count
			if req.rarity == "Event" and not missingEventBee then
				missingEventBee = beeName
			end
		end
	end

	if totalNeeded == 0 then
		return remaining, nil, 0, nil
	end

	-- Empty unlocked slot takes priority
	local emptySlot = findEmptySlot(snap)
	if emptySlot then
		return remaining, emptySlot, totalNeeded, missingEventBee
	end

	local giftedCounts = getGiftedCounts(snap.bees)

	-- 1. Unprotected filler cells
	for _, cell in ipairs(nonTargetCells) do
		if not isProtected(cell.beeType, cell.gifted, giftedCounts) then
			return remaining, cell, totalNeeded, missingEventBee
		end
	end

	-- 2. SacrificePriority (strictly checks both beeType AND gifted status)
	for _, sac in ipairs(cfg.SacrificePriority or {}) do
		local sBee = type(sac) == "table" and sac.bee or tostring(sac)
		local sGifted = type(sac) == "table" and (sac.gifted == true) or false
		for _, cell in ipairs(snap.bees) do
			if cell.beeType == sBee and cell.gifted == sGifted then
				return remaining, cell, totalNeeded, missingEventBee
			end
		end
	end

	return remaining, nil, totalNeeded, missingEventBee
end

local function syncCellInCache(col, row, expectedBee, expectedGifted)
	local xKey, yKey = "x" .. tostring(col), "y" .. tostring(row)
	local deadline = os.clock() + 0.25

	if expectedBee then
		while os.clock() < deadline do
			local st = State.GetStats()
			local cell = st and st.Honeycomb and st.Honeycomb[xKey] and st.Honeycomb[xKey][yKey]
			if cell then
				local cType = cleanBeeName(cell.Type or cell.Bee)
				local cGifted = (cell.Gifted == true)
				if not cGifted and type(cell.Traits) == "table" then
					for _, tr in pairs(cell.Traits) do
						if tr == "Gifted" then cGifted = true break end
					end
				end
				if cType == expectedBee and cGifted == expectedGifted then
					return
				end
			end
			task.wait(0.04)
		end
	end

	State.RefreshStats()
end

local function useItemOnCell(col, row, itemName)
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

	if ok then
		syncCellInCache(col, row, gotBee, gotGifted)
		if AutoHiveBuilder.OnHiveChanged then
			pcall(AutoHiveBuilder.OnHiveChanged, col, row, gotBee, gotGifted)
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

		local cfg = Config.AutoHiveBuilder
		while AutoHiveBuilder.Running do
			local stats = State.GetStats()
			local snap = HiveData.GetHiveSnapshot()
			applyMilestonesIfReady(snap)

			local remaining, targetCell, totalNeeded, missingEventBee = buildPlan(snap)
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
				local hasEgg = (stats.Eggs and stats.Eggs[eventEgg] or 0) > 0
				if hasEgg then
					setStatus("Hatching " .. eventEgg .. "...")
					useItemOnCell(targetCell.col, targetCell.row, eventEgg)
					task.wait(0.3)
					continue
				else
					setStatus("Missing " .. eventEgg)
					break
				end
			end

			-- Empty slot must hatch a Basic egg before rolling jelly
			if not targetCell.beeType then
				if (stats.Eggs and stats.Eggs.Basic or 0) > 0 then
					setStatus(string.format("Hatching Basic in [x%d:y%d]", targetCell.col, targetCell.row))
					useItemOnCell(targetCell.col, targetCell.row, "Basic")
					task.wait(0.3)
					continue
				else
					setStatus("Need Basic Egg for empty slot")
					break
				end
			end

			local eggType = cfg.EggType or "RoyalJelly"
			if (stats.Eggs and stats.Eggs[eggType] or 0) <= 0 then
				setStatus("Out of " .. eggType)
				break
			end

			setStatus(string.format("Rolling [x%d:y%d] (%d left)...", targetCell.col, targetCell.row, totalNeeded))
			local newBee, newGifted = useItemOnCell(targetCell.col, targetCell.row, eggType)
			if newBee then
				local req = remaining[newBee]
				local giftedCounts = getGiftedCounts(HiveData.GetHiveSnapshot().bees)
				if req and req.count > 0 and (not req.gifted or newGifted) then
					setStatus(string.format("Got %s at [x%d:y%d]!", newBee, targetCell.col, targetCell.row))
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
