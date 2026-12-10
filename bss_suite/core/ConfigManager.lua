local HttpService = game:GetService("HttpService")
local Import = ...
local Config = Import("core/Config.lua")

local ConfigManager = {
	Folder = "bss_suite_configs",
	MetaFile = "bss_suite_configs/_meta.json",
	LegacyRemoteFile = "bss_suite_remote.json",
	ActiveProfile = "default",
	AutoloadProfile = "default",
	AutoSave = true,
}

local Defaults = nil
local saveTask = nil
local onApplyCallback = nil

local hasFS = typeof(writefile) == "function"
	and typeof(readfile) == "function"
	and typeof(isfile) == "function"

local function ensureFolder()
	if typeof(isfolder) == "function" and typeof(makefolder) == "function" then
		if not isfolder(ConfigManager.Folder) then
			pcall(makefolder, ConfigManager.Folder)
		end
	end
end

local function sanitizeName(name)
	local clean = tostring(name or ""):gsub("[^%w_%-%s]", ""):gsub("^%s*(.-)%s*$", "%1")
	return (clean ~= "" and clean ~= "_meta") and clean or "default"
end

local function deepCopyData(src)
	if type(src) ~= "table" then
		return (type(src) ~= "function") and src or nil
	end
	local copy = {}
	for k, v in pairs(src) do
		if type(v) ~= "function" and type(v) ~= "userdata" then
			copy[k] = deepCopyData(v)
		end
	end
	return copy
end

-- Dictionary keys that can be freely replaced instead of merged
local REPLACE_TABLES = {
	TargetBees = true,
	PlannedMilestones = true,
	NeverSkipRarities = true,
	NeverSkipBees = true,
	KeepGiftedDupes = true,
	SacrificePriority = true,
	EventGiftOrder = true,
	FeedQueue = true,
	Weights = true,
}

local function applyTableInPlace(target, source)
	if type(target) ~= "table" or type(source) ~= "table" then return end
	for k, v in pairs(source) do
		if type(v) == "table" and type(target[k]) == "table" then
			if REPLACE_TABLES[k] then
				table.clear(target[k])
				for dk, dv in pairs(v) do
					target[k][dk] = deepCopyData(dv)
				end
			else
				applyTableInPlace(target[k], v)
			end
		elseif type(v) ~= "function" then
			target[k] = v
		end
	end
end

local function saveMeta()
	if not hasFS then return end
	ensureFolder()
	pcall(writefile, ConfigManager.MetaFile, HttpService:JSONEncode({
		autoload = ConfigManager.AutoloadProfile,
		autoSave = ConfigManager.AutoSave,
	}))
end

local function loadMeta()
	if not hasFS or not isfile(ConfigManager.MetaFile) then return end
	local okR, raw = pcall(readfile, ConfigManager.MetaFile)
	if not okR then return end
	local okD, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if okD and type(data) == "table" then
		if type(data.autoload) == "string" and data.autoload ~= "" then
			ConfigManager.AutoloadProfile = sanitizeName(data.autoload)
		end
		if type(data.autoSave) == "boolean" then
			ConfigManager.AutoSave = data.autoSave
		end
	end
end

function ConfigManager.SetApplyCallback(fn)
	onApplyCallback = fn
end

function ConfigManager.ListProfiles()
	local profiles = {}
	local seen = {}
	if typeof(listfiles) == "function" then
		ensureFolder()
		local ok, files = pcall(listfiles, ConfigManager.Folder)
		if ok and type(files) == "table" then
			for _, path in ipairs(files) do
				local fileName = tostring(path):match("([^/\\]+)$")
				local cfgName = fileName and fileName:match("^(.+)%.json$")
				if cfgName and cfgName ~= "_meta" and not seen[cfgName] then
					seen[cfgName] = true
					table.insert(profiles, cfgName)
				end
			end
		end
	end
	if #profiles == 0 then
		table.insert(profiles, "default")
	end
	table.sort(profiles)
	return profiles
end

