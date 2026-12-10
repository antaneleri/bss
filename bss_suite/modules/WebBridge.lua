local HttpService = game:GetService("HttpService")
local Import = ...
local Config = Import("core/Config.lua")
local ConfigManager = Import("core/ConfigManager.lua")
local State = Import("core/State.lua")
local Tween = Import("core/Tween.lua")
local Teleport = Import("modules/Teleport.lua")
local HiveData = Import("modules/HiveData.lua")
local HiveLevelUp = Import("modules/HiveLevelUp.lua")
local AutoHiveBuilder = Import("modules/AutoHiveBuilder.lua")
local Shops = Import("modules/Shops.lua")
local AutoAmulet = Import("modules/AutoAmulet.lua")

local WebBridge = {
	Running = false,
	StatusText = "Disconnected",
	OnStatusChanged = nil,
}

local httpRequest = request or http_request or (syn and syn.request)
local syncThread = nil
local serverNeedsCatalog = false

local function setBridgeStatus(msg)
	WebBridge.StatusText = msg
	if WebBridge.OnStatusChanged then
		pcall(WebBridge.OnStatusChanged, msg)
	end
end

local function trim(s)
	return (tostring(s or ""):gsub("^%s*(.-)%s*$", "%1"))
end

local function getBaseUrl()
	return trim(Config.WebDashboard and Config.WebDashboard.ServerUrl or "http://127.0.0.1:3000"):gsub("/+$", "")
end

local function makeHeaders()
	local h = { ["Content-Type"] = "application/json" }
	local tok = trim(Config.WebDashboard and Config.WebDashboard.AuthToken or "")
	if tok ~= "" then
		h["Authorization"] = "Bearer " .. tok
		h["X-Auth-Token"] = tok
	end
	return h
end

function WebBridge.SendAlert(level, title, message)
	local base = getBaseUrl()
	if base ~= "" and Config.WebDashboard and Config.WebDashboard.Enabled and httpRequest then
		pcall(httpRequest, {
			Url = base .. "/api/client/alert",
			Method = "POST",
			Headers = makeHeaders(),
			Body = HttpService:JSONEncode({
				accountId = State.LocalPlayer.Name,
				level = level or "info",
				title = title or "Alert",
				message = message or "",
			}),
		})
	elseif Config.Remote and trim(Config.Remote.WebhookUrl) ~= "" and httpRequest then
		local color = (level == "error" and 12083298) or (level == "success" and 6465668) or 12887922
		pcall(httpRequest, {
			Url = trim(Config.Remote.WebhookUrl),
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode({
				embeds = {{
					title = string.format("[%s] %s", State.LocalPlayer.Name, tostring(title or "Alert")),
					description = tostring(message or ""),
					color = color,
					timestamp = DateTime.now():ToIsoDate(),
				}},
			}),
		})
	end
end

