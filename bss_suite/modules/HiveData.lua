local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Import = ...
local State = Import("core/State.lua")

local BeeStats = require(ReplicatedStorage:WaitForChild("BeeStats"))
local StatModifiers = require(ReplicatedStorage:WaitForChild("StatModifiers"))

local HiveData = {}
local beeDefs = {}
local eggDefs = {}
local mutaDefs = {}
local beeVisuals = {}
local lastVisualScan = 0

do
	local eggMod = ReplicatedStorage:FindFirstChild("EggTypes")
	if eggMod and eggMod:IsA("ModuleScript") then
		local ok, mod = pcall(require, eggMod)
		if ok and type(mod) == "table" then
			eggDefs = (type(mod.GetTypes) == "function" and select(2, pcall(mod.GetTypes))) or mod
		end
	end

	local bmMod = ReplicatedStorage.BeeStats:FindFirstChild("BeeMutations")
	if bmMod and bmMod:IsA("ModuleScript") then
		local ok, mod = pcall(require, bmMod)
		if ok and type(mod) == "table" and type(mod.GetMutationTypes) == "function" then
			local okT, resT = pcall(mod.GetMutationTypes)
			if okT and type(resT) == "table" then
				mutaDefs = resT
			end
		end
	end
end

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

function HiveData.GetHiveSnapshot(customStats)
	local stats = customStats or State.GetStats()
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
							radiation = v.Radiation,
							treatsNeeded = treatsNeeded,
						})
					end
				end
			end
		end
	end

	scan(stats.Honeycomb, nil)

	-- Overlay live cell patches from BeePopup (ClientStatCache may lag on script rolls)
	local indexByKey = {}
	for i, c in ipairs(cells) do
		indexByKey[c.col .. ":" .. c.row] = i
	end
	for key, patch in pairs(State.GetCellPatches()) do
		local idx = indexByKey[key]
		if idx then
			cells[idx].beeType = patch.beeType
			cells[idx].gifted = patch.gifted
			cells[idx].rarity = HiveData.GetRarity(patch.beeType)
		else
			local cStr, rStr = key:match("^(%d+):(%d+)$")
			if cStr and rStr then
				local okN, nextBase = pcall(BeeStats.LvlToTotalBond, 2)
				local treatsNeeded = (okN and type(nextBase) == "number") and math.ceil(nextBase / bondPerTreat) or 0
				table.insert(cells, {
					col = tonumber(cStr),
					row = tonumber(rStr),
					beeType = patch.beeType,
					rarity = HiveData.GetRarity(patch.beeType),
					gifted = patch.gifted,
					level = 1,
					bond = 0,
					mutas = nil,
					treatsNeeded = treatsNeeded,
				})
			end
		end
	end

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

function HiveData.GetBeeFaceIcon(beeType, gifted)
	local s = tostring(beeType)
	local def = beeDefs[s] or beeDefs[s:gsub(" Bee$", "")] or beeDefs[s .. " Bee"]
	if not def then return "" end
	if gifted then
		local g = def.GiftedFaceOutline or def.FaceOutline
		if g and tostring(g) ~= "" then return tostring(g) end
	end
	return tostring(def.FaceOutline or def.FaceTexture or def.Thumbnail or "")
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
				icon = HiveData.GetBeeFaceIcon(name, false),
				giftedIcon = HiveData.GetBeeFaceIcon(name, true),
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

local function findBeesContent()
	local sg = State.LocalPlayer.PlayerGui:FindFirstChild("ScreenGui")
	local menus = sg and sg:FindFirstChild("Menus")
	if not menus then return nil end

	local candidates = {}
	local childrenFolder = menus:FindFirstChild("Children")
	if childrenFolder and childrenFolder:FindFirstChild("Bees") then
		table.insert(candidates, childrenFolder.Bees)
	end
	if menus:FindFirstChild("Bees") then
		table.insert(candidates, menus.Bees)
	end
	for _, d in ipairs(menus:GetDescendants()) do
		if d.Name == "Bees" then
			table.insert(candidates, d)
		end
	end

	for _, beesObj in ipairs(candidates) do
		local content = beesObj:FindFirstChild("Content")
		if content and #content:GetChildren() > 0 then
			return content
		end
	end
	return nil
end

