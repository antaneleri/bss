local HttpService = game:GetService("HttpService")
local Import = ...
local Config = Import("core/Config.lua")
local State = Import("core/State.lua")
local Tween = Import("core/Tween.lua")
local Teleport = Import("modules/Teleport.lua")
local HiveData = Import("modules/HiveData.lua")
local HiveLevelUp = Import("modules/HiveLevelUp.lua")
local AutoHiveBuilder = Import("modules/AutoHiveBuilder.lua")
local AutoAmulet = Import("modules/AutoAmulet.lua")

local RemoteControl = {
	Polling = false,
}

local LOCAL_FILE = "bss_suite_remote.json"
local httpRequest = request or http_request or (syn and syn.request)
local lastMessageId = nil
local pollThread = nil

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
	if typeof(writefile) ~= "function" then return false end
	local cfg = Config.Remote
	local payload = {
		WebhookUrl = cfg.WebhookUrl,
		BotToken = cfg.BotToken,
		ChannelId = cfg.ChannelId,
		AllowedUserIds = cfg.AllowedUserIds,
		AccountAlias = cfg.AccountAlias,
		AddedAccounts = cfg.AddedAccounts,
		OnlyAddedAccounts = cfg.OnlyAddedAccounts,
		AutoConnect = cfg.AutoConnect,
		TweenSpeed = Config.Tween.Speed,
	}
	local ok = pcall(writefile, LOCAL_FILE, HttpService:JSONEncode(payload))
	return ok
end

function RemoteControl.LoadLocal()
	if typeof(isfile) ~= "function" or typeof(readfile) ~= "function" then return false end
	if not isfile(LOCAL_FILE) then return false end
	local okRead, raw = pcall(readfile, LOCAL_FILE)
	if not okRead then return false end
	local okDec, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not okDec or type(data) ~= "table" then return false end

	local cfg = Config.Remote
	for _, key in ipairs({
		"WebhookUrl", "BotToken", "ChannelId", "AllowedUserIds",
		"AccountAlias", "AddedAccounts", "OnlyAddedAccounts", "AutoConnect",
	}) do
		if data[key] ~= nil then
			cfg[key] = data[key]
		end
	end
	if type(data.TweenSpeed) == "number" then
		Config.Tween.Speed = data.TweenSpeed
	end
	return true
end

function RemoteControl.SendWebhook(title, description, color)
	local url = trim(Config.Remote.WebhookUrl)
	if url == "" or not httpRequest then return false end

	local player = State.LocalPlayer
	local alias = trim(Config.Remote.AccountAlias)
	local tag = alias ~= "" and (player.Name .. " [" .. alias .. "]") or player.Name

	local body = HttpService:JSONEncode({
		embeds = {
			{
				title = title,
				description = description,
				color = color or 12887922,
				footer = { text = "Account: " .. tag },
				timestamp = DateTime.now():ToIsoDate(),
			},
		},
	})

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