local function buildSyncPayload()
	local stats = State.GetStats()
	local snap = HiveData.GetHiveSnapshot(stats)
	local eggs = stats.Eggs or {}

	local beesPayload = {}
	for _, cell in ipairs(snap.bees) do
		local vis = HiveData.GetBeeFaceVisual(cell.beeType, cell.gifted)
		local c = vis.bgColor
		table.insert(beesPayload, {
			col = cell.col,
			row = cell.row,
			beeType = cell.beeType,
			rarity = cell.rarity,
			gifted = cell.gifted,
			level = cell.level,
			mutas = cell.mutas,
			radioactive = HiveData.IsRadioactive(cell),
			bg = { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) },
		})
	end

	local equippedAmulets = {}
	for grp, am in pairs(stats.Amulets or {}) do
		if type(am) == "table" and am.Type then
			equippedAmulets[grp] = tostring(am.Type)
		end
	end

	local bCfg = Config.AutoHiveBuilder
	local fCfg = Config.HiveLevelUp
	local bMode = bCfg.FastRoll and ("Fast (" .. tostring(bCfg.FastRollBee) .. ")")
		or (bCfg.FreeRollMode and ("Free (" .. tostring(bCfg.FreeRollUntil) .. ")")
		or (bCfg.SmartRoll and "Smart" or "Single"))

	return {
		accountId = State.LocalPlayer.Name,
		alias = trim(Config.Remote and Config.Remote.AccountAlias or ""),
		status = {
			source = State.CurrentStatusSource,
			text = State.CurrentStatusText,
		},
		hive = {
			unlockedSlots = snap.unlockedSlots,
			honey = tonumber(stats.Honey) or 0,
			purchases = (stats.Totals and stats.Totals.Purchases and stats.Totals.Purchases.Eggs) or {},
			treats = snap.treats,
			royalJellies = snap.royalJellies,
			treatBondMult = snap.treatBondMult,
			eggs = {
				Treat = eggs.Treat or 0,
				RoyalJelly = eggs.RoyalJelly or 0,
				StarJelly = eggs.StarJelly or 0,
				Basic = eggs.Basic or 0,
				Ticket = eggs.Ticket or 0,
				Stinger = eggs.Stinger or 0,
				Gumdrops = eggs.Gumdrops or 0,
				ViciousBee = eggs.ViciousBee or 0,
				ViciousBeeJelly = eggs.ViciousBeeJelly or 0,
				GummyBee = eggs.GummyBee or 0,
				GummyBeeJelly = eggs.GummyBeeJelly or 0,
				StarTreat = eggs.StarTreat or 0,
				Neonberry = eggs.Neonberry or 0,
				Bitterberry = eggs.Bitterberry or 0,
				Strawberry = eggs.Strawberry or 0,
				Blueberry = eggs.Blueberry or 0,
				Pineapple = eggs.Pineapple or 0,
				SunflowerSeed = eggs.SunflowerSeed or 0,
			},
			bees = beesPayload,
		},
		beeCatalog = (function()
			if not serverNeedsCatalog then return nil end
			local list = {}
			for _, b in ipairs(HiveData.GetAllBees()) do
				local vn = HiveData.GetBeeFaceVisual(b.name, false).bgColor
				local vg = HiveData.GetBeeFaceVisual(b.name, true).bgColor
				table.insert(list, {
					name = b.name,
					rarity = b.rarity,
					bg = { math.round(vn.R * 255), math.round(vn.G * 255), math.round(vn.B * 255) },
					giftedBg = { math.round(vg.R * 255), math.round(vg.G * 255), math.round(vg.B * 255) },
				})
			end
			return list
		end)(),
		modules = {
			builder = {
				running = AutoHiveBuilder.Running,
				status = AutoHiveBuilder.Status,
				mode = bMode,
				eggType = bCfg.EggType,
				delay = bCfg.DelayBetweenRolls,
				smartRoll = bCfg.SmartRoll,
				autoStarTreat = bCfg.AutoUseStarTreat,
				freeRollMode = bCfg.FreeRollMode,
				freeRollUntil = bCfg.FreeRollUntil,
				freeRollRequireGifted = bCfg.FreeRollRequireGifted,
				freeRollSkipDupes = bCfg.FreeRollSkipDupes,
				fastRoll = bCfg.FastRoll,
				fastRollBee = bCfg.FastRollBee,
				fastRollStopHigher = bCfg.FastRollStopHigher,
				fastRollStopRarity = bCfg.FastRollStopRarity,
				keepFirstGifted = bCfg.KeepFirstGifted,
				keepGiftedDupes = bCfg.KeepGiftedDupes,
				neverSkipBees = bCfg.NeverSkipBees,
				neverSkipRarities = bCfg.NeverSkipRarities,
				targetBees = bCfg.TargetBees,
				hasCustomTargets = bCfg.HasCustomTargets,
				plannedMilestones = bCfg.PlannedMilestones,
				sacrificePriority = bCfg.SacrificePriority,
			},
			feed = {
				running = HiveLevelUp.Running,
				status = HiveLevelUp.Status,
				feedItem = fCfg.FeedItem,
				feedMode = fCfg.FeedMode,
				fixedAmount = fCfg.FixedAmount,
				fruitBatch = fCfg.FruitBatch,
				targetLevel = fCfg.TargetLevel,
				reserveTreats = fCfg.ReserveTreats,
				delay = fCfg.Delay,
				feedQueue = fCfg.FeedQueue,
				eventGiftOrder = bCfg.EventGiftOrder,
				mutaUseNeonberry = fCfg.MutaUseNeonberry,
				mutaBitterBatch = fCfg.MutaBitterBatch,
				mutaTargetType = fCfg.MutaTargetType,
				mutaMinValue = fCfg.MutaMinValue,
			},
			shops = {
				running = Shops.Running,
				status = Shops.Status,
				selectedShop = Config.Shops.SelectedShop,
				buyAmount = Config.Shops.BuyAmount,
				topUpTarget = Config.Shops.TopUpTarget,
			},
			tween = {
				speed = Config.Tween.Speed,
				stopAtlas = (Config.Tween.StopAtlas ~= false),
				disableAtlas = (Config.Tween.DisableAtlas == true),
			},
			amulet = {
				enabled = Config.AutoAmulet.Enabled,
				dryRun = Config.AutoAmulet.DryRun,
				equipped = equippedAmulets,
			},
			config = {
				activeProfile = ConfigManager.ActiveProfile,
				autoloadProfile = ConfigManager.AutoloadProfile,
				autoSave = ConfigManager.AutoSave,
				profiles = ConfigManager.ListProfiles(),
			},
		},
	}
