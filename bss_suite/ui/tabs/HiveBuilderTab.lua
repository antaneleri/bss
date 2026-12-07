local Import = ...
local UI = Import("ui/Components.lua")

return {
	Title = "Hive Builder",
	Build = function(ctx, page)
		UI.AddSection(page, "Interactive Builder")
		UI.AddButton(page, "Open Hive Builder Studio", function()
			ctx.HiveBuilderWindow.Open(ctx)
		end, UI.THEME.Accent)
		UI.AddButton(page, "Start Auto Builder", function()
			ctx.AutoHiveBuilder.Start()
		end, UI.THEME.Success)
		UI.AddButton(page, "Stop Auto Builder", function()
			ctx.AutoHiveBuilder.Stop()
		end, UI.THEME.Danger)
	end,
}
