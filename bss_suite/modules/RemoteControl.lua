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
local AutoAmulet = Import("modules/AutoAmulet.lua")

local RemoteControl = {
	Polling = false,
	StatusText = "Disconnected",
	OnStatusChanged = nil,
}

local httpRequest = request or http_request or (syn and syn.request)
local lastMessageId = nil
local pollThread = nil

local CATEGORY_ORDER = {
	"General",
	"Navigation",
	"Feed & Mutate",
	"Auto Builder",
	"Amulets",
	"Configs",
}

local function setRemoteStatus(text)
	RemoteControl.StatusText = text
	if RemoteControl.OnStatusChanged then
		pcall(RemoteControl.OnStatusChanged, text)
	end
end

local function trim(s)
	return (tostring(s or ""):gsub("^%s*(.-)%s*$", "%1"))
end

local function splitCSV(str)
	local out = {}
	for part in tostring(str or ""):gmatch("[^,]+") do
		local t = trim(part)
		if t ~= "" then
			table.insert(out, t)
		end
	end
	return out
end

function RemoteControl.SaveLocal()
	return ConfigManager.Save(ConfigManager.ActiveProfile)
end

function RemoteControl.LoadLocal()
	return ConfigManager.Load(ConfigManager.ActiveProfile)
end

function RemoteControl.SendWebhook(title, description, color, fields)
	local url = trim(Config.Remote.WebhookUrl)
	if url == "" or not httpRequest then return false end

	local player = State.LocalPlayer
	local alias = trim(Config.Remote.AccountAlias)
	local tag = alias ~= "" and (player.Name .. " [" .. alias .. "]") or player.Name

	local embed = {
		title = title,
		description = description,
		color = color or 12887922,
		footer = { text = "Account: " .. tag .. " | Prefix: " .. (Config.Remote.CommandPrefix or "!") },
		timestamp = DateTime.now():ToIsoDate(),
	}
	if type(fields) == "table" and #fields > 0 then
		embed.fields = fields
	end

	local body = HttpService:JSONEncode({ embeds = { embed } })
	local ok, res = pcall(httpRequest, {
		Url = url,
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json" },
		Body = body,
	})
	return ok and res and (res.StatusCode == 200 or res.StatusCode == 204)
end

local function isAccountTargeted(targetArg)
	local cfg = Config.Remote
	local playerName = State.LocalPlayer.Name:lower()
	local alias = trim(cfg.AccountAlias):lower()

	if cfg.OnlyAddedAccounts then
		local registered = false
		for _, entry in ipairs(splitCSV(cfg.AddedAccounts)) do
			local el = entry:lower()
			if el == playerName or (alias ~= "" and el == alias) then
				registered = true
				break
			end
		end
		if not registered then return false end
	end

	local t = trim(targetArg):lower()
	if t == "" or t == "all" then
		return true
	end

	for _, item in ipairs(splitCSV(t)) do
		if item == playerName or (alias ~= "" and item == alias) then
			return true
		end
	end
	return false
end

local function isUserAllowed(authorId)
	local allowed = splitCSV(Config.Remote.AllowedUserIds)
	if #allowed == 0 then return true end
	for _, id in ipairs(allowed) do
		if id == tostring(authorId) then
			return true
		end
	end
	return false
end

local function resolveLocation(query)
	local q = trim(query):lower()
	if q == "" then return nil end
	for _, key in ipairs(Teleport.OrderedKeys) do
		if key:lower() == q then
			return key
		end
	end
	for _, key in ipairs(Teleport.OrderedKeys) do
		if key:lower():find(q, 1, true) then
			return key
		end
	end
	return nil
end

local COMMANDS = {}

local function registerCommand(name, def)
	def.name = name
	COMMANDS[name] = def
end

