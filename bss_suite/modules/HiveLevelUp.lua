local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Import = ...
local Config = Import("core/Config.lua")
local HiveData = Import("modules/HiveData.lua")
local Teleport = Import("modules/Teleport.lua")

local ConstructEvent = ReplicatedStorage.Events:WaitForChild("ConstructHiveCellFromEgg")
local HiveLevelUp = { Running = false }

function HiveLevelUp.FeedAllEvenly(totalBudget)
	if HiveLevelUp.Running then return end
	HiveLevelUp.Running = true

	local snap = HiveData.GetHiveSnapshot()
	if #snap.bees == 0 then
		HiveLevelUp.Running = false
		return
	end

	local available = math.max(0, (totalBudget or snap.treats) - Config.HiveLevelUp.ReserveTreats)
	local perBee = math.floor(available / #snap.bees)
	if perBee <= 0 then
		warn("[HiveLevelUp] Not enough treats to distribute evenly.")
		HiveLevelUp.Running = false
		return
	end

	if not Teleport.To("Own Hive") then
		HiveLevelUp.Running = false
		return
	end

	local fedCount = 0
	for _, cell in ipairs(snap.bees) do
		if not HiveLevelUp.Running then break end
		local ok = pcall(function()
			ConstructEvent:InvokeServer(cell.col, cell.row, "Treat", perBee, false)
		end)
		if not ok then
			task.wait(0.5)
			ok = pcall(function()
				ConstructEvent:InvokeServer(cell.col, cell.row, "Treat", perBee, false)
			end)
		end
		if ok then fedCount = fedCount + 1 end
		task.wait(math.max(0.05, tonumber(Config.HiveLevelUp.Delay) or 0.35))
	end

	print(string.format("[HiveLevelUp] Finished: fed %d/%d bees (%d treats each)", fedCount, #snap.bees, perBee))
	HiveLevelUp.Running = false
end

function HiveLevelUp.Stop()
	HiveLevelUp.Running = false
end

return HiveLevelUp
