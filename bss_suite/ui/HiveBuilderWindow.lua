local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local HiveBuilderWindow = {}
local builderGui = nil

local THEME = {
	Bg      = Color3.fromRGB(24, 26, 32),
	Surface = Color3.fromRGB(29, 32, 40),
	Card    = Color3.fromRGB(36, 40, 50),
	Hover   = Color3.fromRGB(52, 58, 74),
	Input   = Color3.fromRGB(27, 30, 38),
	Accent  = Color3.fromRGB(196, 167, 114),
	Gifted  = Color3.fromRGB(224, 190, 96),
	Text    = Color3.fromRGB(214, 219, 230),
	Muted   = Color3.fromRGB(134, 142, 160),
	Success = Color3.fromRGB(98, 168, 132),
	Danger  = Color3.fromRGB(184, 96, 98),
}

local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 6)
	c.Parent = p
end

local function makeDraggable(ctx, handle, target)
	local dragging, dragStart, startPos
	ctx.State.TrackConnection(handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging, dragStart, startPos = true, input.Position, target.Position
		end
	end))
	ctx.State.TrackConnection(UserInputService.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local d = input.Position - dragStart
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end))
	ctx.State.TrackConnection(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
	end))
end

local function formatMutas(m)
	if type(m) ~= "table" or next(m) == nil then return "None" end
	local p = {}
	for k, v in pairs(m) do table.insert(p, tostring(k) .. "=" .. tostring(v)) end
	return table.concat(p, ", ")
end

