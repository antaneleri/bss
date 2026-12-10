local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Import = ...
local Config = Import("core/Config.lua")
local State = Import("core/State.lua")
local Tween = Import("core/Tween.lua")
local HiveData = Import("modules/HiveData.lua")
local Teleport = Import("modules/Teleport.lua")

local ItemPackageEvent = ReplicatedStorage.Events:WaitForChild("ItemPackageEvent")
local ToyEvent = ReplicatedStorage.Events:WaitForChild("ToyEvent")

local Shops = {
	Running = false,
	Status = "Idle",
	OnStatusChanged = nil,
}

Shops.OrderedNames = {
	"Basic Egg Shop",
	"Treat Shop",
	"Royal Jelly Shop",
	"Ticket Shop",
	"Gumdrop Shop",
}

Shops.Defs = {
	["Basic Egg Shop"] = {
		name = "Basic Egg Shop",
		itemType = "Basic",
		displayItem = "Basic Eggs",
		location = "Egg Dispenser",
		currency = "Honey",
		maxBatch = 1000,
	},
	["Treat Shop"] = {
		name = "Treat Shop",
		itemType = "Treat",
		displayItem = "Treats",
		location = "Treat Dispenser",
		currency = "Honey",
		maxBatch = 1000000,
	},
	["Royal Jelly Shop"] = {
		name = "Royal Jelly Shop",
		itemType = "RoyalJelly",
		displayItem = "Royal Jellies",
		location = "Royal Jelly Dispenser",
		currency = "Honey",
		maxBatch = 1000000,
	},
	["Ticket Shop"] = {
		name = "Ticket Shop",
		itemType = "Ticket",
		displayItem = "Tickets",
		location = "Ticket Machine",
		currency = "Honey",
		maxBatch = 5000,
		purchaseLimit = 100000,
	},
	["Gumdrop Shop"] = {
		name = "Gumdrop Shop",
		itemType = "Gumdrops",
		displayItem = "Gumdrops",
		location = "Gumdrop Machine",
		currency = "Ticket",
		maxBatch = 3000,
	},
}

local function setStatus(msg)
	Shops.Status = msg
	State.SetStatus("Shops", msg)
	if Shops.OnStatusChanged then
		pcall(Shops.OnStatusChanged, msg)
	end
end

function Shops.FormatNum(n)
	n = tonumber(n) or 0
	if n >= 1e12 then
		return string.format("%.2fT", n / 1e12)
	elseif n >= 1e9 then
		return string.format("%.2fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.2fM", n / 1e6)
	end
	local s = tostring(math.floor(n + 0.5))
	return s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

local function getPurchasedCount(stats, itemType)
	local totals = type(stats) == "table" and stats.Totals
	local purch = type(totals) == "table" and totals.Purchases
	local eggs = type(purch) == "table" and purch.Eggs
	return (type(eggs) == "table" and tonumber(eggs[itemType])) or 0
end

local function singleBasicPrice(idx)
	local v = 1000
	for step = 0, idx - 2 do
		v = v + v * 0.5 + 1000 / (step + 1)
		if v >= 10000000 then
			return 10000000
		end
	end
	return v > 10000000 and 10000000 or v
end

local function singleTicketPrice(idx)
	if idx > 50000 then
		return math.floor(math.pow(idx - 50000, 1.85)) * 10000000 + 100000000000
	end
	local exp = idx < 500 and 1.2 or 1.7
	return math.floor(math.pow(idx - 1, exp)) * 1000 + 100000
end

function Shops.GetBalance(currency, stats)
	stats = stats or State.GetStats()
	if currency == "Ticket" then
		return (stats.Eggs and tonumber(stats.Eggs.Ticket)) or 0
	end
	return tonumber(stats.Honey) or 0
end

function Shops.GetOwned(shopKey, stats)
	local def = Shops.Defs[shopKey]
	if not def then return 0 end
	stats = stats or State.GetStats()
	return (stats.Eggs and tonumber(stats.Eggs[def.itemType])) or 0
end

