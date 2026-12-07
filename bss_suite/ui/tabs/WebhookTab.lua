local Import = ...
local UI = Import("ui/Components.lua")

return {
	Title = "Webhook",
	Build = function(ctx, page)
		local rCfg = ctx.Config.Remote
		UI.AddSection(page, "Discord Webhook & Bot Remote")
		UI.AddInput(ctx, page, "Webhook URL", "https://discord.com/api/webhooks/...",
			function() return rCfg.WebhookUrl end,
			function(t) rCfg.WebhookUrl = t end
		)
		UI.AddInput(ctx, page, "Discord Bot Token (for !commands)", "Bot token...",
			function() return rCfg.BotToken end,
			function(t) rCfg.BotToken = t end
		)
		UI.AddInput(ctx, page, "Discord Channel ID", "123456789012345678",
			function() return rCfg.ChannelId end,
			function(t) rCfg.ChannelId = t end
		)
		UI.AddInput(ctx, page, "Allowed Discord User IDs (comma-sep)", "Your Discord User ID...",
			function() return rCfg.AllowedUserIds end,
			function(t) rCfg.AllowedUserIds = t end
		)
		UI.AddSection(page, "Multi-Account Management")
		UI.AddInput(ctx, page, "This Account Alias (optional)", "e.g. main, alt1",
			function() return rCfg.AccountAlias end,
			function(t) rCfg.AccountAlias = t end
		)
		UI.AddInput(ctx, page, "Managed Accounts List (comma-sep)", "main, alt1, Nickname2",
			function() return rCfg.AddedAccounts end,
			function(t) rCfg.AddedAccounts = t end
		)
		UI.AddToggle(ctx, page, "Only Respond If In Managed List",
			function() return rCfg.OnlyAddedAccounts end,
			function(v) rCfg.OnlyAddedAccounts = v end
		)
		UI.AddToggle(ctx, page, "Enable Discord Commands Polling",
			function() return rCfg.AutoConnect end,
			function(v)
				rCfg.AutoConnect = v
				if v then ctx.RemoteControl.StartPolling() else ctx.RemoteControl.StopPolling() end
			end
		)
		UI.AddButton(page, "Test Webhook", function()
			ctx.RemoteControl.SendWebhook("Webhook Test", "Connected from **" .. ctx.State.LocalPlayer.Name .. "**")
		end)
	end,
}
