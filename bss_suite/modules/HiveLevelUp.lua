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

	for _, cell in ipairs(snap.bees) do
		if not HiveLevelUp.Running then break end
		-- Feed exact perBee treats (or cap at treatsNeeded if desired)
		pcall(function()
			ConstructEvent:InvokeServer(cell.col, cell.row, "Treat", perBee, false)
		end)
		task.wait(0.1)
	end

	HiveLevelUp.Running = false
end

function HiveLevelUp.Stop()
	HiveLevelUp.Running = false
end

return HiveLevelUp