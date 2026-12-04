local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local Interface = {}
local rootGui = nil

local THEME = {
	Bg       = Color3.fromRGB(20, 22, 28),
	Sidebar  = Color3.fromRGB(26, 29, 37),
	Card     = Color3.fromRGB(32, 36, 46),
	Accent   = Color3.fromRGB(245, 185, 66),
	Text     = Color3.fromRGB(238, 240, 245),
	Muted    = Color3.fromRGB(145, 152, 168),
	Success  = Color3.fromRGB(72, 199, 116),
	Danger   = Color3.fromRGB(224, 82, 82),
}

local function makeCorner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = parent
end

local function makeDraggable(handle, target)
	local dragging, dragStart, startPos
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = input.Position - dragStart
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end)
end

local function addButton(parent, text, callback, color)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
	btn.BackgroundColor3 = color or THEME.Card
	btn.Text = text
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 13
	btn.TextColor3 = THEME.Text
	btn.AutoButtonColor = true
	btn.Parent = parent
	makeCorner(btn, 6)
	btn.MouseButton1Click:Connect(function()
		task.spawn(callback)
	end)
	return btn
end

local function addToggle(parent, text, default, onChanged)
	local state = default == true
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
	btn.BackgroundColor3 = THEME.Card
	btn.Text = ""
	btn.Parent = parent
	makeCorner(btn, 6)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -55, 1, 0)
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
	pill.BackgroundColor3 = state and THEME.Success or THEME.Muted
	pill.Parent = btn
	makeCorner(pill, 9)

	btn.MouseButton1Click:Connect(function()
		state = not state
		pill.BackgroundColor3 = state and THEME.Success or THEME.Muted
		task.spawn(onChanged, state)
	end)
	return btn
end