function ConfigManager.Save(name)
	if not hasFS then return false end
	ensureFolder()
	local profile = sanitizeName(name or ConfigManager.ActiveProfile)
	local path = ConfigManager.Folder .. "/" .. profile .. ".json"
	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, deepCopyData(Config))
	if not ok then
		warn("[ConfigManager] JSONEncode failed:", encoded)
		return false
	end
	local okW, writeErr = pcall(writefile, path, encoded)
	if okW then
		ConfigManager.ActiveProfile = profile
	else
		warn("[ConfigManager] writefile failed:", writeErr)
	end
	return okW
end

function ConfigManager.Load(name)
	if not hasFS then return false end
	ensureFolder()
	local profile = sanitizeName(name)
	local path = ConfigManager.Folder .. "/" .. profile .. ".json"
	if not isfile(path) then return false end

	local okR, raw = pcall(readfile, path)
	if not okR then return false end
	local okD, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not okD or type(data) ~= "table" then return false end

	if Defaults then
		applyTableInPlace(Config, deepCopyData(Defaults))
	end
	applyTableInPlace(Config, data)
	ConfigManager.ActiveProfile = profile

	if onApplyCallback then
		pcall(onApplyCallback)
	end
	return true
end

function ConfigManager.Delete(name)
	if typeof(delfile) ~= "function" or not hasFS then return false end
	local profile = sanitizeName(name)
	local path = ConfigManager.Folder .. "/" .. profile .. ".json"
	if not isfile(path) then return false end
	local ok = pcall(delfile, path)
	if ok and ConfigManager.AutoloadProfile == profile then
		ConfigManager.AutoloadProfile = "default"
		saveMeta()
	end
	return ok
end

function ConfigManager.SetAutoload(name)
	ConfigManager.AutoloadProfile = sanitizeName(name)
	saveMeta()
end

function ConfigManager.SetAutoSave(enabled)
	ConfigManager.AutoSave = enabled == true
	saveMeta()
end

function ConfigManager.ResetDefaults()
	if Defaults then
		applyTableInPlace(Config, deepCopyData(Defaults))
	end
	if onApplyCallback then
		pcall(onApplyCallback)
	end
	ConfigManager.ScheduleAutoSave()
end

function ConfigManager.Flush()
	if saveTask then
		pcall(task.cancel, saveTask)
		saveTask = nil
	end
	if ConfigManager.AutoSave and hasFS then
		return ConfigManager.Save(ConfigManager.ActiveProfile)
	end
	return false
end

function ConfigManager.ScheduleAutoSave()
	if not ConfigManager.AutoSave or not hasFS then return end
	if saveTask then
		pcall(task.cancel, saveTask)
	end
	saveTask = task.delay(0.05, function()
		saveTask = nil
		ConfigManager.Save(ConfigManager.ActiveProfile)
	end)
end

function ConfigManager.Init()
	Defaults = deepCopyData(Config)
	if not hasFS then return end
	ensureFolder()
	loadMeta()

	local target = ConfigManager.AutoloadProfile
	local targetPath = ConfigManager.Folder .. "/" .. target .. ".json"

	-- Migrate legacy bss_suite_remote.json on first run if present
	if not isfile(targetPath) and isfile(ConfigManager.LegacyRemoteFile) then
		local okR, raw = pcall(readfile, ConfigManager.LegacyRemoteFile)
		local okD, leg = okR and pcall(HttpService.JSONDecode, HttpService, raw)
		if okD and type(leg) == "table" then
			for _, k in ipairs({
				"WebhookUrl", "BotToken", "ChannelId", "AllowedUserIds",
				"AccountAlias", "AddedAccounts", "OnlyAddedAccounts", "AutoConnect",
			}) do
				if leg[k] ~= nil then Config.Remote[k] = leg[k] end
			end
			if type(leg.TweenSpeed) == "number" then
				Config.Tween.Speed = leg.TweenSpeed
			end
			ConfigManager.Save(target)
			saveMeta()
			return
		end
	end

	if not ConfigManager.Load(target) then
		ConfigManager.Save("default")
		saveMeta()
	end
end

return ConfigManager
