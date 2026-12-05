local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local Interface = {}
local rootGui = nil
local orderCounters = {}
local refreshCallbacks = {}
local suppressSync = false

-- Soft, low-contrast desktop slate palette (1920x1080)
local THEME = {
	Bg       = Color3.fromRGB(24, 26, 32),
	Surface  = Color3.fromRGB(29, 32, 40),
	Card     = Color3.fromRGB(36, 40, 50),
	Input    = Color3.fromRGB(27, 30, 38),
	Scroll   = Color3.fromRGB(58, 64, 80),
	Accent   = Color3.fromRGB(196, 167, 114),
	Text     = Color3.fromRGB(214, 219, 230),
	Muted    = Color3.fromRGB(134, 142, 160),
	Success  = Color3.fromRGB(98, 168, 132),
	Danger   = Color3.fromRGB(184, 96, 98),
}

local function nextOrder(parent)
	orderCounters[parent] = (orderCounters[parent] or 0) + 1
	return orderCounters[parent]
end

local function addCorner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 6)
	c.Parent = parent
end

local function makeDraggable(ctx, handle, target)
	local dragging, dragStart, startPos
	ctx.State.TrackConnection(handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
		end
	end))
	ctx.State.TrackConnection(UserInputService.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = input.Position - dragStart
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end))
	ctx.State.TrackConnection(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end))
end

local function addSection(parent, text)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 20)
	lbl.LayoutOrder = nextOrder(parent)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.TextColor3 = THEME.Muted
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = parent
end

local function addButton(parent, text, callback, bgColor)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
	btn.LayoutOrder = nextOrder(parent)
	btn.BackgroundColor3 = bgColor or THEME.Card
	btn.BorderSizePixel = 0
	btn.Text = text
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 13
	btn.TextColor3 = THEME.Text
	btn.AutoButtonColor = true
	btn.Parent = parent
	addCorner(btn, 6)
	btn.MouseButton1Click:Connect(function()
		task.spawn(callback)
	end)
	return btn
end

local function addToggle(ctx, parent, text, getter, setter)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
	btn.LayoutOrder = nextOrder(parent)
	btn.BackgroundColor3 = THEME.Card
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Parent = parent
	addCorner(btn, 6)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -56, 1, 0)
	lbl.Position = UDim2.new(0, 12, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 13
	lbl.TextColor3 = THEME.Text
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = btn

	local pill = Instance.new("Frame")
	pill.Size = UDim2.new(0, 36, 0, 18)
	pill.Position = UDim2.new(1, -46, 0.5, -9)
	pill.BorderSizePixel = 0
	pill.Parent = btn
	addCorner(pill, 9)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.new(0, 12, 0, 12)
	knob.BackgroundColor3 = THEME.Text
	knob.BorderSizePixel = 0
	knob.Parent = pill
	addCorner(knob, 6)

	local function refresh()
		local state = getter() == true
		pill.BackgroundColor3 = state and THEME.Success or THEME.Input
		knob.Position = state and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 3, 0.5, -6)
	end

	refresh()
	table.insert(refreshCallbacks, refresh)

	btn.MouseButton1Click:Connect(function()
		local nextState = not (getter() == true)
		setter(nextState)
		refresh()
		ctx.ConfigManager.ScheduleAutoSave()
	end)
	return btn
end

