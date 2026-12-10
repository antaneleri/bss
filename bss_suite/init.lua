-- Entry point for GitHub loadstring execution
local BASE_URL = "https://raw.githubusercontent.com/antaneleri/bss/main/bss_suite/"

local ModuleCache = {}

local function Import(path)
	if ModuleCache[path] ~= nil then
		return ModuleCache[path]
	end

	local url = BASE_URL .. path
	local okFetch, source = pcall(game.HttpGet, game, url)
	if not okFetch or type(source) ~= "string" or source == "" then
		error("[BSS Suite] Failed to fetch module: " .. url)
	end

	local fn, compileErr = loadstring(source, "@" .. path)
	if not fn then
		error("[BSS Suite] Syntax error in " .. path .. ": " .. tostring(compileErr))
	end

	local okRun, result = pcall(fn, Import)
	if not okRun then
		error("[BSS Suite] Runtime error in " .. path .. ": " .. tostring(result))
	end

	ModuleCache[path] = result
	return result
end

-- Prevent duplicate instances on re-execute
if getgenv().BSS_Suite and type(getgenv().BSS_Suite.Unload) == "function" then
	pcall(getgenv().BSS_Suite.Unload)
end

local Config          = Import("core/Config.lua")
local State           = Import("core/State.lua")
local ConfigManager   = Import("core/ConfigManager.lua")
local Tween           = Import("core/Tween.lua")
local Teleport        = Import("modules/Teleport.lua")
local HiveData        = Import("modules/HiveData.lua")
local HiveLevelUp     = Import("modules/HiveLevelUp.lua")
local AutoHiveBuilder = Import("modules/AutoHiveBuilder.lua")
local StickerStack    = Import("modules/StickerStack.lua")
local Shops           = Import("modules/Shops.lua")
local AutoAmulet      = Import("modules/AutoAmulet.lua")
local RemoteControl   = Import("modules/RemoteControl.lua")
local WebBridge       = Import("modules/WebBridge.lua")
local Interface       = Import("ui/Interface.lua")
local HiveBuilderWindow = Import("ui/HiveBuilderWindow.lua")

local Context = {
	Config          = Config,
	State           = State,
	ConfigManager   = ConfigManager,
	Tween           = Tween,
	Teleport        = Teleport,
	HiveData        = HiveData,
	HiveLevelUp     = HiveLevelUp,
	AutoHiveBuilder = AutoHiveBuilder,
	StickerStack    = StickerStack,
	Shops           = Shops,
	AutoAmulet      = AutoAmulet,
	RemoteControl   = RemoteControl,
	WebBridge       = WebBridge,
	HiveBuilderWindow = HiveBuilderWindow,
}

function Context.Unload()
	pcall(ConfigManager.Flush)
	Tween.Cancel()
	AutoAmulet.Stop()
	WebBridge.Stop()
	AutoHiveBuilder.Stop()
	HiveLevelUp.Stop()
	Shops.Stop()
	Tween.ResetAtlasLocks()
	State.Cleanup()
	HiveBuilderWindow.Destroy()
	Interface.Destroy()
	getgenv().BSS_Suite = nil
end

getgenv().BSS_Suite = Context

local function applyRuntimeState()
	Tween.SyncAtlasState()
	if Config.AutoAmulet.Enabled then
		AutoAmulet.Start()
	else
		AutoAmulet.Stop()
	end
	if Config.WebDashboard and Config.WebDashboard.Enabled then
		WebBridge.Start()
	else
		WebBridge.Stop()
	end
end

Context.ApplyRuntimeState = applyRuntimeState
ConfigManager.SetApplyCallback(applyRuntimeState)
ConfigManager.Init()
applyRuntimeState()
Interface.Build(Context)
