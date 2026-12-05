local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Import = ...
local State = Import("core/State.lua")

local BeeStats = require(ReplicatedStorage:WaitForChild("BeeStats"))
local StatModifiers = require(ReplicatedStorage:WaitForChild("StatModifiers"))

local HiveData = {}
local beeDefs = {}

-- Load ONLY BeeTypes (exclude Beequips)
do
	local function loadBeeModule(modScript)
		local ok, mod = pcall(require, modScript)
		if not ok or type(mod) ~= "table" then return end
		local tbl = mod
		if type(mod.GetTypes) == "function" then
			local okT, resT = pcall(mod.GetTypes)
			if okT and type(resT) == "table" then tbl = resT end
		end
		for k, v in pairs(tbl) do
			if type(v) == "table" and (v.Rarity or v.ColorType or v.Movespeed) then
				beeDefs[tostring(v.Name or k)] = v
			end
		end
	end

	local beeTypesMod = ReplicatedStorage:FindFirstChild("BeeTypes")
	if beeTypesMod and beeTypesMod:IsA("ModuleScript") then
		loadBeeModule(beeTypesMod)
	else
		local guiFolder = ReplicatedStorage:FindFirstChild("Gui")
		for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
			local nl = obj.Name:lower()
			if obj:IsA("ModuleScript") and nl:find("bee") and not nl:find("beequip") and not (guiFolder and obj:IsDescendantOf(guiFolder)) then
				loadBeeModule(obj)
			end
		end
	end
end

function HiveData.GetRarity(beeType)
	local s = tostring(beeType)
	local def = beeDefs[s] or beeDefs[s:gsub(" Bee$", "")] or beeDefs[s .. " Bee"]
	return (def and (def.Rarity or def.Tier)) or "Unknown"
end

function HiveData.GetTreatBondMultiplier()
	local menus = State.LocalPlayer.PlayerGui.ScreenGui.Menus:FindFirstChild("Children")
	local system = menus and menus:FindFirstChild("System")
	local content = system and system:FindFirstChild("Content")
	local bondRow = content and content:FindFirstChild("Bond From Treats Row")
	local valLabel = bondRow and bondRow:FindFirstChild("Value")

	if valLabel and valLabel:IsA("TextLabel") then
		local pct = tonumber((valLabel.Text:gsub(",", "")):match("(%d+%.?%d*)"))
		if pct then return pct / 100 end
	end

	local ok, oldVal = pcall(function()
		return StatModifiers:GetStatOld(State.GetStats(), "TreatBondMultiplier")
	end)
	return (ok and type(oldVal) == "number") and oldVal or 1.0
end

function HiveData.GetHiveSnapshot()
	local stats = State.GetStats()
	local mult = HiveData.GetTreatBondMultiplier()
	local bondPerTreat = 10 * mult
	local cells = {}

	local function scan(tbl, colNum)
		if type(tbl) ~= "table" then return end
		for k, v in pairs(tbl) do
			local ks = tostring(k)
			local x = ks:match("^x(%d+)$")
			if x and type(v) == "table" then
				scan(v, tonumber(x))
			elseif colNum then
				local y = ks:match("^y(%d+)$")
				if y and type(v) == "table" and (v.Type or v.Bee) then
					local beeType = tostring(v.Type or v.Bee)
					if beeType ~= "" and beeType ~= "false" then
						local lvl = tonumber(v.Lvl or v.Level) or 1
						local bond = tonumber(v.Bond) or 0
						local isGifted = (v.Gifted == true)
						if type(v.Traits) == "table" then
							for _, tr in pairs(v.Traits) do
								if tr == "Gifted" then isGifted = true end
							end
						end

						local okC, currBase = pcall(BeeStats.LvlToTotalBond, lvl)
						local okN, nextBase = pcall(BeeStats.LvlToTotalBond, lvl + 1)
						local treatsNeeded = 0
						if okC and okN and type(currBase) == "number" and type(nextBase) == "number" and nextBase > currBase then
							treatsNeeded = math.ceil(math.max(0, nextBase - bond) / bondPerTreat)
						end

						table.insert(cells, {
							col = colNum,
							row = tonumber(y),
							beeType = beeType,
							rarity = HiveData.GetRarity(beeType),
							gifted = isGifted,
							level = lvl,
							bond = bond,
							mutas = v.Mutas,
							treatsNeeded = treatsNeeded,
						})
					end
				end
			end
		end
	end

	scan(stats.Honeycomb, nil)
	table.sort(cells, function(a, b)
		if a.col ~= b.col then return a.col < b.col end
		return a.row < b.row
	end)

	return {
		unlockedSlots = stats.UnlockedCells or #cells,
		bees = cells,
		treats = (stats.Eggs and stats.Eggs.Treat) or 0,
		royalJellies = (stats.Eggs and stats.Eggs.RoyalJelly) or 0,
		treatBondMult = mult,
	}
end

function HiveData.GetBeeRenderIcon(beeType, gifted)
	local s = tostring(beeType)
	local def = beeDefs[s] or beeDefs[s:gsub(" Bee$", "")] or beeDefs[s .. " Bee"]
	if not def then return "" end
	if gifted then
		local g = def.GiftedThumbnail or def.ThumbnailGifted or def.GiftedIcon
		if g and tostring(g) ~= "" then return tostring(g) end
	end
	return tostring(def.Thumbnail or def.Icon or def.Image or def.Face or "")
end

function HiveData.GetBeeFaceIcon(beeType, gifted)
	local s = tostring(beeType)
	local def = beeDefs[s] or beeDefs[s:gsub(" Bee$", "")] or beeDefs[s .. " Bee"]
	if not def then return "" end
	if gifted then
		local g = def.GiftedFace or def.GiftedIcon or def.IconGifted or def.GiftedThumbnail
		if g and tostring(g) ~= "" then return tostring(g) end
	end
	return tostring(def.Face or def.Icon or def.Image or def.Thumbnail or "")
end

HiveData.GetBeeIcon = HiveData.GetBeeFaceIcon

function HiveData.GetAllBees()
	local list, seen = {}, {}
	for k, def in pairs(beeDefs) do
		local name = tostring(def.Name or k):gsub(" Bee$", "")
		if not seen[name] and def.Rarity then
			seen[name] = true
			table.insert(list, {
				name = name,
				rarity = tostring(def.Rarity),
				icon = HiveData.GetBeeRenderIcon(name, false),
				giftedIcon = HiveData.GetBeeRenderIcon(name, true),
			})
		end
	end
	local rank = { Common = 1, Rare = 2, Epic = 3, Legendary = 4, Mythic = 5, Event = 6 }
	table.sort(list, function(a, b)
		local ra, rb = rank[a.rarity] or 9, rank[b.rarity] or 9
		if ra ~= rb then return ra < rb end
		return a.name < b.name
	end)
	return list
end

return HiveData