local function addSlider(ctx, parent, text, minVal, maxVal, getter, setter)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 50)
	card.LayoutOrder = nextOrder(parent)
	card.BackgroundColor3 = THEME.Card
	card.BorderSizePixel = 0
	card.Parent = parent
	addCorner(card, 6)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -24, 0, 22)
	lbl.Position = UDim2.new(0, 12, 0, 4)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 13
	lbl.TextColor3 = THEME.Text
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = card

	local track = Instance.new("TextButton")
	track.Size = UDim2.new(1, -24, 0, 8)
	track.Position = UDim2.new(0, 12, 0, 32)
	track.BackgroundColor3 = THEME.Input
	track.BorderSizePixel = 0
	track.Text = ""
	track.AutoButtonColor = false
	track.Parent = card
	addCorner(track, 4)

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = THEME.Accent
	fill.BorderSizePixel = 0
	fill.Parent = track
	addCorner(fill, 4)

	local function refresh()
		local val = math.clamp(tonumber(getter()) or minVal, minVal, maxVal)
		fill.Size = UDim2.new((val - minVal) / (maxVal - minVal), 0, 1, 0)
		lbl.Text = text .. ": " .. tostring(math.floor(val))
	end

	refresh()
	table.insert(refreshCallbacks, refresh)

	local sliding = false
	local function updateFromX(x)
		local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		local val = math.floor(minVal + (maxVal - minVal) * rel + 0.5)
		setter(val)
		refresh()
	end

	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			sliding = true
			updateFromX(input.Position.X)
		end
	end)
	ctx.State.TrackConnection(UserInputService.InputChanged:Connect(function(input)
		if sliding and input.UserInputType == Enum.UserInputType.MouseMovement then
			updateFromX(input.Position.X)
		end
	end))
	ctx.State.TrackConnection(UserInputService.InputEnded:Connect(function(input)
		if sliding and input.UserInputType == Enum.UserInputType.MouseButton1 then
			sliding = false
			ctx.ConfigManager.ScheduleAutoSave()
		end
	end))
	return card
end

local function addInput(ctx, parent, labelText, placeholder, getter, setter, skipAutoSave)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 56)
	card.LayoutOrder = nextOrder(parent)
	card.BackgroundColor3 = THEME.Card
	card.BorderSizePixel = 0
	card.Parent = parent
	addCorner(card, 6)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -20, 0, 20)
	lbl.Position = UDim2.new(0, 10, 0, 4)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 12
	lbl.TextColor3 = THEME.Muted
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = card

	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, -20, 0, 24)
	box.Position = UDim2.new(0, 10, 0, 26)
	box.BackgroundColor3 = THEME.Input
	box.BorderSizePixel = 0
	box.ClearTextOnFocus = false
	box.ClipsDescendants = true
	box.PlaceholderText = placeholder or ""
	box.PlaceholderColor3 = THEME.Muted
	box.Font = Enum.Font.Gotham
	box.TextSize = 12
	box.TextColor3 = THEME.Text
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.Parent = card
	addCorner(box, 4)

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = box

	local function refresh()
		suppressSync = true
		box.Text = tostring(getter() or "")
		suppressSync = false
	end

	refresh()
	table.insert(refreshCallbacks, refresh)

	-- Save immediately on every edit (not just FocusLost)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if suppressSync then return end
		setter(box.Text)
		if not skipAutoSave then
			ctx.ConfigManager.ScheduleAutoSave()
		end
	end)
	return box, refresh
end