end

local function refreshUI()
	local okUI, UI = pcall(Import, "ui/Components.lua")
	if okUI and UI and UI.RefreshAll then
		pcall(UI.RefreshAll)
	end
	local okHB, HB = pcall(Import, "ui/HiveBuilderWindow.lua")
	if okHB and HB and HB.Refresh then
		pcall(HB.Refresh)
	end
end

local function handleCommand(cmd)
	local action = cmd and cmd.action
	local p = (cmd and cmd.payload) or {}
	if not action then return end

	if action == "all.cancel" then
		Tween.Cancel()
		HiveLevelUp.Stop()
		AutoHiveBuilder.Stop()
	elseif action == "builder.start" then
		AutoHiveBuilder.Start()
	elseif action == "builder.stop" then
		AutoHiveBuilder.Stop()
	elseif action == "builder.setConfig" then
		local b = Config.AutoHiveBuilder
		if type(p.eggType) == "string" then b.EggType = p.eggType end
		if p.autoUseStarTreat ~= nil then b.AutoUseStarTreat = p.autoUseStarTreat == true end
		if p.smartRoll ~= nil then b.SmartRoll = p.smartRoll == true end
		if type(p.delayBetweenRolls) == "number" then b.DelayBetweenRolls = math.clamp(p.delayBetweenRolls, 0.1, 2.0) end
		if p.freeRollMode ~= nil then b.FreeRollMode = p.freeRollMode == true end
		if type(p.freeRollUntil) == "string" then b.FreeRollUntil = p.freeRollUntil end
		if p.freeRollRequireGifted ~= nil then b.FreeRollRequireGifted = p.freeRollRequireGifted == true end
		if p.freeRollSkipDupes ~= nil then b.FreeRollSkipDupes = p.freeRollSkipDupes == true end
		if p.fastRoll ~= nil then b.FastRoll = p.fastRoll == true end
		if type(p.fastRollBee) == "string" then b.FastRollBee = p.fastRollBee end
		if p.fastRollStopHigher ~= nil then b.FastRollStopHigher = p.fastRollStopHigher == true end
		if type(p.fastRollStopRarity) == "string" then b.FastRollStopRarity = p.fastRollStopRarity end
		if p.keepFirstGifted ~= nil then b.KeepFirstGifted = p.keepFirstGifted == true end
		if type(p.keepGiftedDupes) == "table" then b.KeepGiftedDupes = p.keepGiftedDupes end
		if type(p.neverSkipBees) == "table" then b.NeverSkipBees = p.neverSkipBees end
		if type(p.neverSkipRarities) == "table" then b.NeverSkipRarities = p.neverSkipRarities end
		if type(p.targetBees) == "table" then b.TargetBees = p.targetBees end
		if p.hasCustomTargets ~= nil then b.HasCustomTargets = p.hasCustomTargets == true end
		if type(p.plannedMilestones) == "table" then b.PlannedMilestones = p.plannedMilestones end
		if type(p.sacrificePriority) == "table" then
			b.SacrificePriority = p.sacrificePriority
			if AutoHiveBuilder.OnSacrificeChanged then pcall(AutoHiveBuilder.OnSacrificeChanged) end
		end
		ConfigManager.ScheduleAutoSave()
		refreshUI()
	elseif action == "builder.syncTargets" then
		local b = Config.AutoHiveBuilder
		table.clear(b.TargetBees)
		local snap = HiveData.GetHiveSnapshot(State.RefreshStats())
		for _, cell in ipairs(snap.bees) do
			local entry = b.TargetBees[cell.beeType] or { normal = 0, gifted = 0 }
			if cell.gifted then entry.gifted = entry.gifted + 1 else entry.normal = entry.normal + 1 end
			b.TargetBees[cell.beeType] = entry
		end
		b.HasCustomTargets = false
		ConfigManager.ScheduleAutoSave()
	elseif action == "builder.clearTargets" then
		table.clear(Config.AutoHiveBuilder.TargetBees)
		Config.AutoHiveBuilder.HasCustomTargets = true
		ConfigManager.ScheduleAutoSave()
	elseif action == "feed.setConfig" then
		local f = Config.HiveLevelUp
		if type(p.feedItem) == "string" then f.FeedItem = p.feedItem end
		if type(p.feedMode) == "string" then f.FeedMode = p.feedMode end
		if type(p.fixedAmount) == "number" then f.FixedAmount = math.max(1, math.floor(p.fixedAmount)) end
		if type(p.fruitBatch) == "number" then f.FruitBatch = math.max(1, math.floor(p.fruitBatch)) end
		if type(p.targetLevel) == "number" then f.TargetLevel = math.clamp(math.floor(p.targetLevel), 2, 25) end
		if type(p.reserveTreats) == "number" then f.ReserveTreats = math.max(0, math.floor(p.reserveTreats)) end
		if type(p.delay) == "number" then f.Delay = math.clamp(p.delay, 0.05, 1.5) end
		if type(p.feedQueue) == "table" then f.FeedQueue = p.feedQueue end
		if type(p.eventGiftOrder) == "table" then Config.AutoHiveBuilder.EventGiftOrder = p.eventGiftOrder end
		if p.mutaUseNeonberry ~= nil then f.MutaUseNeonberry = p.mutaUseNeonberry == true end
		if type(p.mutaBitterBatch) == "number" then f.MutaBitterBatch = math.max(1, math.floor(p.mutaBitterBatch)) end
		if type(p.mutaTargetType) == "string" then f.MutaTargetType = p.mutaTargetType end
		if type(p.mutaMinValue) == "number" then f.MutaMinValue = p.mutaMinValue end
		ConfigManager.ScheduleAutoSave()
		refreshUI()
	elseif action == "feed.run" then
		task.spawn(HiveLevelUp.RunFeed)
	elseif action == "feed.mutate" then
		task.spawn(HiveLevelUp.RunMutate)
	elseif action == "feed.giftEvents" then
		task.spawn(HiveLevelUp.GiftEventBees)
	elseif action == "feed.stop" then
		HiveLevelUp.Stop()
	elseif action == "teleport.to" and type(p.location) == "string" then
		task.spawn(Teleport.To, p.location)
	elseif action == "teleport.setSpeed" and type(p.speed) == "number" then
		Config.Tween.Speed = math.clamp(math.floor(p.speed), 15, 200)
		ConfigManager.ScheduleAutoSave()
		refreshUI()
	elseif action == "teleport.setAtlas" then
		if p.stopAtlas ~= nil then
			Config.Tween.StopAtlas = (p.stopAtlas == true)
			Tween.SyncAtlasState()
		end
		if p.disableAtlas ~= nil then
			Tween.SetAtlasDisabled(p.disableAtlas == true)
		end
		ConfigManager.ScheduleAutoSave()
		refreshUI()
	elseif action == "teleport.cancel" then
		Tween.Cancel()
	elseif action == "amulet.set" then
		if p.enabled ~= nil then
			Config.AutoAmulet.Enabled = p.enabled == true
			if Config.AutoAmulet.Enabled then AutoAmulet.Start() else AutoAmulet.Stop() end
		end
		if p.dryRun ~= nil then
			Config.AutoAmulet.DryRun = p.dryRun == true
		end
		ConfigManager.ScheduleAutoSave()
		refreshUI()
	elseif action == "config.load" and type(p.name) == "string" then
		if ConfigManager.Load(p.name) then refreshUI() end
	elseif action == "config.save" and type(p.name) == "string" then
		ConfigManager.Save(p.name)
	elseif action == "config.autoload" and type(p.name) == "string" then
		ConfigManager.SetAutoload(p.name)
	elseif action == "config.delete" and type(p.name) == "string" then
		ConfigManager.Delete(p.name)
	elseif action == "config.setAutoSave" then
		ConfigManager.SetAutoSave(p.enabled == true)
	elseif action == "config.resetDefaults" then
		ConfigManager.ResetDefaults()
		refreshUI()
	elseif action == "shops.setConfig" then
		if type(p.selectedShop) == "string" then Config.Shops.SelectedShop = p.selectedShop end
		if type(p.buyAmount) == "number" then Config.Shops.BuyAmount = math.max(0, math.floor(p.buyAmount)) end
		if type(p.topUpTarget) == "number" then Config.Shops.TopUpTarget = math.max(0, math.floor(p.topUpTarget)) end
		ConfigManager.ScheduleAutoSave()
		refreshUI()
	elseif action == "shops.buy" then
		task.spawn(Shops.Buy, p.shop or Config.Shops.SelectedShop, tonumber(p.amount))
	elseif action == "shops.topUp" then
		task.spawn(Shops.BuyTopUp, p.shop or Config.Shops.SelectedShop, tonumber(p.target))
	elseif action == "shops.stop" then
		Shops.Stop()
	elseif action == "shops.claimVicious" then
		task.spawn(Shops.ClaimVicious)
	elseif action == "shops.claimGummy" then
		task.spawn(Shops.ClaimGummy)
	end
