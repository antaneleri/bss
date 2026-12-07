local Import = ...
local UI = Import("ui/Components.lua")

return {
	Title = "Hive Level Up",
	Build = function(ctx, page)
		UI.AddSection(page, "Even Treat Feeder")
		UI.AddSlider(ctx, page, "Feed Delay (x0.01s)", 5, 150,
			function() return math.floor((ctx.Config.HiveLevelUp.Delay or 0.35) * 100) end,
			function(v) ctx.Config.HiveLevelUp.Delay = v / 100 end
		)
		UI.AddButton(page, "Feed All Evenly (Start)", function()
			ctx.HiveLevelUp.FeedAllEvenly()
		end, UI.THEME.Success)
		UI.AddButton(page, "Stop Feeding", function()
			ctx.HiveLevelUp.Stop()
		end, UI.THEME.Danger)
	end,
}