local function scanBeeVisuals()
	lastVisualScan = os.clock()
	local content = findBeesContent()
	if not content then return end

	for _, btn in ipairs(content:GetDescendants()) do
		if btn:IsA("GuiButton") then
			local icon = btn:FindFirstChild("Icon", true)
			if icon and (icon:IsA("ImageLabel") or icon:IsA("ImageButton")) and icon.Image ~= "" then
				local matchedName = nil
				for _, d in ipairs(btn:GetDescendants()) do
					if d:IsA("TextLabel") and d.Text ~= "" then
						local clean = d.Text:gsub("^%s*(.-)%s*$", "%1")
						if clean:match("Bee$") then
							matchedName = clean:gsub("%s+Bee$", "")
							break
						elseif not clean:match("^%d+$") and not matchedName then
							matchedName = clean
						end
					end
				end

				if matchedName and matchedName ~= "" then
					beeVisuals[matchedName] = {
						image = icon.Image,
						imageColor = icon.ImageColor3,
						bgColor = icon.BackgroundColor3,
					}
				end
			end
		end
	end
end

local function toColor3(val)
	if typeof(val) == "Color3" then
		return val
	elseif typeof(val) == "BrickColor" then
		return val.Color
	end
	return nil
end

function HiveData.GetBeeFaceVisual(beeType, gifted)
	local key = tostring(beeType):gsub("^%s*(.-)%s*$", "%1"):gsub("%s+Bee$", "")
	if not beeVisuals[key] and (os.clock() - lastVisualScan) > 1.0 then
		scanBeeVisuals()
	end

	local def = beeDefs[key] or beeDefs[key .. " Bee"]
	local uiVis = beeVisuals[key]

	local rawBg, rawFace, rawImg
	if def then
		if gifted then
			rawBg = def.GiftedBodyColor or def.BodyColor or def.Color
			rawFace = def.GiftedFaceColor or def.FaceColor
			rawImg = (def.GiftedFaceOutline and def.GiftedFaceOutline ~= "" and def.GiftedFaceOutline) or def.FaceOutline
		else
			rawBg = def.BodyColor or def.Color
			rawFace = def.FaceColor
			rawImg = def.FaceOutline
		end
	end

	local bgCol = toColor3(rawBg) or (uiVis and uiVis.bgColor) or Color3.fromRGB(36, 40, 50)
	local faceCol = toColor3(rawFace) or (uiVis and uiVis.imageColor) or Color3.new(1, 1, 1)
	local img = (rawImg and tostring(rawImg) ~= "" and tostring(rawImg))
		or (uiVis and uiVis.image)
		or HiveData.GetBeeFaceIcon(key, gifted)

	return {
		image = img,
		imageColor = faceCol,
		bgColor = bgCol,
	}
end

local MUTATION_COLORS = {
	AttackAdd         = Color3.fromRGB(232, 58, 54),
	AttackMul         = Color3.fromRGB(232, 58, 54),
	ConvRateAdd       = Color3.fromRGB(254, 202, 65),
	ConvRateMul       = Color3.fromRGB(254, 202, 65),
	GatherAdd         = Color3.fromRGB(206, 255, 128),
	GatherMul         = Color3.fromRGB(206, 255, 128),
	Energy            = Color3.fromRGB(172, 140, 88),
	AbilityRate       = Color3.fromRGB(184, 165, 237),
	CriticalChance    = Color3.fromRGB(71, 207, 114),
	Movespeed         = Color3.fromRGB(79, 184, 240),
	InstantConversion = Color3.fromRGB(243, 254, 30),
}

function HiveData.GetMutationColor(mutas)
	if type(mutas) ~= "table" or next(mutas) == nil then
		return nil
	end
	for key in pairs(mutas) do
		local col = MUTATION_COLORS[tostring(key)]
		if col then
			return col
		end
	end
	return Color3.fromRGB(200, 220, 255)
end

function HiveData.IsRadioactive(cell)
	if type(cell) ~= "table" then return false end
	local r = cell.radiation
	if r == true then return true end
	if type(r) == "number" then
		if r > 1000000000 then
			return r > os.time()
		end
		return r > 0
	end
	return false
end

function HiveData.GetFavoriteFruit(beeType)
	local s = tostring(beeType or ""):gsub("^%s*(.-)%s*$", "%1"):gsub("%s+Bee$", "")
	local def = beeDefs[s] or beeDefs[s .. " Bee"]
	if not def or def.Rarity == "Event" then return nil end
	local likes = def.Tastes and def.Tastes.Treats and def.Tastes.Treats.Likes
	if type(likes) == "table" and likes[1] then
		return tostring(likes[1])
	end
	return nil
end