function Shops.GetCost(shopKey, amount, stats)
	local def = Shops.Defs[shopKey]
	if not def then return nil end
	amount = math.floor(tonumber(amount) or 0)
	if amount <= 0 then
		return { currency = def.currency, amount = 0, limitReached = false }
	end

	stats = stats or State.GetStats()
	local bought = getPurchasedCount(stats, def.itemType)

	if def.purchaseLimit and (bought + amount) > def.purchaseLimit then
		return { currency = def.currency, amount = math.huge, limitReached = true }
	end

	if def.itemType == "Basic" then
		local total = 0
		for i = 1 + bought, bought + amount do
			local p = singleBasicPrice(i)
			total = total + p
			if p >= 10000000 and i < (bought + amount) then
				total = total + ((bought + amount) - i) * 10000000
				break
			end
		end
		return { currency = "Honey", amount = math.floor(total + 0.5), limitReached = false }

	elseif def.itemType == "RoyalJelly" then
		local total, i = 0, 0
		while i < amount do
			local p = math.min(1000000, 250000 + 10000 * (bought + i))
			total = total + p
			i = i + 1
			if p >= 1000000 then break end
		end
		if i < amount then
			total = total + (amount - i) * 1000000
		end
		return { currency = "Honey", amount = total, limitReached = false }

	elseif def.itemType == "Treat" then
		local total, i = 0, 0
		while i < amount do
			local p = math.min(10000, 100 + 100 * (bought + i))
			total = total + p
			i = i + 1
			if p >= 10000 then break end
		end
		if i < amount then
			total = total + (amount - i) * 10000
		end
		return { currency = "Honey", amount = total, limitReached = false }

	elseif def.itemType == "Ticket" then
		local total = 0
		for k = 0, amount - 1 do
			total = total + singleTicketPrice(1 + bought + k)
		end
		return { currency = "Honey", amount = total, limitReached = false }

	elseif def.itemType == "Gumdrops" then
		return { currency = "Ticket", amount = math.ceil(amount / 3), limitReached = false }
	end

	return nil
end

function Shops.GetMaxAffordable(shopKey, stats)
	local def = Shops.Defs[shopKey]
	if not def then return 0 end
	stats = stats or State.GetStats()
	local balance = Shops.GetBalance(def.currency, stats)
	if balance <= 0 then return 0 end

	if def.itemType == "Gumdrops" then
		return math.floor(balance) * 3
	end

	local bought = getPurchasedCount(stats, def.itemType)
	local owned = Shops.GetOwned(shopKey, stats)
	local maxCap = def.purchaseLimit and math.max(0, def.purchaseLimit - bought) or math.max(0, 50000000000000 - owned)
	if maxCap <= 0 then return 0 end

	if def.itemType == "Basic" then
		local count, spent = 0, 0
		while count < maxCap do
			local p = singleBasicPrice(1 + bought + count)
			if p >= 10000000 then
				local rem = math.floor((balance - spent) / 10000000)
				count = count + math.max(0, math.min(maxCap - count, rem))
				break
			end
			if spent + p > balance then break end
			spent = spent + p
			count = count + 1
		end
		return count

	elseif def.itemType == "RoyalJelly" then
		local count, spent = 0, 0
		while count < maxCap do
			local p = math.min(1000000, 250000 + 10000 * (bought + count))
			if p >= 1000000 then
				local rem = math.floor((balance - spent) / 1000000)
				count = count + math.max(0, math.min(maxCap - count, rem))
				break
			end
			if spent + p > balance then break end
			spent = spent + p
			count = count + 1
		end
		return count

	elseif def.itemType == "Treat" then
		local count, spent = 0, 0
		while count < maxCap do
			local p = math.min(10000, 100 + 100 * (bought + count))
			if p >= 10000 then
				local rem = math.floor((balance - spent) / 10000)
				count = count + math.max(0, math.min(maxCap - count, rem))
				break
			end
			if spent + p > balance then break end
			spent = spent + p
			count = count + 1
		end
		return count

	elseif def.itemType == "Ticket" then
		local count, spent = 0, 0
		while count < maxCap do
			local p = singleTicketPrice(1 + bought + count)
			if spent + p > balance then break end
			spent = spent + p
			count = count + 1
		end
		return count
	end

	return 0
end

local function isEventBeeClaimed(beeName, stats)
	local snap = HiveData.GetHiveSnapshot(stats)
	for _, c in ipairs(snap.bees) do
		if c.beeType == beeName then
			return true
		end
	end
	local eggs = stats.Eggs or {}
	local eggKey = beeName .. "Bee"
	local jellyKey = beeName .. "BeeJelly"
	return (tonumber(eggs[eggKey]) or 0) > 0 or (tonumber(eggs[jellyKey]) or 0) > 0
end

function Shops.GetClaimState(beeName, stats)
	stats = stats or State.GetStats()
	local claimed = isEventBeeClaimed(beeName, stats)
	local costItem = (beeName == "Vicious") and "Stinger" or "Gumdrops"
	local costAmount = (beeName == "Vicious") and 250 or 2500
	local ownedRes = (stats.Eggs and tonumber(stats.Eggs[costItem])) or 0
	return {
		claimed = claimed,
		costItem = costItem,
		costAmount = costAmount,
		ownedResource = ownedRes,
		canClaim = (not claimed) and (ownedRes >= costAmount),
	}
end

