local Import = ...
local UI = Import("ui/Components.lua")

return {
	Title = "Configs",
	Build = function(ctx, page)
		local cm = ctx.ConfigManager
		local profileNameDraft = cm.ActiveProfile
		local _, refreshNameBox = UI.AddInput(ctx, page, "Config Name", "default",
			function() return profileNameDraft end,
			function(t) profileNameDraft = t end,
			true
		)

		UI.AddSection(page, "Saved Profiles")
		local profilesDrop = UI.AddDropdown(page, "Selected", cm.ListProfiles(), cm.ActiveProfile, function(choice)
			profileNameDraft = choice
			refreshNameBox()
		end)

		UI.AddButton(page, "Save Config", function()
			if cm.Save(profileNameDraft) then
				profilesDrop.SetOptions(cm.ListProfiles(), cm.ActiveProfile)
				refreshNameBox()
				print("[Configs] Saved profile:", cm.ActiveProfile)
			end
		end, UI.THEME.Success)

		UI.AddButton(page, "Load Selected", function()
			local target = profilesDrop.GetSelected()
			if cm.Load(target) then
				profileNameDraft = cm.ActiveProfile
				UI.RefreshAll()
				profilesDrop.SetOptions(cm.ListProfiles(), cm.ActiveProfile)
				print("[Configs] Loaded profile:", cm.ActiveProfile)
			end
		end)

		UI.AddButton(page, "Set Selected as Autoload", function()
			local target = profilesDrop.GetSelected()
			cm.SetAutoload(target)
			print("[Configs] Autoload set to:", cm.AutoloadProfile)
		end)

		UI.AddButton(page, "Delete Selected", function()
			local target = profilesDrop.GetSelected()
			if cm.Delete(target) then
				profilesDrop.SetOptions(cm.ListProfiles(), cm.ActiveProfile)
				print("[Configs] Deleted profile:", target)
			end
		end, UI.THEME.Danger)

		UI.AddSection(page, "Settings")
		UI.AddToggle(ctx, page, "Show Status HUD",
			function() return ctx.Config.UI and ctx.Config.UI.ShowStatus ~= false end,
			function(v)
				ctx.Config.UI = ctx.Config.UI or {}
				ctx.Config.UI.ShowStatus = v
				UI.RefreshAll()
			end
		)
		UI.AddToggle(ctx, page, "Auto-Save Changes",
			function() return cm.AutoSave end,
			function(v) cm.SetAutoSave(v) end
		)
		UI.AddToggle(ctx, page, "Auto-Stop Atlas on Move",
			function() return ctx.Config.Tween and ctx.Config.Tween.StopAtlas ~= false end,
			function(v)
				ctx.Config.Tween = ctx.Config.Tween or {}
				ctx.Config.Tween.StopAtlas = v
			end
		)
		UI.AddButton(page, "Stop Atlas Now", function()
			ctx.Tween.StopAtlas(true)
		end)
		UI.AddButton(page, "Reset All to Defaults", function()
			cm.ResetDefaults()
			UI.RefreshAll()
			print("[Configs] Reset to defaults.")
		end, UI.THEME.Danger)
	end,
}
