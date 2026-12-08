local Import = ...
local UI = Import("ui/Components.lua")

local FOOD_ITEMS = {
	"Treat",
	"FavoriteFruit",
	"Strawberry",
	"Blueberry",
	"Pineapple",
	"SunflowerSeed",
	"MoonCharm",
	"GingerbreadBear",
	"AgedGingerbreadBear",
	"Neonberry",
	"Bitterberry",
}

local FEED_MODES = {
	"Evenly",
	"FixedAmount",
	"NextLevel",
	"TargetLevel",
	"UntilGifted",
}

return {
	Title = "Feed",
	Build = function(ctx, page)
		local theme = UI.THEME
		local feedCfg = ctx.Config.HiveLevelUp
		local builderCfg = ctx.Config.AutoHiveBuilder
		feedCfg.FeedQueue = feedCfg.FeedQueue or {}
		builderCfg.EventGiftOrder = builderCfg.EventGiftOrder or {}

		local allBees = ctx.HiveData.GetAllBees()
		local mutaDefs = ctx.HiveData.GetMutationDefs()
		local mutaByLabel, mutaByKey = {}, {}
		local mutaLabels = { "Any" }
		for _, m in ipairs(mutaDefs) do
			table.insert(mutaLabels, m.label)
			mutaByLabel[m.label] = m
			mutaByKey[m.key] = m
		end

		-- Live Status Bar
		local statusCard = Instance.new("TextLabel")
		statusCard.Size = UDim2.new(1, 0, 0, 26)
		statusCard.LayoutOrder = UI.NextOrder(page)
		statusCard.BackgroundColor3 = theme.Input
		statusCard.BorderSizePixel = 0
		statusCard.Text = "Status: " .. tostring(ctx.HiveLevelUp.Status or "Idle")
		statusCard.Font = Enum.Font.GothamMedium
		statusCard.TextSize = 11
		statusCard.TextColor3 = theme.Accent
		statusCard.Parent = page
		UI.AddCorner(statusCard, 6)

		ctx.HiveLevelUp.OnStatusChanged = function(msg)
			if statusCard and statusCard.Parent then
				statusCard.Text = "Status: " .. tostring(msg)
			end
		end

		-- ========================
		-- 1. FEED SETTINGS
		-- ========================
		UI.AddSection(page, "Feed Settings")

		local modeDrop
		local refreshModeParamRow

		local foodDrop = UI.AddDropdown(page, "Food", FOOD_ITEMS, feedCfg.FeedItem or "Treat", function(choice)
			feedCfg.FeedItem = choice
			if choice == "FavoriteFruit" and feedCfg.FeedMode == "Evenly" then
				feedCfg.FeedMode = "UntilGifted"
				modeDrop.SetOptions(FEED_MODES, "UntilGifted")
			elseif choice ~= "FavoriteFruit" and feedCfg.FeedMode == "UntilGifted" then
				feedCfg.FeedMode = "FixedAmount"
				modeDrop.SetOptions(FEED_MODES, "FixedAmount")
			end
			if refreshModeParamRow then refreshModeParamRow() end
			ctx.ConfigManager.ScheduleAutoSave()
		end)

		modeDrop = UI.AddDropdown(page, "Mode", FEED_MODES, feedCfg.FeedMode or "Evenly", function(choice)
			feedCfg.FeedMode = choice
			if choice == "UntilGifted" then
				feedCfg.FeedItem = "FavoriteFruit"
				foodDrop.SetOptions(FOOD_ITEMS, "FavoriteFruit")
			elseif choice == "Evenly" and feedCfg.FeedItem == "FavoriteFruit" then
				feedCfg.FeedItem = "Treat"
				foodDrop.SetOptions(FOOD_ITEMS, "Treat")
			end
			if refreshModeParamRow then refreshModeParamRow() end
			ctx.ConfigManager.ScheduleAutoSave()
		end)

		-- Context-sensitive amount / level box
		local paramCard = Instance.new("Frame")
		paramCard.Size = UDim2.new(1, 0, 0, 34)
		paramCard.LayoutOrder = UI.NextOrder(page)
		paramCard.BackgroundColor3 = theme.Card
		paramCard.BorderSizePixel = 0
		paramCard.Parent = page
		UI.AddCorner(paramCard, 6)

		local paramLbl = Instance.new("TextLabel")
		paramLbl.Size = UDim2.new(0.6, -12, 1, 0)
		paramLbl.Position = UDim2.new(0, 12, 0, 0)
		paramLbl.BackgroundTransparency = 1
		paramLbl.Font = Enum.Font.GothamMedium
		paramLbl.TextSize = 12
		paramLbl.TextColor3 = theme.Text
		paramLbl.TextXAlignment = Enum.TextXAlignment.Left
		paramLbl.Parent = paramCard

		local paramBox = Instance.new("TextBox")
		paramBox.Size = UDim2.new(0.4, -12, 0, 24)
		paramBox.Position = UDim2.new(0.6, 0, 0.5, -12)
		paramBox.BackgroundColor3 = theme.Input
		paramBox.BorderSizePixel = 0
		paramBox.ClearTextOnFocus = false
		paramBox.Font = Enum.Font.GothamBold
		paramBox.TextSize = 12
		paramBox.TextColor3 = theme.Text
		paramBox.Parent = paramCard
		UI.AddCorner(paramBox, 4)

		local suppressParam = false
		refreshModeParamRow = function()
			local m = feedCfg.FeedMode or "Evenly"
			suppressParam = true
			if m == "FixedAmount" then
				paramCard.Visible = true
				paramLbl.Text = "Amount per Bee"
				paramBox.Text = tostring(feedCfg.FixedAmount or 100)
			elseif m == "TargetLevel" then
				paramCard.Visible = true
				paramLbl.Text = "Target Level (2 - 25)"
				paramBox.Text = tostring(feedCfg.TargetLevel or 15)
			elseif m == "UntilGifted" then
				paramCard.Visible = true
				paramLbl.Text = "Favorite Fruits per Click"
				paramBox.Text = tostring(feedCfg.FruitBatch or 100)
			else
				paramCard.Visible = false
			end
			suppressParam = false
		end
		refreshModeParamRow()

		paramBox:GetPropertyChangedSignal("Text"):Connect(function()
			if suppressParam then return end
			local num = tonumber(paramBox.Text)
			if not num then return end
			local m = feedCfg.FeedMode or "Evenly"
			if m == "FixedAmount" then
				feedCfg.FixedAmount = math.max(1, math.floor(num))
			elseif m == "TargetLevel" then
				feedCfg.TargetLevel = math.clamp(math.floor(num), 2, 25)
			elseif m == "UntilGifted" then
				feedCfg.FruitBatch = math.max(1, math.floor(num))
			end
			ctx.ConfigManager.ScheduleAutoSave()
		end)

		UI.AddInput(ctx, page, "Reserve Amount (keep in inventory)", "0",
			function() return tostring(feedCfg.ReserveTreats or 0) end,
			function(t) feedCfg.ReserveTreats = math.max(0, math.floor(tonumber(t) or 0)) end
		)

		UI.AddSlider(ctx, page, "Feed Delay (x0.01s)", 5, 150,
			function() return math.floor((feedCfg.Delay or 0.45) * 100) end,
			function(v) feedCfg.Delay = v / 100 end
		)

		local feedBtnRow = Instance.new("Frame")
		feedBtnRow.Size = UDim2.new(1, 0, 0, 34)
		feedBtnRow.LayoutOrder = UI.NextOrder(page)
		feedBtnRow.BackgroundTransparency = 1
		feedBtnRow.Parent = page

		local startFeedBtn = Instance.new("TextButton")
		startFeedBtn.Size = UDim2.new(0.5, -4, 1, 0)
		startFeedBtn.BackgroundColor3 = theme.Success
		startFeedBtn.BorderSizePixel = 0
		startFeedBtn.Text = "Start Feed"
		startFeedBtn.Font = Enum.Font.GothamBold
		startFeedBtn.TextSize = 13
		startFeedBtn.TextColor3 = theme.Text
		startFeedBtn.Parent = feedBtnRow
		UI.AddCorner(startFeedBtn, 6)
		startFeedBtn.MouseButton1Click:Connect(function()
			task.spawn(function()
				ctx.HiveLevelUp.RunFeed()
			end)
		end)

		local stopFeedBtn = Instance.new("TextButton")
		stopFeedBtn.Size = UDim2.new(0.5, -4, 1, 0)
		stopFeedBtn.Position = UDim2.new(0.5, 4, 0, 0)
		stopFeedBtn.BackgroundColor3 = theme.Danger
		stopFeedBtn.BorderSizePixel = 0
		stopFeedBtn.Text = "Stop"
		stopFeedBtn.Font = Enum.Font.GothamBold
		stopFeedBtn.TextSize = 13
		stopFeedBtn.TextColor3 = theme.Text
		stopFeedBtn.Parent = feedBtnRow
		UI.AddCorner(stopFeedBtn, 6)
		stopFeedBtn.MouseButton1Click:Connect(function()
			ctx.HiveLevelUp.Stop()
		end)

		-- ========================
		-- 2. MUTATIONS
		-- ========================
		UI.AddSection(page, "Mutations (Neonberry + Bitterberry)")

		UI.AddToggle(ctx, page, "Use Neonberry (Radioactive First)",
			function() return feedCfg.MutaUseNeonberry ~= false end,
			function(v) feedCfg.MutaUseNeonberry = v end
		)

		UI.AddInput(ctx, page, "Bitterberries per Roll", "50",
			function() return tostring(feedCfg.MutaBitterBatch or 50) end,
			function(t) feedCfg.MutaBitterBatch = math.max(1, math.floor(tonumber(t) or 50)) end
		)

		local curMutaDef = mutaByKey[feedCfg.MutaTargetType or "Any"]
		local initMutaLabel = curMutaDef and curMutaDef.label or "Any"
		local refreshMutaValueRow

		local mutaDrop = UI.AddDropdown(page, "Target Mutation", mutaLabels, initMutaLabel, function(choice)
			local m = mutaByLabel[choice]
			feedCfg.MutaTargetType = m and m.key or "Any"
			feedCfg.MutaMinValue = 0
			if refreshMutaValueRow then refreshMutaValueRow() end
			ctx.ConfigManager.ScheduleAutoSave()
		end)

		local mutaValCard = Instance.new("Frame")
		mutaValCard.Size = UDim2.new(1, 0, 0, 34)
		mutaValCard.LayoutOrder = UI.NextOrder(page)
		mutaValCard.BackgroundColor3 = theme.Card
		mutaValCard.BorderSizePixel = 0
		mutaValCard.Parent = page
		UI.AddCorner(mutaValCard, 6)

		local mutaValLbl = Instance.new("TextLabel")
		mutaValLbl.Size = UDim2.new(1, -134, 1, 0)
		mutaValLbl.Position = UDim2.new(0, 12, 0, 0)
		mutaValLbl.BackgroundTransparency = 1
		mutaValLbl.Font = Enum.Font.GothamMedium
		mutaValLbl.TextSize = 11
		mutaValLbl.TextColor3 = theme.Text
		mutaValLbl.TextXAlignment = Enum.TextXAlignment.Left
		mutaValLbl.Parent = mutaValCard

		local mMinus = Instance.new("TextButton")
		mMinus.Size = UDim2.fromOffset(26, 22)
		mMinus.Position = UDim2.new(1, -122, 0.5, -11)
		mMinus.BackgroundColor3 = theme.Input
		mMinus.BorderSizePixel = 0
		mMinus.Text = "-"
		mMinus.Font = Enum.Font.GothamBold
		mMinus.TextSize = 13
		mMinus.TextColor3 = theme.Text
		mMinus.Parent = mutaValCard
		UI.AddCorner(mMinus, 4)

		local mPlus = Instance.new("TextButton")
		mPlus.Size = UDim2.fromOffset(26, 22)
		mPlus.Position = UDim2.new(1, -92, 0.5, -11)
		mPlus.BackgroundColor3 = theme.Input
		mPlus.BorderSizePixel = 0
		mPlus.Text = "+"
		mPlus.Font = Enum.Font.GothamBold
		mPlus.TextSize = 13
		mPlus.TextColor3 = theme.Text
		mPlus.Parent = mutaValCard
		UI.AddCorner(mPlus, 4)

		local mAnyBtn = Instance.new("TextButton")
		mAnyBtn.Size = UDim2.fromOffset(54, 22)
		mAnyBtn.Position = UDim2.new(1, -62, 0.5, -11)
		mAnyBtn.BackgroundColor3 = theme.Input
		mAnyBtn.BorderSizePixel = 0
		mAnyBtn.Text = "Any Val"
		mAnyBtn.Font = Enum.Font.GothamMedium
		mAnyBtn.TextSize = 10
		mAnyBtn.TextColor3 = theme.Muted
		mAnyBtn.Parent = mutaValCard
		UI.AddCorner(mAnyBtn, 4)

		refreshMutaValueRow = function()
			local m = mutaByKey[feedCfg.MutaTargetType or "Any"]
			if not m then
				mutaValCard.Visible = false
				return
			end
			mutaValCard.Visible = true
			local cur = tonumber(feedCfg.MutaMinValue) or 0
			local rangeTxt = string.format("(%s..%s)",
				ctx.HiveData.FormatMutationValue(m.key, m.minVal),
				ctx.HiveData.FormatMutationValue(m.key, m.maxVal))
			if cur <= 0 then
				mutaValLbl.Text = "Min Value: Any " .. rangeTxt
			else
				mutaValLbl.Text = "Min Value: >= " .. ctx.HiveData.FormatMutationValue(m.key, cur) .. " " .. rangeTxt
			end
		end
		refreshMutaValueRow()

		mMinus.MouseButton1Click:Connect(function()
			local m = mutaByKey[feedCfg.MutaTargetType or "Any"]
			if not m then return end
			local cur = tonumber(feedCfg.MutaMinValue) or 0
			if cur <= 0 or (cur - m.interval) < (m.minVal - 1e-6) then
				feedCfg.MutaMinValue = 0
			else
				feedCfg.MutaMinValue = math.round((cur - m.interval) * 1000) / 1000
			end
			refreshMutaValueRow()
			ctx.ConfigManager.ScheduleAutoSave()
		end)

		mPlus.MouseButton1Click:Connect(function()
			local m = mutaByKey[feedCfg.MutaTargetType or "Any"]
			if not m then return end
			local cur = tonumber(feedCfg.MutaMinValue) or 0
			if cur <= 0 then
				feedCfg.MutaMinValue = m.minVal
			else
				feedCfg.MutaMinValue = math.min(m.maxVal, math.round((cur + m.interval) * 1000) / 1000)
			end
			refreshMutaValueRow()
			ctx.ConfigManager.ScheduleAutoSave()
		end)

		mAnyBtn.MouseButton1Click:Connect(function()
			feedCfg.MutaMinValue = 0
			refreshMutaValueRow()
			ctx.ConfigManager.ScheduleAutoSave()
		end)

		local mutaBtnRow = Instance.new("Frame")
		mutaBtnRow.Size = UDim2.new(1, 0, 0, 34)
		mutaBtnRow.LayoutOrder = UI.NextOrder(page)
		mutaBtnRow.BackgroundTransparency = 1
		mutaBtnRow.Parent = page

		local startMutaBtn = Instance.new("TextButton")
		startMutaBtn.Size = UDim2.new(0.5, -4, 1, 0)
		startMutaBtn.BackgroundColor3 = theme.Accent
		startMutaBtn.BorderSizePixel = 0
		startMutaBtn.Text = "Start Mutate"
		startMutaBtn.Font = Enum.Font.GothamBold
		startMutaBtn.TextSize = 13
		startMutaBtn.TextColor3 = theme.Bg
		startMutaBtn.Parent = mutaBtnRow
		UI.AddCorner(startMutaBtn, 6)
		startMutaBtn.MouseButton1Click:Connect(function()
			task.spawn(function()
				ctx.HiveLevelUp.RunMutate()
			end)
		end)

		local stopMutaBtn = Instance.new("TextButton")
		stopMutaBtn.Size = UDim2.new(0.5, -4, 1, 0)
		stopMutaBtn.Position = UDim2.new(0.5, 4, 0, 0)
		stopMutaBtn.BackgroundColor3 = theme.Danger
		stopMutaBtn.BorderSizePixel = 0
		stopMutaBtn.Text = "Stop"
		stopMutaBtn.Font = Enum.Font.GothamBold
		stopMutaBtn.TextSize = 13
		stopMutaBtn.TextColor3 = theme.Text
		stopMutaBtn.Parent = mutaBtnRow
		UI.AddCorner(stopMutaBtn, 6)
		stopMutaBtn.MouseButton1Click:Connect(function()
			ctx.HiveLevelUp.Stop()
		end)

		-- ========================
		-- 3. TARGET BEE QUEUE
		-- ========================
		UI.AddSection(page, "Target Bee Queue (Empty = All Hive Bees)")

		local beeFilterOpts = { "Any" }
		for _, b in ipairs(allBees) do
			table.insert(beeFilterOpts, b.name)
		end
		local rarityOpts = { "Any", "Common", "Rare", "Epic", "Legendary", "Mythic", "Event" }
		local giftedOpts = { "Any", "Normal", "Gifted" }
		local mutaFilterOpts = { "Any", "Unmutated", "Any Mutated" }
		for _, m in ipairs(mutaDefs) do
			table.insert(mutaFilterOpts, m.label)
		end

		local draftBee = "Any"
		local draftRarity = "Any"
		local draftGifted = "Any"
		local draftMuta = "Any"

		UI.AddDropdown(page, "Queue Bee", beeFilterOpts, "Any", function(c) draftBee = c end)
		UI.AddDropdown(page, "Queue Rarity", rarityOpts, "Any", function(c) draftRarity = c end)
		UI.AddDropdown(page, "Queue Gifted", giftedOpts, "Any", function(c) draftGifted = c end)
		UI.AddDropdown(page, "Queue Mutation", mutaFilterOpts, "Any", function(c)
			if c == "Unmutated" then
				draftMuta = "None"
			elseif c == "Any Mutated" then
				draftMuta = "AnyMutated"
			elseif mutaByLabel[c] then
				draftMuta = mutaByLabel[c].key
			else
				draftMuta = "Any"
			end
		end)

		local refreshFeedQueue
		UI.AddButton(page, "+ Add Filter Rule to Queue", function()
			table.insert(feedCfg.FeedQueue, {
				bee = draftBee,
				rarity = draftRarity,
				gifted = draftGifted,
				mutation = draftMuta,
			})
			ctx.ConfigManager.ScheduleAutoSave()
			if refreshFeedQueue then refreshFeedQueue() end
		end, theme.Accent)

		local queueCard = Instance.new("Frame")
		queueCard.Size = UDim2.new(1, 0, 0, 0)
		queueCard.AutomaticSize = Enum.AutomaticSize.Y
		queueCard.LayoutOrder = UI.NextOrder(page)
		queueCard.BackgroundColor3 = theme.Surface
		queueCard.BorderSizePixel = 0
		queueCard.Parent = page
		UI.AddCorner(queueCard, 6)

		local qLayout = Instance.new("UIListLayout")
		qLayout.SortOrder = Enum.SortOrder.LayoutOrder
		qLayout.Padding = UDim.new(0, 4)
		qLayout.Parent = queueCard

		local qPad = Instance.new("UIPadding")
		qPad.PaddingTop, qPad.PaddingBottom, qPad.PaddingLeft, qPad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6)
		qPad.Parent = queueCard

		local function formatMutaRule(m)
			if m == "None" then return "Unmutated" end
			if m == "AnyMutated" then return "Mutated" end
			if mutaByKey[m] then return mutaByKey[m].label end
			return "Any Mut"
		end

		refreshFeedQueue = function()
			for _, ch in ipairs(queueCard:GetChildren()) do
				if ch:IsA("Frame") or ch:IsA("TextLabel") then ch:Destroy() end
			end
			if #feedCfg.FeedQueue == 0 then
				local emptyLbl = Instance.new("TextLabel")
				emptyLbl.Size = UDim2.new(1, 0, 0, 22)
				emptyLbl.BackgroundTransparency = 1
				emptyLbl.Text = "Queue empty: feeding/mutating all matching hive bees."
				emptyLbl.Font = Enum.Font.Gotham
				emptyLbl.TextSize = 11
				emptyLbl.TextColor3 = theme.Muted
				emptyLbl.Parent = queueCard
				return
			end

			for idx, rule in ipairs(feedCfg.FeedQueue) do
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, 0, 0, 28)
				row.LayoutOrder = idx
				row.BackgroundColor3 = theme.Card
				row.BorderSizePixel = 0
				row.Parent = queueCard
				UI.AddCorner(row, 5)

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -86, 1, 0)
				lbl.Position = UDim2.new(0, 8, 0, 0)
				lbl.BackgroundTransparency = 1
				lbl.Text = string.format("#%d  %s | %s | %s | %s",
					idx, rule.bee or "Any", rule.rarity or "Any", rule.gifted or "Any", formatMutaRule(rule.mutation))
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextColor3 = theme.Text
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.Parent = row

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
						feedCfg.FeedQueue[idx], feedCfg.FeedQueue[idx - 1] = feedCfg.FeedQueue[idx - 1], feedCfg.FeedQueue[idx]
						ctx.ConfigManager.ScheduleAutoSave()
						refreshFeedQueue()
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
					if idx < #feedCfg.FeedQueue then
						feedCfg.FeedQueue[idx], feedCfg.FeedQueue[idx + 1] = feedCfg.FeedQueue[idx + 1], feedCfg.FeedQueue[idx]
						ctx.ConfigManager.ScheduleAutoSave()
						refreshFeedQueue()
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
					table.remove(feedCfg.FeedQueue, idx)
					ctx.ConfigManager.ScheduleAutoSave()
					refreshFeedQueue()
				end)
			end
		end
		refreshFeedQueue()

		UI.AddButton(page, "Clear Feed Queue", function()
			table.clear(feedCfg.FeedQueue)
			ctx.ConfigManager.ScheduleAutoSave()
			refreshFeedQueue()
		end, theme.Danger)

		-- ========================
		-- 4. EVENT GIFT ORDER (STAR TREAT)
		-- ========================
		UI.AddSection(page, "Event Gift Order (Star Treat)")

		local allEventBees = {}
		for _, b in ipairs(allBees) do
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
			if getOwnedState()[target] == "Gifted" then
				if refreshOrderList then refreshOrderList() end
				return
			end
			for _, name in ipairs(builderCfg.EventGiftOrder) do
				if name == target then return end
			end
			table.insert(builderCfg.EventGiftOrder, target)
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
		listPad.PaddingTop, listPad.PaddingBottom, listPad.PaddingLeft, listPad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6)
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
				if ch:IsA("Frame") or ch:IsA("TextLabel") then ch:Destroy() end
			end

			if #builderCfg.EventGiftOrder == 0 then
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

			for idx, beeName in ipairs(builderCfg.EventGiftOrder) do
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
						builderCfg.EventGiftOrder[idx], builderCfg.EventGiftOrder[idx - 1] = builderCfg.EventGiftOrder[idx - 1], builderCfg.EventGiftOrder[idx]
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
					if idx < #builderCfg.EventGiftOrder then
						builderCfg.EventGiftOrder[idx], builderCfg.EventGiftOrder[idx + 1] = builderCfg.EventGiftOrder[idx + 1], builderCfg.EventGiftOrder[idx]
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
					table.remove(builderCfg.EventGiftOrder, idx)
					ctx.ConfigManager.ScheduleAutoSave()
					refreshOrderList()
				end)
			end
		end
		refreshOrderList()

		local function refreshAllTabUI()
			foodDrop.SetOptions(FOOD_ITEMS, feedCfg.FeedItem or "Treat")
			modeDrop.SetOptions(FEED_MODES, feedCfg.FeedMode or "Evenly")
			local m = mutaByKey[feedCfg.MutaTargetType or "Any"]
			mutaDrop.SetOptions(mutaLabels, m and m.label or "Any")
			refreshModeParamRow()
			refreshMutaValueRow()
			refreshFeedQueue()
			refreshOrderList()
		end

		UI.OnRefresh(refreshAllTabUI)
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
			table.clear(builderCfg.EventGiftOrder)
			ctx.ConfigManager.ScheduleAutoSave()
			refreshOrderList()
		end, theme.Danger)
	end,
}
