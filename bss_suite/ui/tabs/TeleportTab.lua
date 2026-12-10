local Import = ...
local UI = Import("ui/Components.lua")

return {
	Title = "Teleport",
	Build = function(ctx, page)
		local selectedLoc = ctx.Teleport.OrderedKeys[1] or "Own Hive"
		UI.AddSection(page, "Tween Settings")
		UI.AddSlider(ctx, page, "Tween Speed", 15, 200,
			function() return ctx.Config.Tween.Speed end,
			function(v) ctx.Config.Tween.Speed = v end
		)
		UI.AddToggle(ctx, page, "Auto-Stop Atlas on Move",
			function() return ctx.Config.Tween.StopAtlas ~= false end,
			function(v)
				ctx.Config.Tween.StopAtlas = v
				ctx.Tween.SyncAtlasState()
			end
		)
		UI.AddToggle(ctx, page, "Disable Atlas",
			function() return ctx.Config.Tween.DisableAtlas == true end,
			function(v)
				ctx.Tween.SetAtlasDisabled(v)
			end
		)
		UI.AddSection(page, "Locations")
		UI.AddDropdown(page, "Destination", ctx.Teleport.OrderedKeys, selectedLoc, function(choice)
			selectedLoc = choice
		end)
		UI.AddButton(page, "Tween to Selected", function()
			ctx.Teleport.To(selectedLoc)
		end, UI.THEME.Success)
		UI.AddButton(page, "Cancel Active Tween", function()
			ctx.Tween.Cancel()
		end, UI.THEME.Danger)
	end,
}
