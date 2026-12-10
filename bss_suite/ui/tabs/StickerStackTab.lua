local Import = ...
local UI = Import("ui/Components.lua")

return {
	Title = "Sticker Stack",
	Build = function(ctx, page)
		UI.AddSection(page, "Sticker Stack Tools")
		UI.AddButton(page, "Print Stacked Count (F9)", function()
			local c = 0
			for _ in pairs(ctx.StickerStack.GetStackedSet()) do c = c + 1 end
			print("[StickerStack] Total stacked:", c)
		end)
		UI.AddButton(page, "Tween -> Sticker Stack", function()
			ctx.Teleport.To("Sticker Stack")
		end)
	end,
}