function RemoteControl.GetCommandGroups()
	local groups = {}
	for _, cat in ipairs(CATEGORY_ORDER) do
		groups[cat] = {}
	end
	for _, def in pairs(COMMANDS) do
		local cat = def.category or "General"
		groups[cat] = groups[cat] or {}
		table.insert(groups[cat], def)
	end
	for _, list in pairs(groups) do
		table.sort(list, function(a, b) return a.name < b.name end)
	end
	return CATEGORY_ORDER, groups
end

function RemoteControl.SendHelpEmbed(topic)
	local prefix = Config.Remote.CommandPrefix or "!"
	local categories, groups = RemoteControl.GetCommandGroups()
	local q = trim(topic):lower()

	if q ~= "" then
		-- Match specific command
		local exactCmd = COMMANDS[q]
		if exactCmd then
			return RemoteControl.SendWebhook(
				"Command: " .. prefix .. exactCmd.name,
				string.format("**Category:** %s\n**Usage:** `%s`\n**Info:** %s",
					exactCmd.category, exactCmd.usage:gsub("!", prefix), exactCmd.desc),
				6465668
			)
		end

		-- Match category
		for _, cat in ipairs(categories) do
			if cat:lower():find(q, 1, true) then
				local lines = {}
				for _, def in ipairs(groups[cat]) do
					table.insert(lines, string.format("`%s`\n%s", def.usage:gsub("!", prefix), def.desc))
				end
				return RemoteControl.SendWebhook("Help • " .. cat, table.concat(lines, "\n\n"), 6465668)
			end
		end
	end

	-- Full categorized overview embed
	local fields = {}
	for _, cat in ipairs(categories) do
		local list = groups[cat]
		if list and #list > 0 then
			local lines = {}
			for _, def in ipairs(list) do
				table.insert(lines, string.format("`%s` — %s", def.usage:gsub("!", prefix), def.short or def.desc))
			end
			table.insert(fields, {
				name = cat,
				value = table.concat(lines, "\n"),
				inline = false,
			})
		end
	end

	return RemoteControl.SendWebhook(
		"BSS Suite • Command Menu",
		string.format("Use `<target>` = `all`, player name, or alias.\nDetailed help: `%shelp <target> <category|cmd>`", prefix),
		6465668,
		fields
	)
end

-- ========================
-- COMMAND DEFINITIONS
-- ========================
registerCommand("help", {
	category = "General",
	usage = "!help [target] [category]",
	short = "Show categorized command menu.",
	desc = "Displays all commands grouped by module, or details for a category/command.",
	noTargetRequired = true,
	run = function(args)
		local arg2 = args[2]
		local arg3 = args[3]
		if not arg2 then
			RemoteControl.SendHelpEmbed("")
			return
		end
		-- Check if arg2 is a category/command instead of an account target
		local a2l = arg2:lower()
		local isTopic = COMMANDS[a2l] ~= nil
		if not isTopic then
			for _, cat in ipairs(CATEGORY_ORDER) do
				if cat:lower():find(a2l, 1, true) then
					isTopic = true
					break
				end
			end
		end
		if isTopic and not arg3 then
			RemoteControl.SendHelpEmbed(arg2)
		elseif isAccountTargeted(arg2) then
			RemoteControl.SendHelpEmbed(arg3 or "")
		end
	end,
})

registerCommand("ping", {
	category = "General",
	usage = "!ping <target>",
	short = "Check online status & active task.",
	desc = "Replies with current module status and profile name.",
	run = function()
		RemoteControl.SendWebhook(
			"Pong",
			string.format("Online and listening.\nProfile: **%s**\nTask: **%s • %s**",
				ConfigManager.ActiveProfile, State.CurrentStatusSource, State.CurrentStatusText),
			6465668
		)
	end,
})