function Shops.Buy(shopKey, amount)
	if Shops.Running then return false, "Busy" end
	local def = Shops.Defs[shopKey]
	if not def then return false, "Unknown shop" end

	amount = math.floor(tonumber(amount) or 0)
	if amount <= 0 then
		setStatus("Enter amount > 0")
		return false, "Invalid amount"
	end

	Shops.Running = true
	local liveStats = State.RefreshStats()
	local costInfo = Shops.GetCost(shopKey, amount, liveStats)
	local balance = Shops.GetBalance(def.currency, liveStats)

	if costInfo.limitReached then
		local msg = "Purchase limit reached for " .. def.displayItem
		setStatus(msg)
		Shops.Running = false
		return false, msg
	end
	if costInfo.amount > balance then
		local maxAff = Shops.GetMaxAffordable(shopKey, liveStats)
		local msg = string.format("Need %s %s (Max: %s)", Shops.FormatNum(costInfo.amount), def.currency, Shops.FormatNum(maxAff))
		setStatus(msg)
		Shops.Running = false
		return false, msg
	end

	Tween.AcquireAtlasLock("Shops")
	setStatus("Tweening -> " .. def.location)
	if not Teleport.To(def.location) or not Shops.Running then
		setStatus("Stopped")
		Shops.Running = false
		Tween.ReleaseAtlasLock("Shops")
		return false, "Stopped"
	end

	local remaining = amount
	local boughtNow = 0
	while Shops.Running and remaining > 0 do
		local batch = math.min(remaining, def.maxBatch or remaining)
		setStatus(string.format("Buying %s x%s...", def.itemType, Shops.FormatNum(batch)))
		local ok, res = pcall(function()
			return ItemPackageEvent:InvokeServer("Purchase", {
				Type = def.itemType,
				Amount = batch,
				Category = "Eggs",
			})
		end)
		if not ok or res == false then
			setStatus("Purchase failed")
			break
		end
		boughtNow = boughtNow + batch
		remaining = remaining - batch
		if remaining > 0 then
			task.wait(0.25)
		end
	end

	task.wait(0.15)
	State.RefreshStats()
	if boughtNow > 0 then
		setStatus(string.format("Bought +%s %s", Shops.FormatNum(boughtNow), def.displayItem))
	end
	Shops.Running = false
	Tween.ReleaseAtlasLock("Shops")
	return boughtNow > 0
end

function Shops.BuyTopUp(shopKey, targetTotal)
	if Shops.Running then return false, "Busy" end
	local def = Shops.Defs[shopKey]
	if not def then return false, "Unknown shop" end

	targetTotal = math.floor(tonumber(targetTotal) or 0)
	local liveStats = State.RefreshStats()
	local owned = Shops.GetOwned(shopKey, liveStats)
	if targetTotal <= owned then
		local msg = string.format("Top-up must be > %s", Shops.FormatNum(owned))
		setStatus(msg)
		return false, msg
	end

	return Shops.Buy(shopKey, targetTotal - owned)
end

local function claimEventBee(beeName)
	if Shops.Running then return false, "Busy" end
	Shops.Running = true
	local liveStats = State.RefreshStats()
	local st = Shops.GetClaimState(beeName, liveStats)
	if st.claimed then
		setStatus(beeName .. " Bee already owned")
		Shops.Running = false
		return false, "Already owned"
	end
	if st.ownedResource < st.costAmount then
		local msg = string.format("Need %d %s (%d/%d)", st.costAmount, st.costItem, st.ownedResource, st.costAmount)
		setStatus(msg)
		Shops.Running = false
		return false, msg
	end

	local locName = (beeName == "Vicious") and "Vicious Bee" or "Gummy Bee"
	local toyName = (beeName == "Vicious") and "Vicious Bee Claimer" or "Gummy Bee Claimer"
	Tween.AcquireAtlasLock("Shops")
	setStatus("Tweening -> " .. locName)
	if not Teleport.To(locName) or not Shops.Running then
		setStatus("Stopped")
		Shops.Running = false
		Tween.ReleaseAtlasLock("Shops")
		return false, "Stopped"
	end

	task.wait(0.2)
	setStatus("Claiming " .. beeName .. " Bee...")
	pcall(ToyEvent.FireServer, ToyEvent, toyName)
	task.wait(0.45)
	State.RefreshStats()
	setStatus("Claimed " .. beeName .. " Bee!")
	Shops.Running = false
	Tween.ReleaseAtlasLock("Shops")
	return true
end

function Shops.ClaimVicious()
	return claimEventBee("Vicious")
end

function Shops.ClaimGummy()
	return claimEventBee("Gummy")
end

function Shops.Stop()
	if Shops.Running then
		Shops.Running = false
		Tween.Cancel()
		Tween.ReleaseAtlasLock("Shops")
		setStatus("Stopped")
	end
end

return Shops
