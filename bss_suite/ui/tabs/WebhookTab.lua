local Import = ...
local UI = Import("ui/Components.lua")

return {
	Title = "Dashboard",
	Build = function(ctx, page)
		local theme = UI.THEME
		local wCfg = ctx.Config.WebDashboard
		local rCfg = ctx.Config.Remote

		local statusLbl = Instance.new("TextLabel")
		statusLbl.Size = UDim2.new(1, 0, 0, 26)
		statusLbl.LayoutOrder = UI.NextOrder(page)
		statusLbl.BackgroundColor3 = theme.Input
		statusLbl.BorderSizePixel = 0
		statusLbl.Text = "Dashboard: " .. tostring(ctx.WebBridge.StatusText or "Disconnected")
		statusLbl.Font = Enum.Font.GothamMedium
		statusLbl.TextSize = 11
		statusLbl.TextColor3 = ctx.WebBridge.Running and theme.Success or theme.Muted
		statusLbl.Parent = page
		UI.AddCorner(statusLbl, 6)

		ctx.WebBridge.OnStatusChanged = function(text)
			if statusLbl and statusLbl.Parent then
				statusLbl.Text = "Dashboard: " .. tostring(text)
				statusLbl.TextColor3 = ctx.WebBridge.Running and theme.Success or theme.Muted
			end
		end

		UI.AddSection(page, "Web Control Dashboard (Node.js)")
		UI.AddToggle(ctx, page, "Enable Web Dashboard Sync",
			function() return wCfg.Enabled == true end,
			function(v)
				wCfg.Enabled = v
				if v then ctx.WebBridge.Start() else ctx.WebBridge.Stop() end
			end
		)
		UI.AddInput(ctx, page, "Dashboard Server URL", "http://127.0.0.1:3000",
			function() return wCfg.ServerUrl end,
			function(t) wCfg.ServerUrl = t end
		)
		UI.AddInput(ctx, page, "Auth Token (if set in config.json)", "Optional...",
			function() return wCfg.AuthToken end,
			function(t) wCfg.AuthToken = t end
		)
		UI.AddSlider(ctx, page, "Sync Interval (sec)", 1, 10,
			function() return wCfg.SyncInterval or 2 end,
			function(v) wCfg.SyncInterval = v end
		)

		UI.AddSection(page, "Account & Discord Alerts (No Commands)")
		UI.AddInput(ctx, page, "Account Alias (shown on site & alerts)", "e.g. main, alt1",
			function() return rCfg.AccountAlias end,
			function(t) rCfg.AccountAlias = t end
		)
		UI.AddInput(ctx, page, "Fallback Discord Webhook URL (if server offline)", "https://discord.com/api/webhooks/...",
			function() return rCfg.WebhookUrl end,
			function(t) rCfg.WebhookUrl = t end
		)
		UI.AddButton(page, "Send Test Alert", function()
			ctx.WebBridge.SendAlert("success", "Test Alert", "Connected from " .. ctx.State.LocalPlayer.Name)
		end)
	end,
}
