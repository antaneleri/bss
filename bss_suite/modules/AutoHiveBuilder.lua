local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Import = ...
local Config = Import("core/Config.lua")
local HiveData = Import("modules/HiveData.lua")
local Teleport = Import("modules/Teleport.lua")

local ConstructEvent = ReplicatedStorage.Events:WaitForChild("ConstructHiveCellFromEgg")

local AutoHiveBuilder = { Running = false }

local function isProtected(beeType, isGifted)
	local cfg = Config.AutoHiveBuilder
	if cfg.ProtectGifted and isGifted then return true end
	local rarity = HiveData.GetRarity(beeType)
	return cfg.ProtectRarities[rarity] == true
end

function AutoHiveBuilder.Start()
	if AutoHiveBuilder.Running then return end
	AutoHiveBuilder.Running = true

	task.spawn(function()
		if not Teleport.To("Own Hive") then
			AutoHiveBuilder.Running = false
			return
		end

		-- TODO: Implement full target deficit calculation & SacrificePriority fallback loop
		local snap = HiveData.GetHiveSnapshot()
		for _, cell in ipairs(snap.bees) do
			if not AutoHiveBuilder.Running then break end
			local needed = Config.AutoHiveBuilder.TargetBees[cell.beeType] or 0
			if needed == 0 and not isProtected(cell.beeType, cell.gifted) then
				-- Example roll hook:
				-- ConstructEvent:InvokeServer(cell.col, cell.row, Config.AutoHiveBuilder.EggType, 1, false)
				task.wait(Config.AutoHiveBuilder.DelayBetweenRolls)
			end
		end

		AutoHiveBuilder.Running = false
	end)
end

function AutoHiveBuilder.Stop()
	AutoHiveBuilder.Running = false
end

return AutoHiveBuilder