registerCommand("status", {
	category = "General",
	usage = "!status <target>",
	short = "Account overview (hive, items, modules).",
	desc = "Sends a full dashboard embed with bees, resources, and active toggles.",
	run = function()
		local stats = State.RefreshStats()
		local s = HiveData.GetHiveSnapshot(stats)
		local eggs = stats.Eggs or {}

		local fields = {
			{
				name = "Hive",
				value = string.format("Bees: **%d/%d**\nBond Mult: **x%.2f**\nTask: **%s** (%s)",
					#s.bees, s.unlockedSlots, s.treatBondMult, State.CurrentStatusSource, State.CurrentStatusText),
				inline = true,
			},
			{
				name = "Resources",
				value = string.format("Treats: **%d** | Star Treat: **%d**\nRJ: **%d** | Star Jelly: **%d**\nBasic: **%d** | Neon: **%d** | Bitter: **%d**",
					eggs.Treat or 0, eggs.StarTreat or 0,
					eggs.RoyalJelly or 0, eggs.StarJelly or 0,
					eggs.Basic or 0, eggs.Neonberry or 0, eggs.Bitterberry or 0),
				inline = true,
			},
			{
				name = "Modules",
				value = string.format("Builder: **%s** | Feed: **%s**\nAmulet: **%s** (Dry=%s)\nTween Speed: **%d** | Profile: **%s**",
					AutoHiveBuilder.Running and "ON" or "OFF",
					HiveLevelUp.Running and "ON" or "OFF",
					Config.AutoAmulet.Enabled and "ON" or "OFF",
					tostring(Config.AutoAmulet.DryRun),
					Config.Tween.Speed,
					ConfigManager.ActiveProfile),
				inline = false,
			},
		}
		RemoteControl.SendWebhook("Account Status", nil, 6465668, fields)
	end,
})

registerCommand("cancel", {
	category = "General",
	usage = "!cancel <target>",
	short = "Stop all active tasks.",
	desc = "Cancels active Tween, Feed/Mutate, and Auto Builder.",
	run = function()
		Tween.Cancel()
		HiveLevelUp.Stop()
		AutoHiveBuilder.Stop()
		RemoteControl.SendWebhook("Stopped", "Cancelled active Tween, Feed, and Auto Builder tasks.", 12083298)
	end,
})

registerCommand("tween", {
	category = "Navigation",
	usage = "!tween <target> <location>",
	short = "Tween to a map location.",
	desc = "Flies to a location from Teleport (supports partial names like `moon`, `red`, `hive`).",
	run = function(args)
		local query = table.concat(args, " ", 3)
		local loc = resolveLocation(query)
		if not loc then
			RemoteControl.SendWebhook("Tween Failed", "Unknown location `" .. query .. "`. Use `!locations` to list targets.", 12083298)
			return
		end
		task.spawn(function()
			local ok = Teleport.To(loc)
			RemoteControl.SendWebhook("Tween -> " .. loc, ok and "Arrived." or "Failed or cancelled.", ok and 6465668 or 12083298)
		end)
	end,
})

registerCommand("locations", {
	category = "Navigation",
	usage = "!locations <target>",
	short = "List available tween destinations.",
	desc = "Lists all valid Teleport locations.",
	run = function()
		RemoteControl.SendWebhook("Teleport Locations", "`" .. table.concat(Teleport.OrderedKeys, "`, `") .. "`", 6465668)
	end,
})

registerCommand("speed", {
	category = "Navigation",
	usage = "!speed <target> <15-200>",
	short = "Set Tween speed.",
	desc = "Updates Tween flight speed (clamped 15..200) and saves config.",
	run = function(args)
		local spd = tonumber(args[3])
		if not spd then
			RemoteControl.SendWebhook("Usage", "`!speed <target> <15-200>`", 12083298)
			return
		end
		Config.Tween.Speed = math.clamp(math.floor(spd), 15, 200)
		ConfigManager.ScheduleAutoSave()
		RemoteControl.SendWebhook("Tween Speed", "Set to **" .. Config.Tween.Speed .. "**", 6465668)
	end,
})

registerCommand("feed", {
	category = "Feed & Mutate",
	usage = "!feed <target> [budget]",
	short = "Feed Treats evenly to all bees.",
	desc = "Distributes all (or `[budget]`) Treats evenly across hive bees.",
	run = function(args)
		local budget = tonumber(args[3])
		task.spawn(function()
			RemoteControl.SendWebhook("Feed", "Started even Treat feeding...")
			HiveLevelUp.FeedAllEvenly(budget)
			RemoteControl.SendWebhook("Feed Finished", HiveLevelUp.Status, 6465668)
		end)
	end,
})

registerCommand("feedrun", {
	category = "Feed & Mutate",
	usage = "!feedrun <target>",
	short = "Run Feed tab configuration.",
	desc = "Runs Feed using configured Food, Mode, Level/Amount, and Queue.",
	run = function()
		local cfg = Config.HiveLevelUp
		task.spawn(function()
			RemoteControl.SendWebhook("Feed Started", string.format("Food: **%s** | Mode: **%s**", tostring(cfg.FeedItem), tostring(cfg.FeedMode)))
			HiveLevelUp.RunFeed()
			RemoteControl.SendWebhook("Feed Finished", HiveLevelUp.Status, 6465668)
		end)
	end,
})

registerCommand("mutate", {
	category = "Feed & Mutate",
	usage = "!mutate <target>",
	short = "Run Mutations (Neon + Bitterberry).",
	desc = "Runs mutation rolling using configured batch, target mutation, and queue.",
	run = function()
		local cfg = Config.HiveLevelUp
		task.spawn(function()
			RemoteControl.SendWebhook("Mutations Started", string.format("Target: **%s** | Batch: **%d**", tostring(cfg.MutaTargetType), cfg.MutaBitterBatch or 50))
			HiveLevelUp.RunMutate()
			RemoteControl.SendWebhook("Mutations Finished", HiveLevelUp.Status, 6465668)
		end)
	end,
})

registerCommand("giftevents", {
	category = "Feed & Mutate",
	usage = "!giftevents <target>",
	short = "Gift Event bees by strict order.",
	desc = "Feeds Star Treats strictly along EventGiftOrder.",
	run = function()
		task.spawn(function()
			RemoteControl.SendWebhook("Event Gifting", "Started Star Treat gifting along EventGiftOrder...")
			HiveLevelUp.GiftEventBees()
			RemoteControl.SendWebhook("Event Gifting Finished", HiveLevelUp.Status, 6465668)
		end)
	end,
})

registerCommand("stopfeed", {
	category = "Feed & Mutate",
	usage = "!stopfeed <target>",
	short = "Stop active Feed/Mutate/Gift task.",
	desc = "Stops any running HiveLevelUp task.",
	run = function()
		HiveLevelUp.Stop()
		RemoteControl.SendWebhook("Feed Stopped", "Stopped active Feed/Mutate/Gift task.", 12083298)
	end,
})

registerCommand("builder", {
	category = "Auto Builder",
	usage = "!builder <target> <start|stop|status>",
	short = "Control or inspect Auto Hive Builder.",
	desc = "Starts, stops, or reports the mode & status of AutoHiveBuilder.",
	run = function(args)
		local action = args[3] and args[3]:lower()
		local cfg = Config.AutoHiveBuilder
		if action == "start" then
			AutoHiveBuilder.Start()
			RemoteControl.SendWebhook("Auto Builder", "Started.", 6465668)
		elseif action == "stop" then
			AutoHiveBuilder.Stop()
			RemoteControl.SendWebhook("Auto Builder", "Stopped.", 12083298)
		elseif action == "status" then
			local mode = cfg.FastRoll and ("Fast (" .. tostring(cfg.FastRollBee) .. ")")
				or (cfg.FreeRollMode and ("Free (" .. tostring(cfg.FreeRollUntil) .. ")"))
				or (cfg.SmartRoll and "Smart Build" or "Single Roll")
			RemoteControl.SendWebhook(
				"Auto Builder Status",
				string.format("Running: **%s**\nMode: **%s**\nEgg: **%s** | Delay: **%.2fs**\nAuto Star Treat: **%s**\nStatus: **%s**",
					tostring(AutoHiveBuilder.Running), mode, tostring(cfg.EggType),
					tonumber(cfg.DelayBetweenRolls) or 0.45, tostring(cfg.AutoUseStarTreat == true), tostring(AutoHiveBuilder.Status)),
				6465668
			)
		else
			RemoteControl.SendWebhook("Usage", "`!builder <target> <start|stop|status>`", 12083298)
		end
	end,
})

registerCommand("amulet", {
	category = "Amulets",
	usage = "!amulet <target> <on|off|dry|live|status>",
	short = "Control Auto Amulet evaluator.",
	desc = "Toggles Auto Amulet watcher, DryRun/Live mode, or prints equipped amulets.",
	run = function(args)
		local mode = args[3] and args[3]:lower()
		if mode == "on" then
			Config.AutoAmulet.Enabled = true
			AutoAmulet.Start()
		elseif mode == "off" then
			Config.AutoAmulet.Enabled = false
			AutoAmulet.Stop()
		elseif mode == "dry" then
			Config.AutoAmulet.DryRun = true
		elseif mode == "live" then
			Config.AutoAmulet.DryRun = false
		elseif mode == "status" then
			local stats = State.GetStats()
			local lines = {}
			for grp, am in pairs(stats.Amulets or {}) do
				if type(am) == "table" and am.Type then
					table.insert(lines, string.format("**%s:** %s", grp, tostring(am.Type)))
				end
			end
			table.sort(lines)
			RemoteControl.SendWebhook(
				"Amulet Status",
				string.format("Watcher: **%s** | DryRun: **%s**\n\n%s",
					tostring(Config.AutoAmulet.Enabled), tostring(Config.AutoAmulet.DryRun),
					#lines > 0 and table.concat(lines, "\n") or "No amulets found."),
				6465668
			)
			return
		else
			RemoteControl.SendWebhook("Usage", "`!amulet <target> <on|off|dry|live|status>`", 12083298)
			return
		end
		ConfigManager.ScheduleAutoSave()
		RemoteControl.SendWebhook("Auto Amulet", string.format("Enabled=**%s** | DryRun=**%s**", tostring(Config.AutoAmulet.Enabled), tostring(Config.AutoAmulet.DryRun)), 6465668)
	end,
})

registerCommand("config", {
	category = "Configs",
	usage = "!config <target> <list|save|load|autoload> [name]",
	short = "Manage config profiles.",
	desc = "Lists profiles, saves current config, loads a profile, or sets autoload.",
	run = function(args)
		local sub = args[3] and args[3]:lower()
		local name = args[4]
		if sub == "list" then
			local list = ConfigManager.ListProfiles()
			RemoteControl.SendWebhook(
				"Config Profiles",
				string.format("Active: **%s** | Autoload: **%s**\nSaved: `%s`",
					ConfigManager.ActiveProfile, ConfigManager.AutoloadProfile, table.concat(list, "`, `")),
				6465668
			)
		elseif sub == "save" then
			local ok = ConfigManager.Save(name or ConfigManager.ActiveProfile)
			RemoteControl.SendWebhook("Config Save", ok and ("Saved **" .. ConfigManager.ActiveProfile .. "**.") or "Failed to save.", ok and 6465668 or 12083298)
		elseif sub == "load" and name then
			local ok = ConfigManager.Load(name)
			if ok then
				local okUI, UI = pcall(Import, "ui/Components.lua")
				if okUI and UI and UI.RefreshAll then pcall(UI.RefreshAll) end
			end
			RemoteControl.SendWebhook("Config Load", ok and ("Loaded **" .. ConfigManager.ActiveProfile .. "**.") or ("Profile `" .. name .. "` not found."), ok and 6465668 or 12083298)
		elseif sub == "autoload" and name then
			ConfigManager.SetAutoload(name)
			RemoteControl.SendWebhook("Config Autoload", "Autoload set to **" .. ConfigManager.AutoloadProfile .. "**.", 6465668)
		else
			RemoteControl.SendWebhook("Usage", "`!config <target> <list|save|load|autoload> [name]`", 12083298)
		end
	end,
})

local function executeCommand(content)
	local prefix = Config.Remote.CommandPrefix or "!"
	if content:sub(1, #prefix) ~= prefix then return end

	local args = {}
	for word in content:sub(#prefix + 1):gmatch("%S+") do
		table.insert(args, word)
	end
	local cmdName = args[1] and args[1]:lower()
	local def = cmdName and COMMANDS[cmdName]
	if not def then return end

	if def.noTargetRequired then
		State.SetStatus("Remote", prefix .. cmdName)
		def.run(args)
		return
	end

	local target = args[2]
	if not target or not isAccountTargeted(target) then return end

	State.SetStatus("Remote", prefix .. cmdName .. " " .. tostring(target))
	def.run(args)
end

function RemoteControl.StartPolling()
	if RemoteControl.Polling or not httpRequest then return end
	local token = trim(Config.Remote.BotToken)
	local channel = trim(Config.Remote.ChannelId)
	if token == "" or channel == "" then
		setRemoteStatus("Missing BotToken or ChannelId")
		warn("[RemoteControl] BotToken and ChannelId are required to poll Discord commands.")
		return
	end

	RemoteControl.Polling = true
	setRemoteStatus("Connecting...")
	pollThread = task.spawn(function()
		local url = "https://discord.com/api/v10/channels/" .. channel .. "/messages?limit=5"
		local headers = { ["Authorization"] = "Bot " .. token }

		local okInit, resInit = pcall(httpRequest, { Url = url, Method = "GET", Headers = headers })
		if okInit and resInit and resInit.StatusCode == 200 then
			local okD, msgs = pcall(HttpService.JSONDecode, HttpService, resInit.Body)
			if okD and type(msgs) == "table" and msgs[1] then
				lastMessageId = msgs[1].id
			end
			setRemoteStatus(string.format("Connected (poll %ds)", math.max(3, tonumber(Config.Remote.PollInterval) or 5)))
		else
			setRemoteStatus("Auth / Channel Error (" .. tostring(resInit and resInit.StatusCode or "?") .. ")")
		end

		while RemoteControl.Polling do
			local interval = math.max(3, tonumber(Config.Remote.PollInterval) or 5)
			local waitTime = interval + (math.random(0, 15) / 10)
			task.wait(waitTime)
			if not RemoteControl.Polling then break end

			local ok, res = pcall(httpRequest, { Url = url, Method = "GET", Headers = headers })
			if ok and res then
				if res.StatusCode == 429 then
					local okR, body = pcall(HttpService.JSONDecode, HttpService, res.Body)
					local retry = (okR and type(body) == "table" and tonumber(body.retry_after)) or 5
					setRemoteStatus(string.format("Discord 429 (retry %.1fs)", retry))
					task.wait(retry + 0.5)
				elseif res.StatusCode == 200 then
					setRemoteStatus(string.format("Connected (poll %ds)", interval))
					local okD, msgs = pcall(HttpService.JSONDecode, HttpService, res.Body)
					if okD and type(msgs) == "table" and #msgs > 0 then
						local newestId = msgs[1].id
						if lastMessageId and newestId ~= lastMessageId then
							local toRun = {}
							for _, msg in ipairs(msgs) do
								if msg.id == lastMessageId then break end
								table.insert(toRun, 1, msg)
							end
							for _, msg in ipairs(toRun) do
								if msg.author and not msg.author.bot and isUserAllowed(msg.author.id) then
									pcall(executeCommand, msg.content or "")
								end
							end
						end
						lastMessageId = newestId
					end
				else
					setRemoteStatus("HTTP Error " .. tostring(res.StatusCode))
				end
			end
		end
	end)
end

function RemoteControl.StopPolling()
	RemoteControl.Polling = false
	if pollThread then
		pcall(task.cancel, pollThread)
		pollThread = nil
	end
	setRemoteStatus("Disconnected")
end

return RemoteControl