end

function WebBridge.Start()
	if WebBridge.Running or not httpRequest then return end
	local base = getBaseUrl()
	if base == "" then
		setBridgeStatus("Missing Server URL")
		return
	end

	serverNeedsCatalog = false
	WebBridge.Running = true
	setBridgeStatus("Connecting...")
	syncThread = task.spawn(function()
		while WebBridge.Running do
			local payload = buildSyncPayload()
			local ok, res = pcall(httpRequest, {
				Url = getBaseUrl() .. "/api/client/sync",
				Method = "POST",
				Headers = makeHeaders(),
				Body = HttpService:JSONEncode(payload),
			})
			if ok and res and res.StatusCode == 200 then
				setBridgeStatus("Connected")
				local okD, data = pcall(HttpService.JSONDecode, HttpService, res.Body)
				if okD and type(data) == "table" then
					if data.hasCatalog == true then
						serverNeedsCatalog = false
					elseif data.hasCatalog == false then
						serverNeedsCatalog = true
					end
					if type(data.commands) == "table" then
						for _, cmd in ipairs(data.commands) do
							pcall(handleCommand, cmd)
						end
					end
				end
			else
				setBridgeStatus("Offline (" .. tostring(res and res.StatusCode or "err") .. ")")
			end
			task.wait(math.clamp(tonumber(Config.WebDashboard and Config.WebDashboard.SyncInterval) or 2, 0.5, 15))
		end
	end)
end

function WebBridge.Stop()
	WebBridge.Running = false
	if syncThread then
		pcall(task.cancel, syncThread)
		syncThread = nil
	end
	setBridgeStatus("Disconnected")
end

return WebBridge