function HiveBuilderWindow.Open(ctx)
	if builderGui then
		builderGui.Enabled = true
		return
	end

	local cfg = ctx.Config.AutoHiveBuilder
	local allBees = ctx.HiveData.GetAllBees()
	local snap = ctx.HiveData.GetHiveSnapshot()

	local activeCenterTab = "Current" -- "Current" or "Planned"
	local brushBee = allBees[1] and allBees[1].name or "Basic"
	local brushGifted = false
	local searchFilter = ""
	local rarityFilter = "All"

	local gui = Instance.new("ScreenGui")
	gui.Name = "BSS_HiveBuilder_UI"
	gui.ResetOnSpawn = false
	gui.Parent = (typeof(gethui) == "function" and gethui()) or CoreGui
	builderGui = gui

	local main = Instance.new("Frame")
	main.Size = UDim2.fromOffset(960, 560)
	main.Position = UDim2.new(0.5, -480, 0.5, -280)
	main.BackgroundColor3 = THEME.Bg
	main.BorderSizePixel = 0
	main.Parent = gui
	corner(main, 10)

	-- Header
	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 38)
	header.BackgroundColor3 = THEME.Surface
	header.BorderSizePixel = 0
	header.Parent = main
	corner(header, 10)
	makeDraggable(ctx, header, main)

	local hTitle = Instance.new("TextLabel")
	hTitle.Size = UDim2.new(1, -90, 1, 0)
	hTitle.Position = UDim2.new(0, 14, 0, 0)
	hTitle.BackgroundTransparency = 1
	hTitle.Text = "Hive Builder Studio"
	hTitle.Font = Enum.Font.GothamBold
	hTitle.TextSize = 14
	hTitle.TextColor3 = THEME.Accent
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(58, 24)
	closeBtn.Position = UDim2.new(1, -66, 0.5, -12)
	closeBtn.BackgroundColor3 = THEME.Danger
	closeBtn.BorderSizePixel = 0
	closeBtn.Text = "Close"
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 11
	closeBtn.TextColor3 = THEME.Text
	closeBtn.Parent = header
	corner(closeBtn, 6)
	closeBtn.MouseButton1Click:Connect(function() gui.Enabled = false end)

	-- 3 Panels
	local leftPanel = Instance.new("Frame")
	leftPanel.Size = UDim2.new(0, 280, 1, -54)
	leftPanel.Position = UDim2.new(0, 10, 0, 46)
	leftPanel.BackgroundColor3 = THEME.Surface
	leftPanel.BorderSizePixel = 0
	leftPanel.Parent = main
	corner(leftPanel, 8)

	local centerPanel = Instance.new("Frame")
	centerPanel.Size = UDim2.new(0, 360, 1, -54)
	centerPanel.Position = UDim2.new(0, 300, 0, 46)
	centerPanel.BackgroundColor3 = THEME.Surface
	centerPanel.BorderSizePixel = 0
	centerPanel.Parent = main
	corner(centerPanel, 8)

	local rightPanel = Instance.new("ScrollingFrame")
	rightPanel.Size = UDim2.new(0, 280, 1, -54)
	rightPanel.Position = UDim2.new(0, 670, 0, 46)
	rightPanel.BackgroundColor3 = THEME.Surface
	rightPanel.BorderSizePixel = 0
	rightPanel.ScrollBarThickness = 4
	rightPanel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rightPanel.CanvasSize = UDim2.new(0, 0, 0, 0)
	rightPanel.Parent = main
	corner(rightPanel, 8)

	local rLayout = Instance.new("UIListLayout")
	rLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rLayout.Padding = UDim.new(0, 6)
	rLayout.Parent = rightPanel
	local rPad = Instance.new("UIPadding")
	rPad.PaddingTop, rPad.PaddingLeft, rPad.PaddingRight, rPad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8)
	rPad.Parent = rightPanel

	-- ========================
	-- CENTER PANEL (Hive Grid)
	-- ========================
	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, -16, 0, 30)
	topBar.Position = UDim2.new(0, 8, 0, 8)
	topBar.BackgroundTransparency = 1
	topBar.Parent = centerPanel

	local curTabBtn = Instance.new("TextButton")
	curTabBtn.Size = UDim2.new(0.36, 0, 1, 0)
	curTabBtn.BackgroundColor3 = THEME.Card
	curTabBtn.BorderSizePixel = 0
	curTabBtn.Text = "Current Hive"
	curTabBtn.Font = Enum.Font.GothamBold
	curTabBtn.TextSize = 11
	curTabBtn.TextColor3 = THEME.Accent
	curTabBtn.Parent = topBar
	corner(curTabBtn, 6)

	local planTabBtn = Instance.new("TextButton")
	planTabBtn.Size = UDim2.new(0.36, 0, 1, 0)
	planTabBtn.Position = UDim2.new(0.38, 0, 0, 0)
	planTabBtn.BackgroundColor3 = THEME.Input
	planTabBtn.BorderSizePixel = 0
	planTabBtn.Text = "Planned Build"
	planTabBtn.Font = Enum.Font.GothamBold
	planTabBtn.TextSize = 11
	planTabBtn.TextColor3 = THEME.Muted
	planTabBtn.Parent = topBar
	corner(planTabBtn, 6)

	local slotCounterLbl = Instance.new("TextLabel")
	slotCounterLbl.Size = UDim2.new(0.24, 0, 1, 0)
	slotCounterLbl.Position = UDim2.new(0.76, 0, 0, 0)
	slotCounterLbl.BackgroundTransparency = 1
	slotCounterLbl.Font = Enum.Font.GothamBold
	slotCounterLbl.TextSize = 11
	slotCounterLbl.TextColor3 = THEME.Text
	slotCounterLbl.TextXAlignment = Enum.TextXAlignment.Right
	slotCounterLbl.Parent = topBar

	local hoverInfoLbl = Instance.new("TextLabel")
	hoverInfoLbl.Size = UDim2.new(1, -16, 0, 26)
	hoverInfoLbl.Position = UDim2.new(0, 8, 0, 42)
	hoverInfoLbl.BackgroundColor3 = THEME.Input
	hoverInfoLbl.BorderSizePixel = 0
	hoverInfoLbl.Text = "Hover a slot to inspect bee stats"
	hoverInfoLbl.Font = Enum.Font.Gotham
	hoverInfoLbl.TextSize = 11
	hoverInfoLbl.TextColor3 = THEME.Muted
	hoverInfoLbl.Parent = centerPanel
	corner(hoverInfoLbl, 5)

	local gridContainer = Instance.new("Frame")
	gridContainer.Size = UDim2.new(1, -20, 1, -112)
	gridContainer.Position = UDim2.new(0, 10, 0, 74)
	gridContainer.BackgroundTransparency = 1
	gridContainer.Parent = centerPanel

	local planControls = Instance.new("Frame")
	planControls.Size = UDim2.new(1, -16, 0, 28)
	planControls.Position = UDim2.new(0, 8, 1, -34)
	planControls.BackgroundTransparency = 1
	planControls.Visible = false
	planControls.Parent = centerPanel

	local function getTotalTargetCount()
		local sum = 0
		for _, v in pairs(cfg.TargetBees) do
			sum = sum + (type(v) == "table" and (v.count or 0) or (tonumber(v) or 0))
		end
		return sum
	end

	local renderHiveGrid
	local refreshBeeList

	-- ========================
	-- LEFT PANEL (Bee Picker)
	-- ========================
	local searchBox = Instance.new("TextBox")
	searchBox.Size = UDim2.new(1, -16, 0, 28)
	searchBox.Position = UDim2.new(0, 8, 0, 8)
	searchBox.BackgroundColor3 = THEME.Input
	searchBox.BorderSizePixel = 0
	searchBox.PlaceholderText = "Search bees..."
	searchBox.PlaceholderColor3 = THEME.Muted
	searchBox.Text = ""
	searchBox.ClearTextOnFocus = false
	searchBox.Font = Enum.Font.Gotham
	searchBox.TextSize = 12
	searchBox.TextColor3 = THEME.Text
	searchBox.Parent = leftPanel
	corner(searchBox, 6)

	local rarityBar = Instance.new("Frame")
	rarityBar.Size = UDim2.new(1, -16, 0, 24)
	rarityBar.Position = UDim2.new(0, 8, 0, 40)
	rarityBar.BackgroundTransparency = 1
	rarityBar.Parent = leftPanel

	local rBarLayout = Instance.new("UIListLayout")
	rBarLayout.FillDirection = Enum.FillDirection.Horizontal
	rBarLayout.Padding = UDim.new(0, 3)
	rBarLayout.Parent = rarityBar

	local rarityOpts = { "All", "Common", "Rare", "Epic", "Legendary", "Mythic", "Event" }
	local rarityBtns = {}
	for _, rName in ipairs(rarityOpts) do
		local rb = Instance.new("TextButton")
		rb.Size = UDim2.new(0, 35, 1, 0)
		rb.BackgroundColor3 = (rName == "All") and THEME.Accent or THEME.Card
		rb.BorderSizePixel = 0
		rb.Text = (rName == "All") and "All" or rName:sub(1, 3)
		rb.Font = Enum.Font.GothamBold
		rb.TextSize = 10
		rb.TextColor3 = (rName == "All") and THEME.Bg or THEME.Text
		rb.Parent = rarityBar
		corner(rb, 4)
		rarityBtns[rName] = rb
		rb.MouseButton1Click:Connect(function()
			rarityFilter = rName
			for rn, btn in pairs(rarityBtns) do
				btn.BackgroundColor3 = (rn == rarityFilter) and THEME.Accent or THEME.Card
				btn.TextColor3 = (rn == rarityFilter) and THEME.Bg or THEME.Text
			end
			refreshBeeList()
		end)
	end

	local giftedToggleBtn = Instance.new("TextButton")
	giftedToggleBtn.Size = UDim2.new(1, -16, 0, 26)
	giftedToggleBtn.Position = UDim2.new(0, 8, 0, 68)
	giftedToggleBtn.BackgroundColor3 = THEME.Card
	giftedToggleBtn.BorderSizePixel = 0
	giftedToggleBtn.Text = "Target Mode: Normal  (Click for Gifted)"
	giftedToggleBtn.Font = Enum.Font.GothamMedium
	giftedToggleBtn.TextSize = 11
	giftedToggleBtn.TextColor3 = THEME.Text
	giftedToggleBtn.Parent = leftPanel
	corner(giftedToggleBtn, 6)

	giftedToggleBtn.MouseButton1Click:Connect(function()
		brushGifted = not brushGifted
		giftedToggleBtn.BackgroundColor3 = brushGifted and THEME.Gifted or THEME.Card
		giftedToggleBtn.TextColor3 = brushGifted and THEME.Bg or THEME.Text
		giftedToggleBtn.Text = brushGifted and "Target Mode: GIFTED" or "Target Mode: Normal  (Click for Gifted)"
		refreshBeeList()
	end)

	local beeScroll = Instance.new("ScrollingFrame")
	beeScroll.Size = UDim2.new(1, -16, 1, -106)
	beeScroll.Position = UDim2.new(0, 8, 0, 98)
	beeScroll.BackgroundTransparency = 1
	beeScroll.BorderSizePixel = 0
	beeScroll.ScrollBarThickness = 4
	beeScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	beeScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	beeScroll.Parent = leftPanel

	local beeListLayout = Instance.new("UIListLayout")
	beeListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	beeListLayout.Padding = UDim.new(0, 4)
	beeListLayout.Parent = beeScroll

	local function getCurrentHiveCounts()
		local counts = {}
		for _, cell in ipairs(snap.bees) do
			counts[cell.beeType] = (counts[cell.beeType] or 0) + 1
		end
		return counts
	end

	refreshBeeList = function()
		for _, ch in ipairs(beeScroll:GetChildren()) do
			if ch:IsA("Frame") then ch:Destroy() end
		end
		local ownedCounts = getCurrentHiveCounts()
		local maxCap = snap.unlockedSlots

		local order = 0
		for _, b in ipairs(allBees) do
			local matchSearch = (searchFilter == "") or b.name:lower():find(searchFilter:lower(), 1, true)
			local matchRarity = (rarityFilter == "All") or (b.rarity == rarityFilter)
			if matchSearch and matchRarity then
				order = order + 1
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -6, 0, 42)
				row.LayoutOrder = order
				row.BackgroundColor3 = (brushBee == b.name) and THEME.Hover or THEME.Card
				row.BorderSizePixel = 0
				row.Parent = beeScroll
				corner(row, 6)

				local icon = Instance.new("ImageLabel")
				icon.Size = UDim2.fromOffset(32, 32)
				icon.Position = UDim2.new(0, 5, 0.5, -16)
				icon.BackgroundTransparency = 1
				icon.Image = brushGifted and b.giftedIcon or b.icon
				icon.Parent = row

				local selectBtn = Instance.new("TextButton")
				selectBtn.Size = UDim2.new(1, -110, 1, 0)
				selectBtn.Position = UDim2.new(0, 42, 0, 0)
				selectBtn.BackgroundTransparency = 1
				selectBtn.Text = string.format("%s\nNow: %d", b.name, ownedCounts[b.name] or 0)
				selectBtn.Font = Enum.Font.GothamMedium
				selectBtn.TextSize = 11
				selectBtn.TextColor3 = THEME.Text
				selectBtn.TextXAlignment = Enum.TextXAlignment.Left
				selectBtn.Parent = row
				selectBtn.MouseButton1Click:Connect(function()
					brushBee = b.name
					refreshBeeList()
				end)

				local curEntry = cfg.TargetBees[b.name]
				local curTarget = type(curEntry) == "table" and (curEntry.count or 0) or (tonumber(curEntry) or 0)

				local minusBtn = Instance.new("TextButton")
				minusBtn.Size = UDim2.fromOffset(22, 24)
				minusBtn.Position = UDim2.new(1, -68, 0.5, -12)
				minusBtn.BackgroundColor3 = THEME.Input
				minusBtn.BorderSizePixel = 0
				minusBtn.Text = "-"
				minusBtn.Font = Enum.Font.GothamBold
				minusBtn.TextSize = 13
				minusBtn.TextColor3 = THEME.Text
				minusBtn.Parent = row
				corner(minusBtn, 4)

				local cntLbl = Instance.new("TextLabel")
				cntLbl.Size = UDim2.fromOffset(20, 24)
				cntLbl.Position = UDim2.new(1, -44, 0.5, -12)
				cntLbl.BackgroundTransparency = 1
				cntLbl.Text = tostring(curTarget)
				cntLbl.Font = Enum.Font.GothamBold
				cntLbl.TextSize = 12
				cntLbl.TextColor3 = (curTarget > 0) and THEME.Accent or THEME.Muted
				cntLbl.Parent = row

				local plusBtn = Instance.new("TextButton")
				plusBtn.Size = UDim2.fromOffset(22, 24)
				plusBtn.Position = UDim2.new(1, -22, 0.5, -12)
				plusBtn.BackgroundColor3 = THEME.Input
				plusBtn.BorderSizePixel = 0
				plusBtn.Text = "+"
				plusBtn.Font = Enum.Font.GothamBold
				plusBtn.TextSize = 13
				plusBtn.TextColor3 = THEME.Text
				plusBtn.Parent = row
				corner(plusBtn, 4)

				minusBtn.MouseButton1Click:Connect(function()
					local val = math.max(0, curTarget - 1)
					if val == 0 then
						cfg.TargetBees[b.name] = nil
					else
						cfg.TargetBees[b.name] = { count = val, gifted = brushGifted }
					end
					ctx.ConfigManager.ScheduleAutoSave()
					refreshBeeList()
					slotCounterLbl.Text = string.format("%d/%d", getTotalTargetCount(), maxCap)
				end)

				plusBtn.MouseButton1Click:Connect(function()
					if getTotalTargetCount() >= maxCap then return end
					cfg.TargetBees[b.name] = { count = curTarget + 1, gifted = brushGifted }
					ctx.ConfigManager.ScheduleAutoSave()
					refreshBeeList()
					slotCounterLbl.Text = string.format("%d/%d", getTotalTargetCount(), maxCap)
				end)
			end
		end
		slotCounterLbl.Text = string.format("%d/%d", getTotalTargetCount(), maxCap)
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		searchFilter = searchBox.Text
		refreshBeeList()
	end)

	-- ========================
	-- HIVE GRID RENDERING (5x10)
	-- ========================
	renderHiveGrid = function()
		for _, ch in ipairs(gridContainer:GetChildren()) do ch:Destroy() end
		snap = ctx.HiveData.GetHiveSnapshot()

		local cellMap = {}
		for _, c in ipairs(snap.bees) do
			cellMap[c.col .. ":" .. c.row] = c
		end

		local maxDisplay = (activeCenterTab == "Current") and snap.unlockedSlots or 50
		local shownCount = 0

		for row = 1, 10 do
			for col = 1, 5 do
				if shownCount >= maxDisplay then break end
				shownCount = shownCount + 1

				local key = "x" .. col .. ":y" .. row
				local cellData = cellMap[col .. ":" .. row]
				local planned = cfg.PlannedSlots[key]

				local displayBee, displayGifted, displayLvl, displayMutas
				if activeCenterTab == "Current" and cellData then
					displayBee = cellData.beeType
					displayGifted = cellData.gifted
					displayLvl = cellData.level
					displayMutas = cellData.mutas
				elseif activeCenterTab == "Planned" and planned then
					displayBee = planned.bee
					displayGifted = planned.gifted
				end

				local btn = Instance.new("TextButton")
				local xFrac = (col - 1) * 0.2
				-- Row 1 at bottom, Row 10 at top; even columns staggered slightly down
				local stagger = (col % 2 == 0) and 0.025 or 0
				local yFrac = (10 - row) * 0.095 + stagger
				btn.Size = UDim2.new(0.185, 0, 0.088, 0)
				btn.Position = UDim2.new(xFrac + 0.007, 0, yFrac, 0)

				local baseColor = displayGifted and Color3.fromRGB(58, 52, 34) or THEME.Card
				btn.BackgroundColor3 = baseColor
				btn.BorderSizePixel = 0
				btn.Text = displayBee and "" or tostring(shownCount)
				btn.Font = Enum.Font.Gotham
				btn.TextSize = 10
				btn.TextColor3 = THEME.Muted
				btn.Parent = gridContainer
				corner(btn, 6)

				if displayBee then
					local img = Instance.new("ImageLabel")
					img.Size = UDim2.new(0.75, 0, 0.75, 0)
					img.Position = UDim2.new(0.125, 0, 0.08, 0)
					img.BackgroundTransparency = 1
					img.Image = ctx.HiveData.GetBeeIcon(displayBee, displayGifted)
					img.Parent = btn

					if displayLvl then
						local lvlLbl = Instance.new("TextLabel")
						lvlLbl.Size = UDim2.new(0.5, 0, 0.3, 0)
						lvlLbl.Position = UDim2.new(0.05, 0, 0.68, 0)
						lvlLbl.BackgroundTransparency = 1
						lvlLbl.Text = tostring(displayLvl)
						lvlLbl.Font = Enum.Font.GothamBold
						lvlLbl.TextSize = 9
						lvlLbl.TextColor3 = THEME.Text
						lvlLbl.TextXAlignment = Enum.TextXAlignment.Left
						lvlLbl.Parent = btn
					end

					if displayMutas and next(displayMutas) ~= nil then
						local mutDot = Instance.new("TextLabel")
						mutDot.Size = UDim2.new(0.35, 0, 0.3, 0)
						mutDot.Position = UDim2.new(0.62, 0, 0.04, 0)
						mutDot.BackgroundTransparency = 1
						mutDot.Text = "M"
						mutDot.Font = Enum.Font.GothamBold
						mutDot.TextSize = 9
						mutDot.TextColor3 = THEME.Success
						mutDot.Parent = btn
					end
				end

				btn.MouseEnter:Connect(function()
					btn.BackgroundColor3 = THEME.Hover
					if activeCenterTab == "Current" then
						if cellData then
							hoverInfoLbl.Text = string.format("[%s] %s | Lvl %d | %s | Mut: %s",
								key, cellData.beeType, cellData.level, cellData.gifted and "Gifted" or "Normal", formatMutas(cellData.mutas))
						else
							hoverInfoLbl.Text = "[" .. key .. "] Empty unlocked slot"
						end
					else
						hoverInfoLbl.Text = "[" .. key .. "] Planned: " .. (planned and (planned.bee .. (planned.gifted and " (Gifted)" or "")) or "Empty (Click to place " .. brushBee .. ")")
					end
				end)

				btn.MouseLeave:Connect(function()
					btn.BackgroundColor3 = baseColor
				end)

				if activeCenterTab == "Planned" then
					btn.MouseButton1Click:Connect(function()
						cfg.PlannedSlots[key] = { bee = brushBee, gifted = brushGifted }
						ctx.ConfigManager.ScheduleAutoSave()
						renderHiveGrid()
					end)
					btn.MouseButton2Click:Connect(function()
						cfg.PlannedSlots[key] = nil
						ctx.ConfigManager.ScheduleAutoSave()
						renderHiveGrid()
					end)
				end
			end
		end
	end

	curTabBtn.MouseButton1Click:Connect(function()
		activeCenterTab = "Current"
		curTabBtn.BackgroundColor3, curTabBtn.TextColor3 = THEME.Card, THEME.Accent
		planTabBtn.BackgroundColor3, planTabBtn.TextColor3 = THEME.Input, THEME.Muted
		planControls.Visible = false
		renderHiveGrid()
	end)

	planTabBtn.MouseButton1Click:Connect(function()
		activeCenterTab = "Planned"
		planTabBtn.BackgroundColor3, planTabBtn.TextColor3 = THEME.Card, THEME.Accent
		curTabBtn.BackgroundColor3, curTabBtn.TextColor3 = THEME.Input, THEME.Muted
		planControls.Visible = true
		renderHiveGrid()
	end)

	-- Planned Build bottom buttons
	local function makePlanBtn(txt, xPos, wScale, cb)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(wScale, 0, 1, 0)
		b.Position = UDim2.new(xPos, 0, 0, 0)
		b.BackgroundColor3 = THEME.Card
		b.BorderSizePixel = 0
		b.Text = txt
		b.Font = Enum.Font.GothamMedium
		b.TextSize = 10
		b.TextColor3 = THEME.Text
		b.Parent = planControls
		corner(b, 5)
		b.MouseButton1Click:Connect(cb)
	end

	makePlanBtn("Copy Current", 0, 0.32, function()
		table.clear(cfg.PlannedSlots)
		for _, c in ipairs(snap.bees) do
			cfg.PlannedSlots["x" .. c.col .. ":y" .. c.row] = { bee = c.beeType, gifted = c.gifted }
		end
		ctx.ConfigManager.ScheduleAutoSave()
		renderHiveGrid()
	end)
	makePlanBtn("Clear Plan", 0.34, 0.30, function()
		table.clear(cfg.PlannedSlots)
		ctx.ConfigManager.ScheduleAutoSave()
		renderHiveGrid()
	end)
	makePlanBtn("Apply -> Target", 0.66, 0.34, function()
		table.clear(cfg.TargetBees)
		for _, p in pairs(cfg.PlannedSlots) do
			local cur = cfg.TargetBees[p.bee]
			local cnt = (cur and cur.count or 0) + 1
			cfg.TargetBees[p.bee] = { count = cnt, gifted = (cur and cur.gifted) or p.gifted }
		end
		ctx.ConfigManager.ScheduleAutoSave()
		refreshBeeList()
	end)

	-- ========================
	-- RIGHT PANEL (Rules & Sacrifice)
	-- ========================
	local rOrder = 0
	local function nextROrder() rOrder += 1 return rOrder end

	local function addMultiDropdown(titleText, items, mapTable)
		local open = false
		local wrap = Instance.new("Frame")
		wrap.Size = UDim2.new(1, 0, 0, 32)
		wrap.LayoutOrder = nextROrder()
		wrap.BackgroundTransparency = 1
		wrap.ClipsDescendants = true
		wrap.Parent = rightPanel

		local hdr = Instance.new("TextButton")
		hdr.Size = UDim2.new(1, 0, 0, 32)
		hdr.BackgroundColor3 = THEME.Card
		hdr.BorderSizePixel = 0
		hdr.Text = titleText .. " (Click)"
		hdr.Font = Enum.Font.GothamMedium
		hdr.TextSize = 12
		hdr.TextColor3 = THEME.Text
		hdr.Parent = wrap
		corner(hdr, 6)

		local listH = math.min(#items * 26 + 6, 140)
		local sc = Instance.new("ScrollingFrame")
		sc.Size = UDim2.new(1, 0, 0, listH)
		sc.Position = UDim2.new(0, 0, 0, 35)
		sc.BackgroundColor3 = THEME.Input
		sc.BorderSizePixel = 0
		sc.ScrollBarThickness = 4
		sc.CanvasSize = UDim2.new(0, 0, 0, #items * 26 + 6)
		sc.Visible = false
		sc.Parent = wrap
		corner(sc, 6)

		local l = Instance.new("UIListLayout")
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Padding = UDim.new(0, 2)
		l.Parent = sc

		hdr.MouseButton1Click:Connect(function()
			open = not open
			sc.Visible = open
			wrap.Size = open and UDim2.new(1, 0, 0, 36 + listH) or UDim2.new(1, 0, 0, 32)
		end)

		for i, itemName in ipairs(items) do
			local ob = Instance.new("TextButton")
			ob.Size = UDim2.new(1, -6, 0, 24)
			ob.LayoutOrder = i
			ob.BackgroundColor3 = mapTable[itemName] and THEME.Success or THEME.Card
			ob.BorderSizePixel = 0
			ob.Text = itemName
			ob.Font = Enum.Font.Gotham
			ob.TextSize = 11
			ob.TextColor3 = THEME.Text
			ob.Parent = sc
			corner(ob, 4)

			ob.MouseButton1Click:Connect(function()
				mapTable[itemName] = not mapTable[itemName] or nil
				ob.BackgroundColor3 = mapTable[itemName] and THEME.Success or THEME.Card
				ctx.ConfigManager.ScheduleAutoSave()
			end)
		end
	end

	-- Jelly selector
	local jellyBtn = Instance.new("TextButton")
	jellyBtn.Size = UDim2.new(1, 0, 0, 32)
	jellyBtn.LayoutOrder = nextROrder()
	jellyBtn.BackgroundColor3 = THEME.Card
	jellyBtn.BorderSizePixel = 0
	jellyBtn.Text = "Roll With: " .. (cfg.EggType or "RoyalJelly")
	jellyBtn.Font = Enum.Font.GothamBold
	jellyBtn.TextSize = 12
	jellyBtn.TextColor3 = THEME.Accent
	jellyBtn.Parent = rightPanel
	corner(jellyBtn, 6)
	jellyBtn.MouseButton1Click:Connect(function()
		cfg.EggType = (cfg.EggType == "RoyalJelly") and "StarJelly" or "RoyalJelly"
		jellyBtn.Text = "Roll With: " .. cfg.EggType
		ctx.ConfigManager.ScheduleAutoSave()
	end)

	-- Never Skip Gifted
	local nsgBtn = Instance.new("TextButton")
	nsgBtn.Size = UDim2.new(1, 0, 0, 32)
	nsgBtn.LayoutOrder = nextROrder()
	nsgBtn.BackgroundColor3 = cfg.NeverSkipGifted and THEME.Success or THEME.Card
	nsgBtn.BorderSizePixel = 0
	nsgBtn.Text = "Never Skip Gifted: " .. (cfg.NeverSkipGifted and "ON" or "OFF")
	nsgBtn.Font = Enum.Font.GothamMedium
	nsgBtn.TextSize = 12
	nsgBtn.TextColor3 = THEME.Text
	nsgBtn.Parent = rightPanel
	corner(nsgBtn, 6)
	nsgBtn.MouseButton1Click:Connect(function()
		cfg.NeverSkipGifted = not cfg.NeverSkipGifted
		nsgBtn.BackgroundColor3 = cfg.NeverSkipGifted and THEME.Success or THEME.Card
		nsgBtn.Text = "Never Skip Gifted: " .. (cfg.NeverSkipGifted and "ON" or "OFF")
		ctx.ConfigManager.ScheduleAutoSave()
	end)

	local beeNames = {}
	for _, b in ipairs(allBees) do table.insert(beeNames, b.name) end
	addMultiDropdown("Never Skip Bees", beeNames, cfg.NeverSkipBees)
	addMultiDropdown("Never Skip Rarities", { "Common", "Rare", "Epic", "Legendary", "Mythic", "Event" }, cfg.NeverSkipRarities)

	-- Sacrifice Priority Section
	local sacLbl = Instance.new("TextLabel")
	sacLbl.Size = UDim2.new(1, 0, 0, 22)
	sacLbl.LayoutOrder = nextROrder()
	sacLbl.BackgroundTransparency = 1
	sacLbl.Text = "Sacrifice Priority (1st -> Last):"
	sacLbl.Font = Enum.Font.GothamBold
	sacLbl.TextSize = 11
	sacLbl.TextColor3 = THEME.Muted
	sacLbl.TextXAlignment = Enum.TextXAlignment.Left
	sacLbl.Parent = rightPanel

	local sacListLbl = Instance.new("TextLabel")
	sacListLbl.Size = UDim2.new(1, 0, 0, 48)
	sacListLbl.LayoutOrder = nextROrder()
	sacListLbl.BackgroundColor3 = THEME.Input
	sacListLbl.TextWrapped = true
	sacListLbl.Font = Enum.Font.Gotham
	sacListLbl.TextSize = 11
	sacListLbl.TextColor3 = THEME.Text
	sacListLbl.Parent = rightPanel
	corner(sacListLbl, 6)

	local function refreshSacLabel()
		if #cfg.SacrificePriority == 0 then
			sacListLbl.Text = "Empty (select bee on left, click Add)"
		else
			local parts = {}
			for i, name in ipairs(cfg.SacrificePriority) do
				table.insert(parts, i .. ". " .. name)
			end
			sacListLbl.Text = table.concat(parts, " -> ")
		end
	end
	refreshSacLabel()

	local sacBtnRow = Instance.new("Frame")
	sacBtnRow.Size = UDim2.new(1, 0, 0, 28)
	sacBtnRow.LayoutOrder = nextROrder()
	sacBtnRow.BackgroundTransparency = 1
	sacBtnRow.Parent = rightPanel

	local addSacBtn = Instance.new("TextButton")
	addSacBtn.Size = UDim2.new(0.49, 0, 1, 0)
	addSacBtn.BackgroundColor3 = THEME.Card
	addSacBtn.BorderSizePixel = 0
	addSacBtn.Text = "+ Add Selected"
	addSacBtn.Font = Enum.Font.GothamMedium
	addSacBtn.TextSize = 11
	addSacBtn.TextColor3 = THEME.Text
	addSacBtn.Parent = sacBtnRow
	corner(addSacBtn, 5)
	addSacBtn.MouseButton1Click:Connect(function()
		for _, ex in ipairs(cfg.SacrificePriority) do
			if ex == brushBee then return end
		end
		table.insert(cfg.SacrificePriority, brushBee)
		refreshSacLabel()
		ctx.ConfigManager.ScheduleAutoSave()
	end)

	local clrSacBtn = Instance.new("TextButton")
	clrSacBtn.Size = UDim2.new(0.49, 0, 1, 0)
	clrSacBtn.Position = UDim2.new(0.51, 0, 0, 0)
	clrSacBtn.BackgroundColor3 = THEME.Card
	clrSacBtn.BorderSizePixel = 0
	clrSacBtn.Text = "Clear Priority"
	clrSacBtn.Font = Enum.Font.GothamMedium
	clrSacBtn.TextSize = 11
	clrSacBtn.TextColor3 = THEME.Danger
	clrSacBtn.Parent = sacBtnRow
	corner(clrSacBtn, 5)
	clrSacBtn.MouseButton1Click:Connect(function()
		table.clear(cfg.SacrificePriority)
		refreshSacLabel()
		ctx.ConfigManager.ScheduleAutoSave()
	end)

	-- Start / Stop & Status
	local statusLbl = Instance.new("TextLabel")
	statusLbl.Size = UDim2.new(1, 0, 0, 26)
	statusLbl.LayoutOrder = nextROrder()
	statusLbl.BackgroundColor3 = THEME.Input
	statusLbl.Text = "Status: " .. ctx.AutoHiveBuilder.Status
	statusLbl.Font = Enum.Font.Gotham
	statusLbl.TextSize = 11
	statusLbl.TextColor3 = THEME.Accent
	statusLbl.Parent = rightPanel
	corner(statusLbl, 5)

	ctx.AutoHiveBuilder.OnStatusChanged = function(msg)
		if statusLbl and statusLbl.Parent then
			statusLbl.Text = "Status: " .. msg
		end
		renderHiveGrid()
		refreshBeeList()
	end

	local startBtn = Instance.new("TextButton")
	startBtn.Size = UDim2.new(1, 0, 0, 32)
	startBtn.LayoutOrder = nextROrder()
	startBtn.BackgroundColor3 = THEME.Success
	startBtn.BorderSizePixel = 0
	startBtn.Text = "Start Auto Builder"
	startBtn.Font = Enum.Font.GothamBold
	startBtn.TextSize = 12
	startBtn.TextColor3 = THEME.Text
	startBtn.Parent = rightPanel
	corner(startBtn, 6)
	startBtn.MouseButton1Click:Connect(function() ctx.AutoHiveBuilder.Start() end)

	local stopBtn = Instance.new("TextButton")
	stopBtn.Size = UDim2.new(1, 0, 0, 32)
	stopBtn.LayoutOrder = nextROrder()
	stopBtn.BackgroundColor3 = THEME.Danger
	stopBtn.BorderSizePixel = 0
	stopBtn.Text = "Stop Auto Builder"
	stopBtn.Font = Enum.Font.GothamBold
	stopBtn.TextSize = 12
	stopBtn.TextColor3 = THEME.Text
	stopBtn.Parent = rightPanel
	corner(stopBtn, 6)
	stopBtn.MouseButton1Click:Connect(function() ctx.AutoHiveBuilder.Stop() end)

	refreshBeeList()
	renderHiveGrid()
end

function HiveBuilderWindow.Destroy()
	if builderGui then
		pcall(function() builderGui:Destroy() end)
		builderGui = nil
	end
end

return HiveBuilderWindow