function Interface.Build(ctx)
	Interface.Destroy()

	local gui = Instance.new("ScreenGui")
	gui.Name = "BSS_Suite_UI"
	gui.ResetOnSpawn = false
	gui.Parent = (typeof(gethui) == "function" and gethui()) or CoreGui
	rootGui = gui

	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 560, 0, 380)
	main.Position = UDim2.new(0.5, -280, 0.5, -190)
	main.BackgroundColor3 = THEME.Bg
	main.BorderSizePixel = 0
	main.Parent = gui
	makeCorner(main, 10)

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 40)
	header.BackgroundColor3 = THEME.Sidebar
	header.BorderSizePixel = 0
	header.Parent = main
	makeCorner(header, 10)
	makeDraggable(header, main)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -90, 1, 0)
	title.Position = UDim2.new(0, 14, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "BSS Suite  •  Potassium"
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextColor3 = THEME.Accent
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	local unloadBtn = Instance.new("TextButton")
	unloadBtn.Size = UDim2.new(0, 68, 0, 24)
	unloadBtn.Position = UDim2.new(1, -76, 0.5, -12)
	unloadBtn.BackgroundColor3 = THEME.Danger
	unloadBtn.Text = "Unload"
	unloadBtn.Font = Enum.Font.GothamBold
	unloadBtn.TextSize = 11
	unloadBtn.TextColor3 = THEME.Text
	unloadBtn.Parent = header
	makeCorner(unloadBtn, 6)
	unloadBtn.MouseButton1Click:Connect(ctx.Unload)

	local sidebar = Instance.new("Frame")
	sidebar.Size = UDim2.new(0, 145, 1, -48)
	sidebar.Position = UDim2.new(0, 8, 0, 44)
	sidebar.BackgroundColor3 = THEME.Sidebar
	sidebar.Parent = main
	makeCorner(sidebar, 8)

	local sideList = Instance.new("UIListLayout")
	sideList.Padding = UDim.new(0, 4)
	sideList.Parent = sidebar
	local sidePad = Instance.new("UIPadding")
	sidePad.PaddingTop = UDim.new(0, 6)
	sidePad.PaddingLeft = UDim.new(0, 6)
	sidePad.PaddingRight = UDim.new(0, 6)
	sidePad.Parent = sidebar

	local container = Instance.new("Frame")
	container.Size = UDim2.new(1, -169, 1, -48)
	container.Position = UDim2.new(0, 161, 0, 44)
	container.BackgroundTransparency = 1
	container.Parent = main

	local pages = {}
	local function createTab(name)
		local page = Instance.new("ScrollingFrame")
		page.Size = UDim2.new(1, 0, 1, 0)
		page.BackgroundTransparency = 1
		page.ScrollBarThickness = 4
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.CanvasSize = UDim2.new(0, 0, 0, 0)
		page.Visible = false
		page.Parent = container

		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 6)
		list.Parent = page

		pages[name] = page

		local tabBtn = Instance.new("TextButton")
		tabBtn.Size = UDim2.new(1, 0, 0, 32)
		tabBtn.BackgroundColor3 = THEME.Card
		tabBtn.Text = name
		tabBtn.Font = Enum.Font.GothamMedium
		tabBtn.TextSize = 12
		tabBtn.TextColor3 = THEME.Text
		tabBtn.Parent = sidebar
		makeCorner(tabBtn, 6)

		tabBtn.MouseButton1Click:Connect(function()
			for _, p in pairs(pages) do p.Visible = false end
			page.Visible = true
		end)
		return page
	end

	-- 1. Teleport (Tween)
	local tpTab = createTab("Teleport")
	addButton(tpTab, "Cancel Active Tween", function() ctx.Tween.Cancel() end, THEME.Danger)
	for _, key in ipairs(ctx.Teleport.OrderedKeys) do
		addButton(tpTab, "Tween -> " .. key, function() ctx.Teleport.To(key) end)
	end

	-- 2. Hive Level Up
	local feedTab = createTab("Hive Level Up")
	addButton(feedTab, "Print Hive Snapshot (F9)", function()
		local s = ctx.HiveData.GetHiveSnapshot()
		print(string.format("[Hive] Bees: %d/%d | Treats: %d | Mult: x%.2f", #s.bees, s.unlockedSlots, s.treats, s.treatBondMult))
	end)
	addButton(feedTab, "Feed All Evenly (Start)", function() ctx.HiveLevelUp.FeedAllEvenly() end, THEME.Success)
	addButton(feedTab, "Stop Feeding", function() ctx.HiveLevelUp.Stop() end, THEME.Danger)

	-- 3. Auto Hive Builder
	local builderTab = createTab("Hive Builder")
	addToggle(builderTab, "Protect Gifted Bees", ctx.Config.AutoHiveBuilder.ProtectGifted, function(v)
		ctx.Config.AutoHiveBuilder.ProtectGifted = v
	end)
	addButton(builderTab, "Start Auto Builder", function() ctx.AutoHiveBuilder.Start() end, THEME.Success)
	addButton(builderTab, "Stop Auto Builder", function() ctx.AutoHiveBuilder.Stop() end, THEME.Danger)

	-- 4. Sticker Stack
	local stickerTab = createTab("Sticker Stack")
	addButton(stickerTab, "Print Stacked Count (F9)", function()
		local c = 0
		for _ in pairs(ctx.StickerStack.GetStackedSet()) do c = c + 1 end
		print("[StickerStack] Total stacked:", c)
	end)
	addButton(stickerTab, "Tween -> Sticker Stack", function() ctx.Teleport.To("Sticker Stack") end)

	-- 5. Auto Amulet
	local amuletTab = createTab("Amulets")
	addToggle(amuletTab, "Enable Auto Amulet Watcher", ctx.Config.AutoAmulet.Enabled, function(v)
		ctx.Config.AutoAmulet.Enabled = v
		if v then ctx.AutoAmulet.Start() else ctx.AutoAmulet.Stop() end
	end)
	addToggle(amuletTab, "Dry Run (Log Only)", ctx.Config.AutoAmulet.DryRun, function(v)
		ctx.Config.AutoAmulet.DryRun = v
	end)

	-- Open first tab by default
	tpTab.Visible = true
end

function Interface.Destroy()
	if rootGui then
		pcall(function() rootGui:Destroy() end)
		rootGui = nil
	end
end

return Interface