local Import = ...
local UI = Import("ui/Components.lua")

return {
	Title = "Webhook",
	Build = function(ctx, page)
		local theme = UI.THEME
		local rCfg = ctx.Config.Remote

		-- Live Bot Connection Status Card
		local botStatusLbl = Instance.new("TextLabel")
		botStatusLbl.Size = UDim2.new(1, 0, 0, 26)
		botStatusLbl.LayoutOrder = UI.NextOrder(page)
		botStatusLbl.BackgroundColor3 = theme.Input
		botStatusLbl.BorderSizePixel = 0
		botStatusLbl.Text = "Bot Status: " .. tostring(ctx.RemoteControl.StatusText or "Disconnected")
		botStatusLbl.Font = Enum.Font.GothamMedium
		botStatusLbl.TextSize = 11
		botStatusLbl.TextColor3 = ctx.RemoteControl.Polling and theme.Success or theme.Muted
		botStatusLbl.Parent = page
		UI.AddCorner(botStatusLbl, 6)

		ctx.RemoteControl.OnStatusChanged = function(text)
			if botStatusLbl and botStatusLbl.Parent then
				botStatusLbl.Text = "Bot Status: " .. tostring(text)
				botStatusLbl.TextColor3 = ctx.RemoteControl.Polling and theme.Success or theme.Muted
			end
		end

		UI.AddSection(page, "Discord Webhook & Bot Remote")
		UI.AddInput(ctx, page, "Webhook URL", "https://discord.com/api/webhooks/...",
			function() return rCfg.WebhookUrl end,
			function(t) rCfg.WebhookUrl = t end
		)
		UI.AddInput(ctx, page, "Discord Bot Token (for commands)", "Bot token...",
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
		UI.AddInput(ctx, page, "Command Prefix", "!",
			function() return rCfg.CommandPrefix or "!" end,
			function(t) rCfg.CommandPrefix = (t ~= "" and t or "!") end
		)
		UI.AddSlider(ctx, page, "Poll Interval (sec)", 3, 30,
			function() return rCfg.PollInterval or 5 end,
			function(v) rCfg.PollInterval = v end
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

		local btnRow = Instance.new("Frame")
		btnRow.Size = UDim2.new(1, 0, 0, 34)
		btnRow.LayoutOrder = UI.NextOrder(page)
		btnRow.BackgroundTransparency = 1
		btnRow.Parent = page

		local testBtn = Instance.new("TextButton")
		testBtn.Size = UDim2.new(0.5, -4, 1, 0)
		testBtn.BackgroundColor3 = theme.Card
		testBtn.BorderSizePixel = 0
		testBtn.Text = "Test Webhook"
		testBtn.Font = Enum.Font.GothamMedium
		testBtn.TextSize = 12
		testBtn.TextColor3 = theme.Text
		testBtn.Parent = btnRow
		UI.AddCorner(testBtn, 6)
		testBtn.MouseButton1Click:Connect(function()
			task.spawn(function()
				ctx.RemoteControl.SendWebhook("Webhook Test", "Connected from **" .. ctx.State.LocalPlayer.Name .. "**", 6465668)
			end)
		end)

		local helpBtn = Instance.new("TextButton")
		helpBtn.Size = UDim2.new(0.5, -4, 1, 0)
		helpBtn.Position = UDim2.new(0.5, 4, 0, 0)
		helpBtn.BackgroundColor3 = theme.Accent
		helpBtn.BorderSizePixel = 0
		helpBtn.Text = "Send !help Menu"
		helpBtn.Font = Enum.Font.GothamBold
		helpBtn.TextSize = 12
		helpBtn.TextColor3 = theme.Bg
		helpBtn.Parent = btnRow
		UI.AddCorner(helpBtn, 6)
		helpBtn.MouseButton1Click:Connect(function()
			task.spawn(function()
				ctx.RemoteControl.SendHelpEmbed("")
			end)
		end)

		-- Organized Command Reference Card
		UI.AddSection(page, "Command Reference")

		local refCard = Instance.new("Frame")
		refCard.Size = UDim2.new(1, 0, 0, 0)
		refCard.AutomaticSize = Enum.AutomaticSize.Y
		refCard.LayoutOrder = UI.NextOrder(page)
		refCard.BackgroundColor3 = theme.Surface
		refCard.BorderSizePixel = 0
		refCard.Parent = page
		UI.AddCorner(refCard, 6)

		local refLayout = Instance.new("UIListLayout")
		refLayout.SortOrder = Enum.SortOrder.LayoutOrder
		refLayout.Padding = UDim.new(0, 4)
		refLayout.Parent = refCard

		local refPad = Instance.new("UIPadding")
		refPad.PaddingTop, refPad.PaddingBottom, refPad.PaddingLeft, refPad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8)
		refPad.Parent = refCard

		local function renderReference()
			for _, ch in ipairs(refCard:GetChildren()) do
				if ch:IsA("TextLabel") or ch:IsA("Frame") then ch:Destroy() end
			end
			local prefix = rCfg.CommandPrefix or "!"
			local categories, groups = ctx.RemoteControl.GetCommandGroups()
			local order = 0
			for _, cat in ipairs(categories) do
				local list = groups[cat]
				if list and #list > 0 then
					order = order + 1
					local catLbl = Instance.new("TextLabel")
					catLbl.Size = UDim2.new(1, 0, 0, 16)
					catLbl.LayoutOrder = order
					catLbl.BackgroundTransparency = 1
					catLbl.Text = cat
					catLbl.Font = Enum.Font.GothamBold
					catLbl.TextSize = 11
					catLbl.TextColor3 = theme.Accent
					catLbl.TextXAlignment = Enum.TextXAlignment.Left
					catLbl.Parent = refCard

					for _, def in ipairs(list) do
						order = order + 1
						local rowLbl = Instance.new("TextLabel")
						rowLbl.Size = UDim2.new(1, 0, 0, 0)
						rowLbl.AutomaticSize = Enum.AutomaticSize.Y
						rowLbl.LayoutOrder = order
						rowLbl.BackgroundTransparency = 1
						rowLbl.Text = string.format("%s  •  %s", def.usage:gsub("!", prefix), def.short or def.desc)
						rowLbl.TextWrapped = true
						rowLbl.Font = Enum.Font.Gotham
						rowLbl.TextSize = 10
						rowLbl.TextColor3 = theme.Text
						rowLbl.TextXAlignment = Enum.TextXAlignment.Left
						rowLbl.Parent = refCard
					end
				end
			end
		end

		renderReference()
		UI.OnRefresh(renderReference)
	end,
}