local function addDropdown(parent, labelText, options, defaultOption, onSelected)
	local selected = defaultOption or options[1] or ""
	local isOpen = false
	local itemH = 28
	local listHeight = 34

	local wrapper = Instance.new("Frame")
	wrapper.Size = UDim2.new(1, 0, 0, 34)
	wrapper.LayoutOrder = nextOrder(parent)
	wrapper.BackgroundTransparency = 1
	wrapper.ClipsDescendants = true
	wrapper.Parent = parent

	local header = Instance.new("TextButton")
	header.Size = UDim2.new(1, 0, 0, 34)
	header.BackgroundColor3 = THEME.Card
	header.BorderSizePixel = 0
	header.Text = ""
	header.AutoButtonColor = false
	header.Parent = wrapper
	addCorner(header, 6)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -34, 1, 0)
	titleLbl.Position = UDim2.new(0, 12, 0, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamMedium
	titleLbl.TextSize = 13
	titleLbl.TextColor3 = THEME.Text
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = header

	local arrow = Instance.new("TextLabel")
	arrow.Size = UDim2.new(0, 24, 1, 0)
	arrow.Position = UDim2.new(1, -28, 0, 0)
	arrow.BackgroundTransparency = 1
	arrow.Text = "v"
	arrow.Font = Enum.Font.GothamBold
	arrow.TextSize = 12
	arrow.TextColor3 = THEME.Muted
	arrow.Parent = header

	local listFrame = Instance.new("ScrollingFrame")
	listFrame.Position = UDim2.new(0, 0, 0, 38)
	listFrame.BackgroundColor3 = THEME.Surface
	listFrame.BorderSizePixel = 0
	listFrame.ScrollBarThickness = 4
	listFrame.ScrollBarImageColor3 = THEME.Scroll
	listFrame.Visible = false
	listFrame.Parent = wrapper
	addCorner(listFrame, 6)

	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 2)
	listLayout.Parent = listFrame

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = listFrame

	local function setOpen(openState)
		isOpen = openState
		listFrame.Visible = isOpen
		arrow.Text = isOpen and "^" or "v"
		wrapper.Size = isOpen and UDim2.new(1, 0, 0, 38 + listHeight) or UDim2.new(1, 0, 0, 34)
	end

	local dropdownObj = {}

	function dropdownObj.SetOptions(newOptions, newSelected)
		for _, ch in ipairs(listFrame:GetChildren()) do
			if ch:IsA("TextButton") then ch:Destroy() end
		end
		options = newOptions or {}
		selected = newSelected or options[1] or ""
		titleLbl.Text = labelText .. ": " .. selected

		local totalContentH = math.max(1, #options * (itemH + 2) + 6)
		listHeight = math.min(totalContentH, 175)
		listFrame.Size = UDim2.new(1, 0, 0, listHeight)
		listFrame.CanvasSize = UDim2.new(0, 0, 0, totalContentH)
		if isOpen then
			wrapper.Size = UDim2.new(1, 0, 0, 38 + listHeight)
		end

		for i, opt in ipairs(options) do
			local optBtn = Instance.new("TextButton")
			optBtn.Size = UDim2.new(1, 0, 0, itemH)
			optBtn.LayoutOrder = i
			optBtn.BackgroundColor3 = (opt == selected) and THEME.Card or THEME.Input
			optBtn.BorderSizePixel = 0
			optBtn.Text = opt
			optBtn.Font = Enum.Font.Gotham
			optBtn.TextSize = 12
			optBtn.TextColor3 = (opt == selected) and THEME.Accent or THEME.Text
			optBtn.Parent = listFrame
			addCorner(optBtn, 4)

			optBtn.MouseButton1Click:Connect(function()
				selected = opt
				titleLbl.Text = labelText .. ": " .. selected
				for _, ch in ipairs(listFrame:GetChildren()) do
					if ch:IsA("TextButton") then
						ch.BackgroundColor3 = (ch.Text == selected) and THEME.Card or THEME.Input
						ch.TextColor3 = (ch.Text == selected) and THEME.Accent or THEME.Text
					end
				end
				setOpen(false)
				if onSelected then onSelected(selected) end
			end)
		end
	end

	function dropdownObj.GetSelected()
		return selected
	end

	header.MouseButton1Click:Connect(function()
		setOpen(not isOpen)
	end)

	dropdownObj.SetOptions(options, selected)
	return dropdownObj
end

function Interface.RefreshAll()
	for _, fn in ipairs(refreshCallbacks) do
		pcall(fn)
	end
end

function Interface.Build(ctx)
	Interface.Destroy()
	table.clear(orderCounters)
	table.clear(refreshCallbacks)

	local gui = Instance.new("ScreenGui")
	gui.Name = "BSS_Suite_UI"
	gui.ResetOnSpawn = false
	gui.Parent = (typeof(gethui) == "function" and gethui()) or CoreGui
	rootGui = gui

	local main = Instance.new("Frame")
	main.Size = UDim2.fromOffset(660, 450)
	main.Position = UDim2.new(0.5, -330, 0.5, -225)
	main.BackgroundColor3 = THEME.Bg
	main.BorderSizePixel = 0
	main.Parent = gui
	addCorner(main, 10)

	local togglePill = Instance.new("TextButton")
	togglePill.Size = UDim2.fromOffset(92, 30)
	togglePill.Position = UDim2.new(0, 20, 0, 90)
	togglePill.BackgroundColor3 = THEME.Surface
	togglePill.BorderSizePixel = 0
	togglePill.Text = "BSS Menu"
	togglePill.Font = Enum.Font.GothamBold
	togglePill.TextSize = 12
	togglePill.TextColor3 = THEME.Accent
	togglePill.Parent = gui
	addCorner(togglePill, 8)
	makeDraggable(ctx, togglePill, togglePill)

	local function toggleMenu()
		main.Visible = not main.Visible
	end
	togglePill.MouseButton1Click:Connect(toggleMenu)
	ctx.State.TrackConnection(UserInputService.InputBegan:Connect(function(input, gp)
		if not gp and input.KeyCode == Enum.KeyCode.RightShift then
			toggleMenu()
		end
	end))

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 40)
	header.BackgroundColor3 = THEME.Surface
	header.BorderSizePixel = 0
	header.Parent = main
	addCorner(header, 10)
	makeDraggable(ctx, header, main)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -170, 1, 0)
	title.Position = UDim2.new(0, 14, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "BSS Suite  •  " .. ctx.State.LocalPlayer.Name
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextColor3 = THEME.Accent
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	local hideBtn = Instance.new("TextButton")
	hideBtn.Size = UDim2.fromOffset(56, 24)
	hideBtn.Position = UDim2.new(1, -138, 0.5, -12)
	hideBtn.BackgroundColor3 = THEME.Card
	hideBtn.BorderSizePixel = 0
	hideBtn.Text = "Hide"
	hideBtn.Font = Enum.Font.GothamMedium
	hideBtn.TextSize = 11
	hideBtn.TextColor3 = THEME.Text
	hideBtn.Parent = header
	addCorner(hideBtn, 6)
	hideBtn.MouseButton1Click:Connect(toggleMenu)

	local unloadBtn = Instance.new("TextButton")
	unloadBtn.Size = UDim2.fromOffset(66, 24)
	unloadBtn.Position = UDim2.new(1, -74, 0.5, -12)
	unloadBtn.BackgroundColor3 = THEME.Danger
	unloadBtn.BorderSizePixel = 0
	unloadBtn.Text = "Unload"
	unloadBtn.Font = Enum.Font.GothamBold
	unloadBtn.TextSize = 11
	unloadBtn.TextColor3 = THEME.Text
	unloadBtn.Parent = header
	addCorner(unloadBtn, 6)
	unloadBtn.MouseButton1Click:Connect(ctx.Unload)

	local sidebar = Instance.new("Frame")
	sidebar.Size = UDim2.new(0, 118, 1, -56)
	sidebar.Position = UDim2.new(0, 10, 0, 48)
	sidebar.BackgroundColor3 = THEME.Surface
	sidebar.BorderSizePixel = 0
	sidebar.Parent = main
	addCorner(sidebar, 8)

	local sideList = Instance.new("UIListLayout")
	sideList.SortOrder = Enum.SortOrder.LayoutOrder
	sideList.Padding = UDim.new(0, 6)
	sideList.Parent = sidebar

	local sidePad = Instance.new("UIPadding")
	sidePad.PaddingTop = UDim.new(0, 8)
	sidePad.PaddingLeft = UDim.new(0, 6)
	sidePad.PaddingRight = UDim.new(0, 6)
	sidePad.Parent = sidebar

	local container = Instance.new("Frame")
	container.Size = UDim2.new(1, -146, 1, -56)
	container.Position = UDim2.new(0, 136, 0, 48)
	container.BackgroundTransparency = 1
	container.Parent = main

	local pages, tabBtns = {}, {}
	local function createTab(name)
		local page = Instance.new("ScrollingFrame")
		page.Size = UDim2.new(1, 0, 1, 0)
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.ScrollBarThickness = 4
		page.ScrollBarImageColor3 = THEME.Scroll
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.CanvasSize = UDim2.new(0, 0, 0, 0)
		page.Visible = false
		page.Parent = container

		local list = Instance.new("UIListLayout")
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Padding = UDim.new(0, 8)
		list.Parent = page

		local pad = Instance.new("UIPadding")
		pad.PaddingRight = UDim.new(0, 8)
		pad.PaddingBottom = UDim.new(0, 8)
		pad.Parent = page

		pages[name] = page

		local tabBtn = Instance.new("TextButton")
		tabBtn.Size = UDim2.new(1, 0, 0, 30)
		tabBtn.LayoutOrder = nextOrder(sidebar)
		tabBtn.BackgroundColor3 = THEME.Card
		tabBtn.BorderSizePixel = 0
		tabBtn.Text = name
		tabBtn.Font = Enum.Font.GothamMedium
		tabBtn.TextSize = 12
		tabBtn.TextColor3 = THEME.Muted
		tabBtn.Parent = sidebar
		addCorner(tabBtn, 6)
		tabBtns[name] = tabBtn

		tabBtn.MouseButton1Click:Connect(function()
			for n, p in pairs(pages) do
				p.Visible = (n == name)
				tabBtns[n].TextColor3 = (n == name) and THEME.Accent or THEME.Muted
			end
		end)
		return page
	end

	-- 1. Teleport Tab
	local tpTab = createTab("Teleport")
	local selectedLoc = ctx.Teleport.OrderedKeys[1] or "Own Hive"
	addSection(tpTab, "Tween Settings")
	addSlider(ctx, tpTab, "Tween Speed", 15, 200,
		function() return ctx.Config.Tween.Speed end,
		function(v) ctx.Config.Tween.Speed = v end
	)
	addSection(tpTab, "Locations")
	addDropdown(tpTab, "Destination", ctx.Teleport.OrderedKeys, selectedLoc, function(choice)
		selectedLoc = choice
	end)
	addButton(tpTab, "Tween to Selected", function()
		ctx.Teleport.To(selectedLoc)
	end, THEME.Success)
	addButton(tpTab, "Cancel Active Tween", function()
		ctx.Tween.Cancel()
	end, THEME.Danger)

	-- 2. Hive Level Up Tab
	local feedTab = createTab("Hive Level Up")
	addSection(feedTab, "Even Treat Feeder")
	addSlider(ctx, feedTab, "Feed Delay (x0.01s)", 5, 150,
		function() return math.floor((ctx.Config.HiveLevelUp.Delay or 0.35) * 100) end,
		function(v) ctx.Config.HiveLevelUp.Delay = v / 100 end
	)
	addButton(feedTab, "Print Hive Snapshot (F9)", function()
		local s = ctx.HiveData.GetHiveSnapshot()
		print(string.format("[Hive] Bees: %d/%d | Treats: %d | Mult: x%.2f", #s.bees, s.unlockedSlots, s.treats, s.treatBondMult))
	end)
	addButton(feedTab, "Feed All Evenly (Start)", function() ctx.HiveLevelUp.FeedAllEvenly() end, THEME.Success)
	addButton(feedTab, "Stop Feeding", function() ctx.HiveLevelUp.Stop() end, THEME.Danger)

	-- 3. Auto Hive Builder Tab
	local builderTab = createTab("Hive Builder")
	addSection(builderTab, "Interactive Builder")
	addButton(builderTab, "Open Hive Builder Studio", function()
		ctx.HiveBuilderWindow.Open(ctx)
	end, THEME.Accent)
	addButton(builderTab, "Start Auto Builder", function() ctx.AutoHiveBuilder.Start() end, THEME.Success)
	addButton(builderTab, "Stop Auto Builder", function() ctx.AutoHiveBuilder.Stop() end, THEME.Danger)

	-- 4. Sticker Stack Tab
	local stickerTab = createTab("Sticker Stack")
	addSection(stickerTab, "Sticker Stack Tools")
	addButton(stickerTab, "Print Stacked Count (F9)", function()
		local c = 0
		for _ in pairs(ctx.StickerStack.GetStackedSet()) do c = c + 1 end
		print("[StickerStack] Total stacked:", c)
	end)
	addButton(stickerTab, "Tween -> Sticker Stack", function() ctx.Teleport.To("Sticker Stack") end)

	-- 5. Auto Amulet Tab
	local amuletTab = createTab("Amulets")
	addSection(amuletTab, "Background Evaluator")
	addToggle(ctx, amuletTab, "Enable Auto Amulet Watcher",
		function() return ctx.Config.AutoAmulet.Enabled end,
		function(v)
			ctx.Config.AutoAmulet.Enabled = v
			if v then ctx.AutoAmulet.Start() else ctx.AutoAmulet.Stop() end
		end
	)
	addToggle(ctx, amuletTab, "Dry Run (Log Only)",
		function() return ctx.Config.AutoAmulet.DryRun end,
		function(v) ctx.Config.AutoAmulet.DryRun = v end
	)

	-- 6. Webhook Tab
	local whTab = createTab("Webhook")
	local rCfg = ctx.Config.Remote
	addSection(whTab, "Discord Webhook & Bot Remote")
	addInput(ctx, whTab, "Webhook URL", "https://discord.com/api/webhooks/...",
		function() return rCfg.WebhookUrl end,
		function(t) rCfg.WebhookUrl = t end
	)
	addInput(ctx, whTab, "Discord Bot Token (for !commands)", "Bot token...",
		function() return rCfg.BotToken end,
		function(t) rCfg.BotToken = t end
	)
	addInput(ctx, whTab, "Discord Channel ID", "123456789012345678",
		function() return rCfg.ChannelId end,
		function(t) rCfg.ChannelId = t end
	)
	addInput(ctx, whTab, "Allowed Discord User IDs (comma-sep)", "Your Discord User ID...",
		function() return rCfg.AllowedUserIds end,
		function(t) rCfg.AllowedUserIds = t end
	)
	addSection(whTab, "Multi-Account Management")
	addInput(ctx, whTab, "This Account Alias (optional)", "e.g. main, alt1",
		function() return rCfg.AccountAlias end,
		function(t) rCfg.AccountAlias = t end
	)
	addInput(ctx, whTab, "Managed Accounts List (comma-sep)", "main, alt1, Nickname2",
		function() return rCfg.AddedAccounts end,
		function(t) rCfg.AddedAccounts = t end
	)
	addToggle(ctx, whTab, "Only Respond If In Managed List",
		function() return rCfg.OnlyAddedAccounts end,
		function(v) rCfg.OnlyAddedAccounts = v end
	)
	addToggle(ctx, whTab, "Enable Discord Commands Polling",
		function() return rCfg.AutoConnect end,
		function(v)
			rCfg.AutoConnect = v
			if v then ctx.RemoteControl.StartPolling() else ctx.RemoteControl.StopPolling() end
		end
	)
	addButton(whTab, "Test Webhook", function()
		ctx.RemoteControl.SendWebhook("Webhook Test", "Connected from **" .. ctx.State.LocalPlayer.Name .. "**")
	end)

	-- 7. Configs Tab
	local cfgTab = createTab("Configs")
	local cm = ctx.ConfigManager
	local profileNameDraft = cm.ActiveProfile
	local _, refreshNameBox = addInput(ctx, cfgTab, "Config Name", "default",
		function() return profileNameDraft end,
		function(t) profileNameDraft = t end,
		true
	)

	addSection(cfgTab, "Saved Profiles")
	local profilesDrop = addDropdown(cfgTab, "Selected", cm.ListProfiles(), cm.ActiveProfile, function(choice)
		profileNameDraft = choice
		refreshNameBox()
	end)

	addButton(cfgTab, "Save Config", function()
		if cm.Save(profileNameDraft) then
			profilesDrop.SetOptions(cm.ListProfiles(), cm.ActiveProfile)
			refreshNameBox()
			print("[Configs] Saved profile:", cm.ActiveProfile)
		end
	end, THEME.Success)

	addButton(cfgTab, "Load Selected", function()
		local target = profilesDrop.GetSelected()
		if cm.Load(target) then
			profileNameDraft = cm.ActiveProfile
			Interface.RefreshAll()
			profilesDrop.SetOptions(cm.ListProfiles(), cm.ActiveProfile)
			print("[Configs] Loaded profile:", cm.ActiveProfile)
		end
	end)

	addButton(cfgTab, "Set Selected as Autoload", function()
		local target = profilesDrop.GetSelected()
		cm.SetAutoload(target)
		print("[Configs] Autoload set to:", cm.AutoloadProfile)
	end)

	addButton(cfgTab, "Delete Selected", function()
		local target = profilesDrop.GetSelected()
		if cm.Delete(target) then
			profilesDrop.SetOptions(cm.ListProfiles(), cm.ActiveProfile)
			print("[Configs] Deleted profile:", target)
		end
	end, THEME.Danger)

	addSection(cfgTab, "Settings")
	addToggle(ctx, cfgTab, "Auto-Save Changes",
		function() return cm.AutoSave end,
		function(v) cm.SetAutoSave(v) end
	)
	addButton(cfgTab, "Reset All to Defaults", function()
		cm.ResetDefaults()
		Interface.RefreshAll()
		print("[Configs] Reset to defaults.")
	end, THEME.Danger)

	tpTab.Visible = true
	tabBtns["Teleport"].TextColor3 = THEME.Accent
end

function Interface.Destroy()
	table.clear(orderCounters)
	table.clear(refreshCallbacks)
	if rootGui then
		pcall(function() rootGui:Destroy() end)
		rootGui = nil
	end
end

return Interface