function HiveData.GetTreatValue(itemName, beeType)
	local def = type(eggDefs) == "table" and eggDefs[itemName]
	local baseVal = (def and tonumber(def.TreatValue)) or 10
	if beeType then
		local s = tostring(beeType):gsub("^%s*(.-)%s*$", "%1"):gsub("%s+Bee$", "")
		local bDef = beeDefs[s] or beeDefs[s .. " Bee"]
		local likes = bDef and bDef.Tastes and bDef.Tastes.Treats and bDef.Tastes.Treats.Likes
		if type(likes) == "table" then
			for _, fav in ipairs(likes) do
				if fav == itemName then
					return baseVal * 2
				end
			end
		end
	end
	return baseVal
end

function HiveData.FormatMutationValue(mutaKey, val)
	local def = mutaDefs[mutaKey]
	if not def or type(val) ~= "number" then
		return tostring(val)
	end
	if def.Op == "Mul" then
		return string.format("+%d%%", math.round((val - 1) * 100))
	elseif (def.Interval or 1) < 1 then
		return string.format("+%d%%", math.round(val * 100))
	end
	return string.format("+%d", math.round(val))
end

function HiveData.GetMutationDefs()
	local list = {}
	for key, def in pairs(mutaDefs) do
		if type(def) == "table" and def.DisplayName then
			local suffix = (def.Op == "Mul" or (def.Interval or 1) < 1) and " (%)" or " (+)"
			local minV = type(def.MinValue) == "table" and def.MinValue[1] or (tonumber(def.MinValue) or 0)
			local maxV = type(def.MaxValue) == "table" and (def.MaxValue[2] or def.MaxValue[1]) or (tonumber(def.MaxValue) or minV)
			table.insert(list, {
				key = key,
				label = tostring(def.DisplayName) .. suffix,
				op = def.Op,
				interval = tonumber(def.Interval) or 1,
				minVal = minV,
				maxVal = maxV,
			})
		end
	end
	table.sort(list, function(a, b)
		if a.label ~= b.label then return a.label < b.label end
		return a.key < b.key
	end)
	return list
end

function HiveData.FindEventEggAndJelly(beeName, customStats)
	local clean = tostring(beeName or ""):gsub("^%s*(.-)%s*$", "%1"):gsub("%s+Bee$", "")
	local bLow = clean:lower():gsub("%s+", "")
	if bLow == "" then return nil, nil end

	local stats = customStats or State.GetStats()
	local eggs = (type(stats) == "table" and type(stats.Eggs) == "table") and stats.Eggs or {}

	-- Also check live ClientStatCache in case RetrievePlayerStats was on cooldown
	local okCache, StatCache = pcall(function()
		return require(ReplicatedStorage:WaitForChild("ClientStatCache"))
	end)
	local cacheStats = okCache and StatCache and StatCache:Get()
	local cacheEggs = (type(cacheStats) == "table" and type(cacheStats.Eggs) == "table") and cacheStats.Eggs or {}

	local function getCount(k)
		local c = tonumber(eggs[k])
		if c == nil then c = tonumber(cacheEggs[k]) end
		return c or 0
	end

	local eggKey, jellyKey = nil, nil

	-- 1. Check EggTypes metadata if available
	if type(eggDefs) == "table" then
		for k, def in pairs(eggDefs) do
			if type(def) == "table" and getCount(k) > 0 then
				local defBee = tostring(def.Bee or def.BeeType or def.HatchBee or ""):lower():gsub("%s+", ""):gsub("bee$", "")
				local kl = tostring(k):lower():gsub("%s+", "")
				local dispLow = tostring(def.DisplayName or def.Name or ""):lower():gsub("%s+", "")
				local matchesBee = (defBee == bLow) or kl:find(bLow, 1, true) or dispLow:find(bLow, 1, true)
				if matchesBee then
					if kl:find("jelly", 1, true) or dispLow:find("jelly", 1, true) then
						jellyKey = jellyKey or k
					elseif defBee == bLow or kl == bLow or kl == (bLow .. "bee") or kl:find("egg", 1, true) or dispLow:find("egg", 1, true) then
						eggKey = eggKey or k
					end
				end
			end
		end
	end

	-- 2. Direct scan over owned Eggs keys (handles both spaced and unspaced names)
	local function scanPool(pool)
		for k, v in pairs(pool) do
			if type(v) == "number" and v > 0 then
				local kl = tostring(k):lower():gsub("%s+", "")
				if kl == (bLow .. "beejelly") or kl == (bLow .. "jelly") then
					jellyKey = jellyKey or k
				elseif kl == bLow or kl == (bLow .. "bee") or kl == (bLow .. "egg") or kl == (bLow .. "beeegg") then
					eggKey = eggKey or k
				end
			end
		end
	end
	scanPool(eggs)
	scanPool(cacheEggs)

	return eggKey, jellyKey
end

return HiveData
