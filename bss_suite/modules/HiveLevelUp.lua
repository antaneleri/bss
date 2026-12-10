local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Import = ...
local Config = Import("core/Config.lua")
local State = Import("core/State.lua")
local Tween = Import("core/Tween.lua")
local HiveData = Import("modules/HiveData.lua")
local Teleport = Import("modules/Teleport.lua")

local BeeStats = require(ReplicatedStorage:WaitForChild("BeeStats"))
local ConstructEvent = ReplicatedStorage.Events:WaitForChild("ConstructHiveCellFromEgg")

local HiveLevelUp = {
	Running = false,
	Status = "Idle",
	OnStatusChanged = nil,
}

local function setStatus(msg)
	HiveLevelUp.Status = msg
	State.SetStatus("Feed", msg)
	if HiveLevelUp.OnStatusChanged then
		pcall(HiveLevelUp.OnStatusChanged, msg)
	end
end

local function matchesQueueRule(cell, rule)
	if rule.bee and rule.bee ~= "Any" and cell.beeType ~= rule.bee then
		return false
	end
	if rule.rarity and rule.rarity ~= "Any" and cell.rarity ~= rule.rarity then
		return false
	end
	if rule.gifted == "Normal" and cell.gifted then
		return false
	elseif rule.gifted == "Gifted" and not cell.gifted then
		return false
	end
	local mut = rule.mutation
	if mut and mut ~= "Any" then
		local hasMuta = type(cell.mutas) == "table" and next(cell.mutas) ~= nil
		if mut == "None" then
			if hasMuta then return false end
		elseif mut == "AnyMutated" then
			if not hasMuta then return false end
		else
			if not hasMuta or cell.mutas[mut] == nil then return false end
		end
	end
	return true
end

local function buildTargetCells(snap)
	local queue = Config.HiveLevelUp.FeedQueue
	if type(queue) ~= "table" or #queue == 0 then
		return snap.bees
	end

	local out, added = {}, {}
	for _, rule in ipairs(queue) do
		for _, cell in ipairs(snap.bees) do
			local key = cell.col .. ":" .. cell.row
			if not added[key] and matchesQueueRule(cell, rule) then
				added[key] = true
				table.insert(out, cell)
			end
		end
	end
	return out
end

local function findCell(snap, col, row)
	for _, c in ipairs(snap.bees) do
		if c.col == col and c.row == row then
			return c
		end
	end
	return nil
end

local function startAlertListener()
	local state = { rateLimitedAt = 0 }
	local receiveAlert = ReplicatedStorage.Events:FindFirstChild("ReceiveAlert")
	local conn = receiveAlert and receiveAlert.OnClientEvent:Connect(function(msg)
		local ml = tostring(msg or ""):lower()
		if ml:find("rate") or ml:find("slow") or ml:find("wait") or ml:find("cooldown") then
			state.rateLimitedAt = os.clock()
		end
	end) or nil
	return state, conn
end

local function feedCell(col, row, itemName, amount, alertState)
	local ok, newCount, feedOk, newHoneycomb = pcall(function()
		return ConstructEvent:InvokeServer(col, row, itemName, amount, false)
	end)
	if not (ok and feedOk) and HiveLevelUp.Running then
		setStatus("Rate limited, waiting...")
		task.wait(1.0)
		if HiveLevelUp.Running then
			ok, newCount, feedOk, newHoneycomb = pcall(function()
				return ConstructEvent:InvokeServer(col, row, itemName, amount, false)
			end)
		end
	end
	if ok and feedOk then
		State.ApplyConstructResult(itemName, newCount, newHoneycomb)
		if alertState and (os.clock() - alertState.rateLimitedAt) < 0.8 then
			task.wait(0.8)
		end
		return true
	end
	return false
end

local function getAvailable(liveStats, itemName)
	local reserve = math.max(0, tonumber(Config.HiveLevelUp.ReserveTreats) or 0)
	local owned = (liveStats.Eggs and liveStats.Eggs[itemName]) or 0
	return math.max(0, owned - reserve)
end

