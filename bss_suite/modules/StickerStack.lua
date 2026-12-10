local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Import = ...
local State = Import("core/State.lua")
local Tween = Import("core/Tween.lua")
local Teleport = Import("modules/Teleport.lua")

local StickerTypes = require(ReplicatedStorage.Stickers.StickerTypes)
local StackActivateEvent = ReplicatedStorage.Events:WaitForChild("StickerStackActivate")

local StickerStack = {}

function StickerStack.GetStackedSet()
	local stats = State.GetStats()
	local set = {}
	for _, id in pairs(stats.Stickers and stats.Stickers.Stack and stats.Stickers.Stack.IDs or {}) do
		set[id] = true
	end
	return set
end

function StickerStack.DonateRawEntry(rawEntry)
	if type(rawEntry) ~= "table" or #rawEntry < 4 then return false end
	Tween.AcquireAtlasLock("StickerStack")
	if not Teleport.To("Sticker Stack") then
		Tween.ReleaseAtlasLock("StickerStack")
		return false
	end
	StackActivateEvent:FireServer(rawEntry)
	Tween.ReleaseAtlasLock("StickerStack")
	return true
end

function StickerStack.GetTypeInfo(id)
	local ok, def = pcall(StickerTypes.GetByID, id)
	return (ok and type(def) == "table") and def or nil
end

return StickerStack
