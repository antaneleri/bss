local Import = ...
local UI = Import("ui/Components.lua")

return {
	Title = "Hive Level Up",
	Build = function(ctx, page)
		local theme = UI.THEME
		local cfg = ctx.Config.AutoHiveBuilder
		cfg.EventGiftOrder = cfg.EventGiftOrder or {}

		-- 1. Even Treat Feeder
		UI.AddSection(page, "Even Treat Feeder")
		UI.AddSlider(ctx, page, "Feed Delay (x0.01s)", 5, 150,
			function() return math.floor((ctx.Config.HiveLevelUp.Delay or 0.35) * 100) end,
			function(v) ctx.Config.HiveLevelUp.Delay = v / 100 end
		)
		UI.AddButton(page, "Feed All Evenly (Start)", function()
			ctx.HiveLevelUp.FeedAllEvenly()
		end, theme.Success)
		UI.AddButton(page, "Stop Active Task", function()
			ctx.HiveLevelUp.Stop()
		end, theme.Danger)

		-- 2. Event Bee Star Treat Gifting Order
		UI.AddSection(page, "Event Gift Order (Star Treat)")
		UI.AddToggle(ctx, page, "Auto Star Treat (During Auto Builder)",
			function() return cfg.AutoUseStarTreat == true end,
			function(v) cfg.AutoUseStarTreat = v end
		)

		local allEventBees = {}
		for _, b in ipairs(ctx.HiveData.GetAllBees()) do
			if b.rarity == "Event" then
				table.insert(allEventBees, b.name)
			end
		end

		local function getOwnedState()
			local snap = ctx.HiveData.GetHiveSnapshot()
			local owned = {}
			for _, cell in ipairs(snap.bees) do
				owned[cell.beeType] = cell.gifted and "Gifted" or "In Hive"
			end
			return owned
		end

		local function getAvailableOptions(owned)
			local opts = {}
			for _, name in ipairs(allEventBees) do
				if owned[name] ~= "Gifted" then
					table.insert(opts, name)
				end
			end
			if #opts == 0 then
				table.insert(opts, "All Gifted")
			end
			return opts
		end

		local initOpts = getAvailableOptions(getOwnedState())
		local selectedEvent = initOpts[1]

		local eventDrop = UI.AddDropdown(page, "Event Bee", initOpts, selectedEvent, function(choice)
			selectedEvent = choice
		end)

		local refreshOrderList
		UI.AddButton(page, "+ Add Selected to Gift Order", function()
			local target = eventDrop.GetSelected()
			if not target or target == "" or target == "All Gifted" then return end

			local ownedNow = getOwnedState()
			if ownedNow[target] == "Gifted" then
				if refreshOrderList then refreshOrderList() end
				return
			end

			for _, name in ipairs(cfg.EventGiftOrder) do
				if name == target then
					return
				end
			end
			table.insert(cfg.EventGiftOrder, target)
			ctx.ConfigManager.ScheduleAutoSave()
			if refreshOrderList then refreshOrderList() end
		end, theme.Accent)

		local listCard = Instance.new("Frame")
		listCard.Size = UDim2.new(1, 0, 0, 0)
		listCard.AutomaticSize = Enum.AutomaticSize.Y
		listCard.LayoutOrder = UI.NextOrder(page)
		listCard.BackgroundColor3 = theme.Surface
		listCard.BorderSizePixel = 0
		listCard.Parent = page
		UI.AddCorner(listCard, 6)

		local listLayout = Instance.new("UIListLayout")
		listLayout.SortOrder = Enum.SortOrder.LayoutOrder
		listLayout.Padding = UDim.new(0, 4)
		listLayout.Parent = listCard

		local listPad = Instance.new("UIPadding")
		listPad.PaddingTop = UDim.new(0, 6)
		listPad.PaddingBottom = UDim.new(0, 6)
		listPad.PaddingLeft = UDim.new(0, 6)
		listPad.PaddingRight = UDim.new(0, 6)
		listPad.Parent = listCard

		refreshOrderList = function()
			local ownedState = getOwnedState()
			local opts = getAvailableOptions(ownedState)
			local keepChoice = opts[1]
			for _, opt in ipairs(opts) do
				if opt == selectedEvent then
					keepChoice = opt
					break
				end
			end
			eventDrop.SetOptions(opts, keepChoice)
			selectedEvent = eventDrop.GetSelected()

			for _, ch in ipairs(listCard:GetChildren()) do
				if ch:IsA("Frame") or ch:IsA("TextLabel") then
					ch:Destroy()
				end
			end

			if #cfg.EventGiftOrder == 0 then
				local emptyLbl = Instance.new("TextLabel")
				emptyLbl.Size = UDim2.new(1, 0, 0, 22)
				emptyLbl.BackgroundTransparency = 1
				emptyLbl.Text = "Order is empty. Select an Event bee above and click + Add."
				emptyLbl.Font = Enum.Font.Gotham
				emptyLbl.TextSize = 11
				emptyLbl.TextColor3 = theme.Muted
				emptyLbl.Parent = listCard
				return
			end

			for idx, beeName in ipairs(cfg.EventGiftOrder) do
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, 0, 0, 28)
				row.LayoutOrder = idx
				row.BackgroundColor3 = theme.Card
				row.BorderSizePixel = 0
				row.Parent = listCard
				UI.AddCorner(row, 5)

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -162, 1, 0)
				lbl.Position = UDim2.new(0, 8, 0, 0)
				lbl.BackgroundTransparency = 1
				lbl.Text = string.format("#%d  %s", idx, beeName)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 12
				lbl.TextColor3 = theme.Text
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Parent = row

				local statusText = ownedState[beeName] or "Not Owned"
				local statusColor = (statusText == "Gifted" and Color3.fromRGB(246, 214, 44))
					or (statusText == "In Hive" and theme.Success)
					or theme.Muted

				local tag = Instance.new("TextLabel")
				tag.Size = UDim2.fromOffset(74, 20)
				tag.Position = UDim2.new(1, -152, 0.5, -10)
				tag.BackgroundTransparency = 1
				tag.Text = "[" .. statusText .. "]"
				tag.Font = Enum.Font.GothamBold
				tag.TextSize = 10
				tag.TextColor3 = statusColor
				tag.TextXAlignment = Enum.TextXAlignment.Right
				tag.Parent = row

				local upBtn = Instance.new("TextButton")
				upBtn.Size = UDim2.fromOffset(22, 20)
				upBtn.Position = UDim2.new(1, -74, 0.5, -10)
				upBtn.BackgroundColor3 = theme.Input
				upBtn.BorderSizePixel = 0
				upBtn.Text = "^"
				upBtn.Font = Enum.Font.GothamBold
				upBtn.TextSize = 11
				upBtn.TextColor3 = theme.Text
				upBtn.Parent = row
				UI.AddCorner(upBtn, 4)
				upBtn.MouseButton1Click:Connect(function()
					if idx > 1 then
						cfg.EventGiftOrder[idx], cfg.EventGiftOrder[idx - 1] = cfg.EventGiftOrder[idx - 1], cfg.EventGiftOrder[idx]
						ctx.ConfigManager.ScheduleAutoSave()
						refreshOrderList()
					end
				end)

				local dnBtn = Instance.new("TextButton")
				dnBtn.Size = UDim2.fromOffset(22, 20)
				dnBtn.Position = UDim2.new(1, -50, 0.5, -10)
				dnBtn.BackgroundColor3 = theme.Input
				dnBtn.BorderSizePixel = 0
				dnBtn.Text = "v"
				dnBtn.Font = Enum.Font.GothamBold
				dnBtn.TextSize = 11
				dnBtn.TextColor3 = theme.Text
				dnBtn.Parent = row
				UI.AddCorner(dnBtn, 4)
				dnBtn.MouseButton1Click:Connect(function()
					if idx < #cfg.EventGiftOrder then
						cfg.EventGiftOrder[idx], cfg.EventGiftOrder[idx + 1] = cfg.EventGiftOrder[idx + 1], cfg.EventGiftOrder[idx]
						ctx.ConfigManager.ScheduleAutoSave()
						refreshOrderList()
					end
				end)

				local delBtn = Instance.new("TextButton")
				delBtn.Size = UDim2.fromOffset(22, 20)
				delBtn.Position = UDim2.new(1, -26, 0.5, -10)
				delBtn.BackgroundColor3 = theme.Danger
				delBtn.BorderSizePixel = 0
				delBtn.Text = "X"
				delBtn.Font = Enum.Font.GothamBold
				delBtn.TextSize = 10
				delBtn.TextColor3 = theme.Text
				delBtn.Parent = row
				UI.AddCorner(delBtn, 4)
				delBtn.MouseButton1Click:Connect(function()
					table.remove(cfg.EventGiftOrder, idx)
					ctx.ConfigManager.ScheduleAutoSave()
					refreshOrderList()
				end)
			end
		end

		refreshOrderList()
		UI.OnRefresh(refreshOrderList)
		ctx.State.TrackConnection(page:GetPropertyChangedSignal("Visible"):Connect(function()
			if page.Visible then
				refreshOrderList()
			end
		end))

		UI.AddButton(page, "Gift Event Bees (Start)", function()
			ctx.HiveLevelUp.GiftEventBees()
			refreshOrderList()
		end, theme.Success)

		UI.AddButton(page, "Clear Gift Order", function()
			table.clear(cfg.EventGiftOrder)
			ctx.ConfigManager.ScheduleAutoSave()
			refreshOrderList()
		end, theme.Danger)
	end,
}