function HiveLevelUp.RunFeed(customMode, customItem, customBudget)
	if HiveLevelUp.Running then return end
	HiveLevelUp.Running = true
	setStatus("Tweening to hive...")

	local cfg = Config.HiveLevelUp
	local mode = customMode or cfg.FeedMode or "Evenly"
	local item = customItem or cfg.FeedItem or "Treat"
	local delaySec = math.max(0.05, tonumber(cfg.Delay) or 0.45)

	local liveStats = State.RefreshStats()
	local snap = HiveData.GetHiveSnapshot(liveStats)
	local targets = buildTargetCells(snap)
	if #targets == 0 then
		setStatus("No matching bees in hive")
		HiveLevelUp.Running = false
		return
	end

	Tween.AcquireAtlasLock("Feed")
	if not Teleport.To("Own Hive") or not HiveLevelUp.Running then
		setStatus("Stopped")
		HiveLevelUp.Running = false
		Tween.ReleaseAtlasLock("Feed")
		return
	end

	local alertState, alertConn = startAlertListener()
	local fedBees = 0

	if mode == "Evenly" then
		if item == "FavoriteFruit" then
			setStatus("Pick a specific item for Evenly mode")
		else
			local avail = getAvailable(liveStats, item)
			local budget = customBudget and math.min(math.max(0, math.floor(customBudget)), avail) or avail
			local perBee = math.floor(budget / #targets)
			if perBee <= 0 then
				setStatus("Not enough " .. item)
			else
				for _, cell in ipairs(targets) do
					if not HiveLevelUp.Running then break end
					setStatus(string.format("Feeding %s x%d -> [x%d:y%d]", item, perBee, cell.col, cell.row))
					if feedCell(cell.col, cell.row, item, perBee, alertState) then
						fedBees = fedBees + 1
					end
					task.wait(delaySec)
				end
				setStatus(string.format("Done: fed %d/%d bees (%d %s each)", fedBees, #targets, perBee, item))
			end
		end

	elseif mode == "FixedAmount" then
		local perBee = math.max(1, math.floor(tonumber(cfg.FixedAmount) or 100))
		for _, cell in ipairs(targets) do
			if not HiveLevelUp.Running then break end
			liveStats = State.GetStats()
			local useItem = (item == "FavoriteFruit") and HiveData.GetFavoriteFruit(cell.beeType) or item
			if useItem then
				local avail = getAvailable(liveStats, useItem)
				local amt = math.min(perBee, avail)
				if amt > 0 then
					setStatus(string.format("Feeding %s x%d -> %s [x%d:y%d]", useItem, amt, cell.beeType, cell.col, cell.row))
					if feedCell(cell.col, cell.row, useItem, amt, alertState) then
						fedBees = fedBees + 1
					end
					task.wait(delaySec)
				elseif item ~= "FavoriteFruit" then
					setStatus("Out of " .. useItem)
					break
				end
			end
		end
		if HiveLevelUp.Status:sub(1, 6) ~= "Out of" then
			setStatus(string.format("Done: fed %d bee(s)", fedBees))
		end

	elseif mode == "NextLevel" or mode == "TargetLevel" then
		local maxLevel = BeeStats.MaxLevel or 25
		local desiredTarget = math.clamp(math.floor(tonumber(cfg.TargetLevel) or 15), 2, maxLevel)

		for _, cell in ipairs(targets) do
			if not HiveLevelUp.Running then break end
			local useItem = (item == "FavoriteFruit") and (HiveData.GetFavoriteFruit(cell.beeType) or "Treat") or item

			while HiveLevelUp.Running do
				liveStats = State.GetStats()
				local curSnap = HiveData.GetHiveSnapshot(liveStats)
				local curCell = findCell(curSnap, cell.col, cell.row)
				if not curCell then break end

				local goalLvl = (mode == "NextLevel") and (curCell.level + 1) or desiredTarget
				if curCell.level >= maxLevel or goalLvl > maxLevel or goalLvl <= curCell.level then
					break
				end

				local reqBond = BeeStats.LvlToTotalBond(goalLvl)
				if type(reqBond) ~= "number" then break end
				local bondNeeded = math.max(0, reqBond - curCell.bond)
				if bondNeeded <= 0 then break end

				local avail = getAvailable(liveStats, useItem)
				if avail <= 0 then
					if item == "FavoriteFruit" then
						break
					end
					setStatus("Out of " .. useItem)
					HiveLevelUp.Running = false
					break
				end

				local treatVal = HiveData.GetTreatValue(useItem, curCell.beeType)
				local bondPerItem = math.max(0.01, treatVal * curSnap.treatBondMult)
				local needCount = math.ceil(bondNeeded / bondPerItem)
				local amt = math.min(needCount, avail)

				setStatus(string.format("Lvl %d->%d %s (%s x%d)", curCell.level, goalLvl, curCell.beeType, useItem, amt))
				local okFeed = feedCell(curCell.col, curCell.row, useItem, amt, alertState)
				task.wait(delaySec)

				if not okFeed or avail < needCount then
					break
				end
			end

			if not HiveLevelUp.Running then break end
			fedBees = fedBees + 1
		end
		if HiveLevelUp.Running then
			setStatus(string.format("Done leveling (%d processed)", fedBees))
		end

	elseif mode == "UntilGifted" then
		local batch = math.max(1, math.floor(tonumber(cfg.FruitBatch) or 100))
		local giftedNow = 0

		for _, cell in ipairs(targets) do
			if not HiveLevelUp.Running then break end
			local fav = HiveData.GetFavoriteFruit(cell.beeType)
			if fav and not cell.gifted then
				while HiveLevelUp.Running do
					liveStats = State.GetStats()
					local curSnap = HiveData.GetHiveSnapshot(liveStats)
					local curCell = findCell(curSnap, cell.col, cell.row)
					if not curCell or curCell.gifted then
						if curCell and curCell.gifted then giftedNow = giftedNow + 1 end
						break
					end

					local avail = getAvailable(liveStats, fav)
					if avail <= 0 then
						setStatus(string.format("Out of %s, skipping %s", fav, curCell.beeType))
						break
					end

					local amt = math.min(batch, avail)
					setStatus(string.format("Gifting %s [%s x%d]", curCell.beeType, fav, amt))
					local okFeed = feedCell(curCell.col, curCell.row, fav, amt, alertState)
					task.wait(delaySec)
					if not okFeed then break end
				end
			end
		end
		if HiveLevelUp.Running then
			setStatus(string.format("Gifting complete (%d gifted)", giftedNow))
		end
	end

	if alertConn then alertConn:Disconnect() end
	HiveLevelUp.Running = false
	Tween.ReleaseAtlasLock("Feed")
end

function HiveLevelUp.FeedAllEvenly(totalBudget)
	HiveLevelUp.RunFeed("Evenly", "Treat", totalBudget)
end

function HiveLevelUp.RunMutate()
	if HiveLevelUp.Running then return end
	HiveLevelUp.Running = true
	setStatus("Tweening to hive...")

	local cfg = Config.HiveLevelUp
	local bitterBatch = math.max(1, math.floor(tonumber(cfg.MutaBitterBatch) or 50))
	local useNeon = (cfg.MutaUseNeonberry ~= false)
	local targetType = cfg.MutaTargetType or "Any"
	local minVal = tonumber(cfg.MutaMinValue) or 0
	local delaySec = math.max(0.05, tonumber(cfg.Delay) or 0.45)

	local function matchesGoal(cell)
		if type(cell.mutas) ~= "table" or next(cell.mutas) == nil then
			return false
		end
		if targetType == "Any" then
			return true
		end
		local val = cell.mutas[targetType]
		if type(val) ~= "number" then
			return false
		end
		if minVal <= 0 then
			return true
		end
		return val >= (minVal - 1e-6)
	end

	local liveStats = State.RefreshStats()
	local snap = HiveData.GetHiveSnapshot(liveStats)
	local targets = buildTargetCells(snap)
	if #targets == 0 then
		setStatus("No matching bees in hive")
		HiveLevelUp.Running = false
		return
	end

	Tween.AcquireAtlasLock("Feed")
	if not Teleport.To("Own Hive") or not HiveLevelUp.Running then
		setStatus("Stopped")
		HiveLevelUp.Running = false
		Tween.ReleaseAtlasLock("Feed")
		return
	end

	local alertState, alertConn = startAlertListener()
	local mutatedCount = 0

	for _, cell in ipairs(targets) do
		if not HiveLevelUp.Running then break end
		local neonPending = false

		while HiveLevelUp.Running do
			liveStats = State.GetStats()
			local curSnap = HiveData.GetHiveSnapshot(liveStats)
			local curCell = findCell(curSnap, cell.col, cell.row)
			if not curCell then break end

			if matchesGoal(curCell) then
				mutatedCount = mutatedCount + 1
				break
			end

			if useNeon and not neonPending and not HiveData.IsRadioactive(curCell) then
				if ((liveStats.Eggs and liveStats.Eggs.Neonberry) or 0) <= 0 then
					setStatus("Out of Neonberries")
					HiveLevelUp.Running = false
					break
				end
				setStatus(string.format("Neonberry -> %s [x%d:y%d]", curCell.beeType, curCell.col, curCell.row))
				if feedCell(curCell.col, curCell.row, "Neonberry", 1, alertState) then
					neonPending = true
				end
				task.wait(delaySec)
			else
				neonPending = false
				local bitterOwned = (liveStats.Eggs and liveStats.Eggs.Bitterberry) or 0
				if bitterOwned <= 0 then
					setStatus("Out of Bitterberries")
					HiveLevelUp.Running = false
					break
				end
				local amt = math.min(bitterBatch, bitterOwned)
				setStatus(string.format("Bitterberry x%d -> %s [x%d:y%d]", amt, curCell.beeType, curCell.col, curCell.row))
				feedCell(curCell.col, curCell.row, "Bitterberry", amt, alertState)
				task.wait(delaySec)
			end
		end
	end

	if alertConn then alertConn:Disconnect() end
	if HiveLevelUp.Running then
		setStatus(string.format("Mutation complete (%d matched)", mutatedCount))
	end
	HiveLevelUp.Running = false
	Tween.ReleaseAtlasLock("Feed")
end

function HiveLevelUp.GiftEventBees()
	if HiveLevelUp.Running then return end
	local order = Config.AutoHiveBuilder.EventGiftOrder
	if type(order) ~= "table" or #order == 0 then
		setStatus("EventGiftOrder is empty")
		return
	end

	HiveLevelUp.Running = true
	local liveStats = State.RefreshStats()
	local snap = HiveData.GetHiveSnapshot(liveStats)

	local treatKey = (liveStats.Eggs and liveStats.Eggs.StarTreat ~= nil and "StarTreat")
		or (liveStats.Eggs and liveStats.Eggs["Star Treat"] ~= nil and "Star Treat")
		or "StarTreat"

	if (liveStats.Eggs and liveStats.Eggs[treatKey] or 0) <= 0 then
		setStatus("Out of Star Treats")
		HiveLevelUp.Running = false
		return
	end

	Tween.AcquireAtlasLock("Feed")
	if not Teleport.To("Own Hive") or not HiveLevelUp.Running then
		setStatus("Stopped")
		HiveLevelUp.Running = false
		Tween.ReleaseAtlasLock("Feed")
		return
	end

	local alertState, alertConn = startAlertListener()
	local byType = {}
	for _, cell in ipairs(snap.bees) do
		byType[cell.beeType] = cell
	end

	local giftedCount = 0
	for _, rawName in ipairs(order) do
		if not HiveLevelUp.Running then break end
		local beeName = tostring(rawName):gsub("^%s*(.-)%s*$", "%1"):gsub("%s+Bee$", "")
		local cell = byType[beeName]
		if not cell then
			setStatus("Waiting for Event bee: " .. beeName)
			break
		end
		if not cell.gifted then
			liveStats = State.GetStats()
			if (liveStats.Eggs and liveStats.Eggs[treatKey] or 0) <= 0 then
				setStatus("Out of Star Treats")
				break
			end
			setStatus("Gifting " .. beeName .. " [Star Treat]...")
			if feedCell(cell.col, cell.row, treatKey, 1, alertState) then
				State.PatchCell(cell.col, cell.row, beeName, true)
				giftedCount = giftedCount + 1
			else
				setStatus("Failed to gift " .. beeName)
				break
			end
			task.wait(math.max(0.25, tonumber(Config.HiveLevelUp.Delay) or 0.45))
		end
	end

	if alertConn then alertConn:Disconnect() end
	if HiveLevelUp.Running then
		setStatus(string.format("Event gifting done (%d gifted)", giftedCount))
	end
	HiveLevelUp.Running = false
	Tween.ReleaseAtlasLock("Feed")
end

function HiveLevelUp.Stop()
	if HiveLevelUp.Running then
		HiveLevelUp.Running = false
		Tween.Cancel()
		Tween.ReleaseAtlasLock("Feed")
		setStatus("Stopped")
	end
end

return HiveLevelUp