local function executeCommand(content)
	local prefix = Config.Remote.CommandPrefix or "!"
	if content:sub(1, #prefix) ~= prefix then return end

	local args = {}
	for word in content:sub(#prefix + 1):gmatch("%S+") do
		table.insert(args, word)
	end
	local cmd = args[1] and args[1]:lower()
	local target = args[2]
	if not cmd or not target or not isAccountTargeted(target) then return end

	if cmd == "ping" then
		RemoteControl.SendWebhook("Pong", "Client is online and listening.", 6465668)

	elseif cmd == "status" then
		local s = HiveData.GetHiveSnapshot()
		RemoteControl.SendWebhook(
			"Account Status",
			string.format("Bees: **%d/%d**\nTreats: **%d**\nRoyal Jellies: **%d**\nBond Mult: **x%.2f**\nTween Speed: **%d**",
				#s.bees, s.unlockedSlots, s.treats, s.royalJellies, s.treatBondMult, Config.Tween.Speed),
			6465668
		)

	elseif cmd == "tween" then
		local loc = table.concat(args, " ", 3)
		if loc ~= "" then
			task.spawn(function()
				local ok = Teleport.To(loc)
				RemoteControl.SendWebhook("Tween -> " .. loc, ok and "Arrived." or "Failed or cancelled.", ok and 6465668 or 12083298)
			end)
		end

	elseif cmd == "speed" then
		local spd = tonumber(args[3])
		if spd then
			Config.Tween.Speed = math.clamp(spd, 15, 200)
			RemoteControl.SendWebhook("Tween Speed", "Set to **" .. Config.Tween.Speed .. "**")
		end

	elseif cmd == "feed" then
		local budget = tonumber(args[3])
		task.spawn(function()
			RemoteControl.SendWebhook("Hive Level Up", "Started even feeding...")
			HiveLevelUp.FeedAllEvenly(budget)
			RemoteControl.SendWebhook("Hive Level Up", "Finished feeding.", 6465668)
		end)

	elseif cmd == "builder" then
		local action = args[3] and args[3]:lower()
		if action == "start" then
			AutoHiveBuilder.Start()
			RemoteControl.SendWebhook("Auto Builder", "Started.")
		elseif action == "stop" then
			AutoHiveBuilder.Stop()
			RemoteControl.SendWebhook("Auto Builder", "Stopped.", 12083298)
		end

	elseif cmd == "amulet" then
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
		end
		RemoteControl.SendWebhook("Auto Amulet", string.format("Enabled=%s | DryRun=%s", tostring(Config.AutoAmulet.Enabled), tostring(Config.AutoAmulet.DryRun)))

	elseif cmd == "cancel" then
		Tween.Cancel()
		HiveLevelUp.Stop()
		AutoHiveBuilder.Stop()
		RemoteControl.SendWebhook("Stopped", "Cancelled active tasks.", 12083298)
	end
end

function RemoteControl.StartPolling()
	if RemoteControl.Polling or not httpRequest then return end
	local token = trim(Config.Remote.BotToken)
	local channel = trim(Config.Remote.ChannelId)
	if token == "" or channel == "" then
		warn("[RemoteControl] BotToken and ChannelId are required to poll Discord commands.")
		return
	end

	RemoteControl.Polling = true
	pollThread = task.spawn(function()
		local url = "https://discord.com/api/v10/channels/" .. channel .. "/messages?limit=5"
		local headers = { ["Authorization"] = "Bot " .. token }

		-- Initial fetch to mark current latest message (avoid executing old commands on start)
		local okInit, resInit = pcall(httpRequest, { Url = url, Method = "GET", Headers = headers })
		if okInit and resInit and resInit.StatusCode == 200 then
			local okD, msgs = pcall(HttpService.JSONDecode, HttpService, resInit.Body)
			if okD and type(msgs) == "table" and msgs[1] then
				lastMessageId = msgs[1].id
			end
		end

		while RemoteControl.Polling do
			local waitTime = math.max(3, tonumber(Config.Remote.PollInterval) or 5) + (math.random(0, 15) / 10)
			task.wait(waitTime)
			if not RemoteControl.Polling then break end

			local ok, res = pcall(httpRequest, { Url = url, Method = "GET", Headers = headers })
			if ok and res then
				if res.StatusCode == 429 then
					local okR, body = pcall(HttpService.JSONDecode, HttpService, res.Body)
					local retry = (okR and type(body) == "table" and tonumber(body.retry_after)) or 5
					task.wait(retry + 0.5)
				elseif res.StatusCode == 200 then
					local okD, msgs = pcall(HttpService.JSONDecode, HttpService, res.Body)
					if okD and type(msgs) == "table" and #msgs > 0 then
						local newestId = msgs[1].id
						if lastMessageId and newestId ~= lastMessageId then
							-- Execute in chronological order (oldest unseen -> newest)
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
end

return RemoteControl
