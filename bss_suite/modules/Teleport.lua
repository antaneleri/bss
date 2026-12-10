local Workspace = game:GetService("Workspace")
local Import = ...
local State = Import("core/State.lua")
local Tween = Import("core/Tween.lua")

local Teleport = {}

local function findRedHQFloor()
	local map = Workspace:FindFirstChild("Map")
	local ground = map and map:FindFirstChild("Ground")
	local club = ground and ground:FindFirstChild("RedClubhouse")
	if not club then return nil end

	local targetColor = Color3.fromRGB(231, 231, 236)
	for _, ch in ipairs(club:GetChildren()) do
		if ch.Name == "Floor" and ch:IsA("BasePart") then
			local dr = math.abs(ch.Color.R - targetColor.R)
			local dg = math.abs(ch.Color.G - targetColor.G)
			local db = math.abs(ch.Color.B - targetColor.B)
			if dr < 0.02 and dg < 0.02 and db < 0.02 then
				return ch
			end
		end
	end
	return club:FindFirstChild("Floor")
end

function Teleport.GetOwnHivePlatform()
	local platforms = Workspace:FindFirstChild("HivePlatforms")
	if not platforms then return nil end

	for _, plat in ipairs(platforms:GetChildren()) do
		local ref = plat:FindFirstChild("PlayerRef")
		if ref and ref:IsA("ObjectValue") and ref.Value == State.LocalPlayer then
			return plat:FindFirstChild("Circle")
		end
	end
	return nil
end

local LOCATIONS = {
	-- Dispensers
	["Egg Dispenser"]        = function() return Workspace.Decorations.Misc.EggMachine:FindFirstChild("round peace") end,
	["Treat Dispenser"]      = function() return Workspace.Decorations.Misc.TreatMachine:FindFirstChild("round peace") end,
	["Royal Jelly Dispenser"]= function() return Workspace.Decorations.Misc.JellyMachine:FindFirstChild("round peace") end,
	["Gumdrop Machine"]      = function() return Workspace.Decorations.Misc.GumdropMachine:FindFirstChild("round peace") end,
	["Ticket Machine"]       = function() return Workspace.Decorations.Misc.TicketMachine:FindFirstChild("round peace") end,

	-- Toys & Generators
	["Vicious Bee"]          = function() return Workspace.Toys["Vicious Bee Claimer"]:FindFirstChild("Platform") end,
	["Gummy Bee"]            = function() return Workspace.Toys["Gummy Bee Claimer"]:FindFirstChild("Platform") end,
	["Sticker Stack"]        = function() return Workspace.Toys["Sticker Stack"]:FindFirstChild("Platform") end,
	["Blender"]              = function() return Workspace.Toys.Blender:FindFirstChild("Platform") end,
	["Moon Amulet"]          = function() return Workspace.Toys["Moon Amulet Generator"]:FindFirstChild("Platform") end,
	["Bronze Star Amulet"]   = function() return Workspace.Toys["Bronze Star Amulet Generator"]:FindFirstChild("Platform") end,
	["Silver Star Amulet"]   = function() return Workspace.Toys["Silver Star Amulet Generator"]:FindFirstChild("Platform") end,
	["Gold Star Amulet"]     = function() return Workspace.Toys["Gold Star Amulet Generator"]:FindFirstChild("Platform") end,
	["Diamond Star Amulet"]  = function() return Workspace.Toys["Diamond Star Amulet Generator"]:FindFirstChild("Platform") end,
	["Supreme Star Amulet"]  = function() return Workspace.Toys["Supreme Star Amulet Generator"]:FindFirstChild("Platform") end,

	-- Shops
	["Dapper Shop"]          = function() return Workspace.Shops.DapperPlanterShop:FindFirstChild("Terrain") end,
	["Blue HQ Shop"]         = function() return Workspace.Map.Ground:FindFirstChild("BlueHQShopFloor") end,
	["Red HQ Shop"]          = findRedHQFloor,
	["Petal Shop"]           = function() return Workspace.Decorations["Petal Shop"]:FindFirstChild("PetalShopFloor") end,
	["Coconut Shop"]         = function() return Workspace.Map.Ground["35Zone"].CoconutCave:FindFirstChild("ShopFloor") end,
}

Teleport.OrderedKeys = {
	"Own Hive",
	"Egg Dispenser", "Treat Dispenser", "Royal Jelly Dispenser", "Gumdrop Machine", "Ticket Machine",
	"Vicious Bee", "Gummy Bee", "Sticker Stack", "Blender",
	"Moon Amulet", "Bronze Star Amulet", "Silver Star Amulet", "Gold Star Amulet", "Diamond Star Amulet", "Supreme Star Amulet",
	"Dapper Shop", "Blue HQ Shop", "Red HQ Shop", "Petal Shop", "Coconut Shop",
}

function Teleport.To(locationName)
	local part
	if locationName == "Own Hive" then
		part = Teleport.GetOwnHivePlatform()
	else
		local getter = LOCATIONS[locationName]
		if getter then
			local ok, res = pcall(getter)
			if ok then part = res end
		end
	end

	if not part then
		warn("[Teleport] Target not found:", locationName)
		State.SetStatus("Tween", "Not found: " .. tostring(locationName))
		return false
	end
	Tween.StopAtlas(false)
	State.SetStatus("Tween", "Moving -> " .. tostring(locationName))
	local ok = Tween.ToPart(part)
	State.SetStatus("Tween", ok and ("Arrived: " .. tostring(locationName)) or "Cancelled")
	return ok
end

return Teleport
