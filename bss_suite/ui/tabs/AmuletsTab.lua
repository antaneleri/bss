local Import = ...
local UI = Import("ui/Components.lua")

return {
	Title = "Amulets",
	Build = function(ctx, page)
		UI.AddSection(page, "Background Evaluator")
		UI.AddToggle(ctx, page, "Enable Auto Amulet Watcher",
			function() return ctx.Config.AutoAmulet.Enabled end,
			function(v)
				ctx.Config.AutoAmulet.Enabled = v
				if v then ctx.AutoAmulet.Start() else ctx.AutoAmulet.Stop() end
			end
		)
		UI.AddToggle(ctx, page, "Dry Run (Log Only)",
			function() return ctx.Config.AutoAmulet.DryRun end,
			function(v) ctx.Config.AutoAmulet.DryRun = v end
		)
	end,
}
