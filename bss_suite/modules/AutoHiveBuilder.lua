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
}

local function setStatus(msg)
	AutoHiveBuilder.Status = msg
	if AutoHiveBuilder.OnStatusChanged then
		pcall(AutoHiveBuilder.OnStatusChanged, msg)
	end
end

local function isProtected(beeType, isGifted)
	local cfg = Config.AutoHiveBuilder
	if cfg.NeverSkipGifted and isGifted then return true end
	if cfg.NeverSkipBees and cfg.NeverSkipBees[beeType] then return true end
	local rarity = HiveData.GetRarity(beeType)
	if cfg.NeverSkipRarities and cfg.NeverSkipRarities[rarity] then return true end
	return false
end

local function buildDeficitAndCandidates(bees)
	local cfg = Config.AutoHiveBuilder
	local remaining = {}
	for beeName, entry in pairs(cfg.TargetBees or {}) do
		local cnt = type(entry) == "table" and (entry.count or 0) or (tonumber(entry) or 0)
		local reqGifted = type(entry) == "table" and entry.gifted == true
		if cnt > 0 then
			remaining[beeName] = { count = cnt, gifted = reqGifted }
		end
	end

	-- Match already satisfied bees in current hive
	local nonTargetCells = {}
	for _, cell in ipairs(bees) do
		local req = remaining[cell.beeType]
		if req and req.count > 0 and (not req.gifted or cell.gifted) then
			req.count = req.count - 1
		else
			table.insert(nonTargetCells, cell)
		end
	end

	local totalNeeded = 0
	for _, req in pairs(remaining) do
		totalNeeded = totalNeeded + math.max(0, req.count)
	end
	if totalNeeded == 0 then
		return remaining, nil, 0
	end

	-- 1. First pick unprotected filler cells
	for _, cell in ipairs(nonTargetCells) do
		if not isProtected(cell.beeType, cell.gifted) then
			return remaining, cell, totalNeeded
		end
	end

	-- 2. If all remaining non-target cells are protected, use SacrificePriority order
	for _, sacBee in ipairs(cfg.SacrificePriority or {}) do
		for _, cell in ipairs(bees) do
			if cell.beeType == sacBee then
				return remaining, cell, totalNeeded
			end
		end
	end

	return remaining, nil, totalNeeded
end

local function rollCellOnce(col, row, eggType)
	local gotBee, gotGifted, done = nil, false, false
	local conn
	conn = BeePopupEvent.OnClientEvent:Connect(function(newBee, newGifted, _, _, _, cCol, cRow)
		if cCol == col and cRow == row then
			gotBee = newBee
			gotGifted = (newGifted == true)
			done = true
		end
	end)

	local ok = pcall(function()
		ConstructEvent:InvokeServer(col, row, eggType, 1, false)
	end)

	local t0 = os.clock()
	while ok and not done and (os.clock() - t0) < 2.0 do
		task.wait(0.05)
	end
	if conn then conn:Disconnect() end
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
			local eggType = cfg.EggType or "RoyalJelly"
			local stock = (stats.Eggs and stats.Eggs[eggType]) or 0
			if stock <= 0 then
				setStatus("Out of " .. eggType)
				break
			end

			local snap = HiveData.GetHiveSnapshot()
			local remaining, targetCell, totalNeeded = buildDeficitAndCandidates(snap.bees)
			if totalNeeded == 0 then
				setStatus("Build complete!")
				break
			end
			if not targetCell then
				setStatus("No replaceable cells (all protected)")
				break
			end

			setStatus(string.format("Rolling [x%d:y%d] (%d left)...", targetCell.col, targetCell.row, totalNeeded))
			local newBee, newGifted = rollCellOnce(targetCell.col, targetCell.row, eggType)
			if not newBee then
				task.wait(0.3)
			else
				local req = remaining[newBee]
				if req and req.count > 0 and (not req.gifted or newGifted) then
					setStatus(string.format("Got target %s at [x%d:y%d]!", newBee, targetCell.col, targetCell.row))
				elseif isProtected(newBee, newGifted) then
					setStatus(string.format("Kept protected %s at [x%d:y%d]", newBee, targetCell.col, targetCell.row))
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
