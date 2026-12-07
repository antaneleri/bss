local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Import = ...
local Config = Import("core/Config.lua")
local State = Import("core/State.lua")
local Tween = Import("core/Tween.lua")
local HiveData = Import("modules/HiveData.lua")
local Teleport = Import("modules/Teleport.lua")

local ConstructEvent = ReplicatedStorage.Events:WaitForChild("ConstructHiveCellFromEgg")
local HiveLevelUp = { Running = false }

local function feedCell(col, row, amount)
	local ok, newTreatCount, feedOk, newHoneycomb = pcall(function()
		return ConstructEvent:InvokeServer(col, row, "Treat", amount, false)
	end)
	if ok and feedOk then
		State.ApplyConstructResult("Treat", newTreatCount, newHoneycomb)
		return true
	end
	return false
end

function HiveLevelUp.FeedAllEvenly(totalBudget)
	if HiveLevelUp.Running then return end
	HiveLevelUp.Running = true

	local liveStats = State.RefreshStats()
	local snap = HiveData.GetHiveSnapshot(liveStats)
	if #snap.bees == 0 then
		HiveLevelUp.Running = false
		return
	end

	local budget = totalBudget and math.min(math.max(0, math.floor(totalBudget)), snap.treats) or snap.treats
	local reserve = math.max(0, tonumber(Config.HiveLevelUp.ReserveTreats) or 0)
	local available = math.max(0, budget - reserve)
	local perBee = math.floor(available / #snap.bees)
	if perBee <= 0 then
		warn("[HiveLevelUp] Not enough treats to distribute evenly.")
		HiveLevelUp.Running = false
		return
	end

	if not Teleport.To("Own Hive") or not HiveLevelUp.Running then
		HiveLevelUp.Running = false
		return
	end

	local rateLimitedAt = 0
	local receiveAlert = ReplicatedStorage.Events:FindFirstChild("ReceiveAlert")
	local alertConn = receiveAlert and receiveAlert.OnClientEvent:Connect(function(msg)
		local ml = tostring(msg or ""):lower()
		if ml:find("rate") or ml:find("slow") or ml:find("wait") or ml:find("cooldown") then
			rateLimitedAt = os.clock()
		end
	end) or nil

	local fedCount = 0
	for _, cell in ipairs(snap.bees) do
		if not HiveLevelUp.Running then break end

		local success = feedCell(cell.col, cell.row, perBee)
		if not success and HiveLevelUp.Running then
			task.wait(1.0)
			if HiveLevelUp.Running then
				success = feedCell(cell.col, cell.row, perBee)
			end
		end

		if success then
			fedCount = fedCount + 1
		end
		if (os.clock() - rateLimitedAt) < 0.8 then
			task.wait(0.8)
		end
		task.wait(math.max(0.05, tonumber(Config.HiveLevelUp.Delay) or 0.35))
	end

	if alertConn then alertConn:Disconnect() end
	print(string.format("[HiveLevelUp] Finished: fed %d/%d bees (%d treats each)", fedCount, #snap.bees, perBee))
	HiveLevelUp.Running = false
end

function HiveLevelUp.GiftEventBees()
	if HiveLevelUp.Running then return end
	local order = Config.AutoHiveBuilder.EventGiftOrder
	if type(order) ~= "table" or #order == 0 then
		warn("[HiveLevelUp] EventGiftOrder is empty.")
		return
	end

	HiveLevelUp.Running = true
	local liveStats = State.RefreshStats()
	local snap = HiveData.GetHiveSnapshot(liveStats)

	local treatKey = (liveStats.Eggs and liveStats.Eggs.StarTreat ~= nil and "StarTreat")
		or (liveStats.Eggs and liveStats.Eggs["Star Treat"] ~= nil and "Star Treat")
		or "StarTreat"

	if (liveStats.Eggs and liveStats.Eggs[treatKey] or 0) <= 0 then
		warn("[HiveLevelUp] No Star Treats in inventory.")
		HiveLevelUp.Running = false
		return
	end

	if not Teleport.To("Own Hive") or not HiveLevelUp.Running then
		HiveLevelUp.Running = false
		return
	end

	local rateLimitedAt = 0
	local receiveAlert = ReplicatedStorage.Events:FindFirstChild("ReceiveAlert")
	local alertConn = receiveAlert and receiveAlert.OnClientEvent:Connect(function(msg)
		local ml = tostring(msg or ""):lower()
		if ml:find("rate") or ml:find("slow") or ml:find("wait") or ml:find("cooldown") then
			rateLimitedAt = os.clock()
		end
	end) or nil

	local byType = {}
	for _, cell in ipairs(snap.bees) do
		byType[cell.beeType] = cell
	end

	local giftedCount = 0
	for _, rawName in ipairs(order) do
		if not HiveLevelUp.Running then break end
		local beeName = tostring(rawName):gsub("^%s*(.-)%s*$", "%1"):gsub("%s+Bee$", "")
		local cell = byType[beeName]

		-- Strict order: stop if this Event bee is not in the hive yet
		if not cell then
			print("[HiveLevelUp] Waiting for Event bee in hive:", beeName)
			break
		end

		if not cell.gifted then
			liveStats = State.GetStats()
			if (liveStats.Eggs and liveStats.Eggs[treatKey] or 0) <= 0 then
				print("[HiveLevelUp] Out of Star Treats.")
				break
			end

			local ok, newTreatCount, feedOk, newHoneycomb = pcall(function()
				return ConstructEvent:InvokeServer(cell.col, cell.row, treatKey, 1, false)
			end)
			if not (ok and feedOk) and HiveLevelUp.Running then
				task.wait(1.0)
				if HiveLevelUp.Running then
					ok, newTreatCount, feedOk, newHoneycomb = pcall(function()
						return ConstructEvent:InvokeServer(cell.col, cell.row, treatKey, 1, false)
					end)
				end
			end

			if ok and feedOk then
				State.ApplyConstructResult(treatKey, newTreatCount, newHoneycomb)
				State.PatchCell(cell.col, cell.row, beeName, true)
				giftedCount = giftedCount + 1
				print(string.format("[HiveLevelUp] Gifted %s at [x%d:y%d]", beeName, cell.col, cell.row))
			else
				warn("[HiveLevelUp] Failed to gift:", beeName)
				break
			end

			if (os.clock() - rateLimitedAt) < 0.8 then
				task.wait(0.8)
			end
			task.wait(math.max(0.25, tonumber(Config.HiveLevelUp.Delay) or 0.45))
		end
	end

	if alertConn then alertConn:Disconnect() end
	print(string.format("[HiveLevelUp] Event gifting finished: gifted %d bee(s).", giftedCount))
	HiveLevelUp.Running = false
end

function HiveLevelUp.Stop()
	if HiveLevelUp.Running then
		HiveLevelUp.Running = false
		Tween.Cancel()
	end
end

return HiveLevelUp
