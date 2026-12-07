local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local HiveBuilderWindow = {}
local builderGui = nil

local THEME = {
	Bg       = Color3.fromRGB(22, 24, 30),
	Surface  = Color3.fromRGB(28, 31, 39),
	Card     = Color3.fromRGB(35, 39, 49),
	Hover      = Color3.fromRGB(52, 58, 74),
	Input      = Color3.fromRGB(25, 28, 35),
	HexFill    = Color3.fromRGB(54, 56, 66),
	LockedFill = Color3.fromRGB(34, 36, 44),
	Accent     = Color3.fromRGB(196, 167, 114),
	Gifted     = Color3.fromRGB(246, 214, 44),
	Text       = Color3.fromRGB(214, 219, 230),
	Muted      = Color3.fromRGB(134, 142, 160),
	Success    = Color3.fromRGB(98, 168, 132),
	Danger     = Color3.fromRGB(184, 96, 98),
}

local HEX_FILL_ASSET   = "rbxassetid://126723713217872"
local HEX_GIFTED_ASSET = "rbxassetid://73543108694776"
local HEX_NORMAL_ASSET = "rbxassetid://108592626787854"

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

-- Pure image-based flat-top hexagon cell (zero rotated frames)
local function createHexCell(parent, cx, cy, hexH, fillColor)
	local outerW = math.round(hexH * 1.1547)
	local container = Instance.new("Frame")
	container.Size = UDim2.fromOffset(outerW, hexH)
	container.Position = UDim2.fromOffset(cx, cy)
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.BackgroundTransparency = 1
	container.Parent = parent

	local fillImg = Instance.new("ImageLabel")
	fillImg.Size = UDim2.fromScale(0.9, 0.9)
	fillImg.Position = UDim2.fromScale(0.5, 0.5)
	fillImg.AnchorPoint = Vector2.new(0.5, 0.5)
	fillImg.BackgroundTransparency = 1
	fillImg.ScaleType = Enum.ScaleType.Stretch
	fillImg.Image = HEX_FILL_ASSET
	fillImg.ImageColor3 = fillColor
	fillImg.ZIndex = 1
	fillImg.Parent = container

	local borderImg = Instance.new("ImageLabel")
	borderImg.Size = UDim2.fromScale(1, 1)
	borderImg.BackgroundTransparency = 1
	borderImg.ScaleType = Enum.ScaleType.Stretch
	borderImg.Image = HEX_NORMAL_ASSET
	borderImg.ImageColor3 = Color3.new(1, 1, 1)
	borderImg.ZIndex = 3
	borderImg.Parent = container

	local hitbox = Instance.new("TextButton")
	hitbox.Size = UDim2.fromOffset(32, 32)
	hitbox.Position = UDim2.fromScale(0.5, 0.5)
	hitbox.AnchorPoint = Vector2.new(0.5, 0.5)
	hitbox.BackgroundTransparency = 1
	hitbox.Text = ""
	hitbox.ZIndex = 6
	hitbox.Parent = container

	local function setVisual(newFill, borderAsset, imgColor, imgTrans)
		fillImg.ImageColor3 = newFill
		borderImg.Image = borderAsset or HEX_NORMAL_ASSET
		borderImg.ImageColor3 = imgColor or Color3.new(1, 1, 1)
		borderImg.ImageTransparency = imgTrans or 0
	end

	return container, hitbox, setVisual
end

function HiveBuilderWindow.Open(ctx)
	if builderGui then
		builderGui.Enabled = true
		return
	end

	local cfg = ctx.Config.AutoHiveBuilder
	cfg.TargetBees = cfg.TargetBees or {}
	cfg.PlannedMilestones = cfg.PlannedMilestones or {}
	cfg.KeepGiftedDupes = cfg.KeepGiftedDupes or {}
	cfg.NeverSkipBees = cfg.NeverSkipBees or {}
	cfg.NeverSkipRarities = cfg.NeverSkipRarities or {}
	cfg.SacrificePriority = cfg.SacrificePriority or {}
	cfg.EventGiftOrder = cfg.EventGiftOrder or {}

	local allBees = ctx.HiveData.GetAllBees()
	local snap = ctx.HiveData.GetHiveSnapshot()

	local brushBee = allBees[1] and allBees[1].name or "Basic"
	local brushGifted = false
	local searchFilter = ""
	local rarityFilter = "All"

	local gui = Instance.new("ScreenGui")
	gui.Name = "BSS_HiveBuilder_UI"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
	gui.Parent = (typeof(gethui) == "function" and gethui()) or CoreGui
	builderGui = gui

	local main = Instance.new("Frame")
	main.Size = UDim2.fromOffset(820, 536)
	main.Position = UDim2.new(0.5, -410, 0.5, -268)
	main.BackgroundColor3 = THEME.Bg
	main.BorderSizePixel = 0
	main.Parent = gui
	corner(main, 8)

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 34)
	header.BackgroundColor3 = THEME.Surface
	header.BorderSizePixel = 0
	header.Parent = main
	corner(header, 8)
	makeDraggable(ctx, header, main)

	local hTitle = Instance.new("TextLabel")
	hTitle.Size = UDim2.new(1, -80, 1, 0)
	hTitle.Position = UDim2.new(0, 12, 0, 0)
	hTitle.BackgroundTransparency = 1
	hTitle.Text = "Hive Builder"
	hTitle.Font = Enum.Font.GothamBold
	hTitle.TextSize = 13
	hTitle.TextColor3 = THEME.Accent
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(52, 22)
	closeBtn.Position = UDim2.new(1, -58, 0.5, -11)
	closeBtn.BackgroundColor3 = THEME.Danger
	closeBtn.BorderSizePixel = 0
	closeBtn.Text = "Close"
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 11
	closeBtn.TextColor3 = THEME.Text
	closeBtn.Parent = header
	corner(closeBtn, 5)
	closeBtn.MouseButton1Click:Connect(function() gui.Enabled = false end)

	-- 3 Compact Panels: Left (252) | Center (256) | Right (244)
	local leftPanel = Instance.new("Frame")
	leftPanel.Size = UDim2.new(0, 252, 1, -46)
	leftPanel.Position = UDim2.new(0, 8, 0, 40)
	leftPanel.BackgroundColor3 = THEME.Surface
	leftPanel.BorderSizePixel = 0
	leftPanel.Parent = main
	corner(leftPanel, 6)

	local centerPanel = Instance.new("Frame")
	centerPanel.Size = UDim2.new(0, 276, 1, -46)
	centerPanel.Position = UDim2.new(0, 266, 0, 40)
	centerPanel.BackgroundColor3 = THEME.Surface
	centerPanel.BorderSizePixel = 0
	centerPanel.Parent = main
	corner(centerPanel, 6)

	local rightPanel = Instance.new("ScrollingFrame")
	rightPanel.Size = UDim2.new(0, 264, 1, -46)
	rightPanel.Position = UDim2.new(0, 548, 0, 40)
	rightPanel.BackgroundColor3 = THEME.Surface
	rightPanel.BorderSizePixel = 0
	rightPanel.ScrollBarThickness = 3
	rightPanel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rightPanel.CanvasSize = UDim2.new(0, 0, 0, 0)
	rightPanel.Parent = main
	corner(rightPanel, 6)

	local rLayout = Instance.new("UIListLayout")
	rLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rLayout.Padding = UDim.new(0, 5)
	rLayout.Parent = rightPanel
	local rPad = Instance.new("UIPadding")
	rPad.PaddingTop, rPad.PaddingLeft, rPad.PaddingRight, rPad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8)
	rPad.Parent = rightPanel

	-- ========================
	-- CENTER PANEL (Current Hive & Planned Milestones)
	-- ========================
	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, -12, 0, 24)
	topBar.Position = UDim2.new(0, 6, 0, 6)
	topBar.BackgroundTransparency = 1
	topBar.Parent = centerPanel

	local curTabBtn = Instance.new("TextButton")
	curTabBtn.Size = UDim2.new(0.333, -2, 1, 0)
	curTabBtn.BackgroundColor3 = THEME.Card
	curTabBtn.BorderSizePixel = 0
	curTabBtn.Text = "Current"
	curTabBtn.Font = Enum.Font.GothamBold
	curTabBtn.TextSize = 11
	curTabBtn.TextColor3 = THEME.Accent
	curTabBtn.Parent = topBar
	corner(curTabBtn, 4)

	local planTabBtn = Instance.new("TextButton")
	planTabBtn.Size = UDim2.new(0.334, -4, 1, 0)
	planTabBtn.Position = UDim2.new(0.333, 2, 0, 0)
	planTabBtn.BackgroundColor3 = THEME.Input
	planTabBtn.BorderSizePixel = 0
	planTabBtn.Text = "Planned"
	planTabBtn.Font = Enum.Font.GothamBold
	planTabBtn.TextSize = 11
	planTabBtn.TextColor3 = THEME.Muted
	planTabBtn.Parent = topBar
	corner(planTabBtn, 4)

	local giftTabBtn = Instance.new("TextButton")
	giftTabBtn.Size = UDim2.new(0.333, -2, 1, 0)
	giftTabBtn.Position = UDim2.new(0.667, 2, 0, 0)
	giftTabBtn.BackgroundColor3 = THEME.Input
	giftTabBtn.BorderSizePixel = 0
	giftTabBtn.Text = "Gift Order"
	giftTabBtn.Font = Enum.Font.GothamBold
	giftTabBtn.TextSize = 11
	giftTabBtn.TextColor3 = THEME.Muted
	giftTabBtn.Parent = topBar
	corner(giftTabBtn, 4)

	local hoverInfoLbl = Instance.new("TextLabel")
	hoverInfoLbl.Size = UDim2.new(1, -60, 0, 22)
	hoverInfoLbl.Position = UDim2.new(0, 6, 0, 34)
	hoverInfoLbl.BackgroundColor3 = THEME.Input
	hoverInfoLbl.BorderSizePixel = 0
	hoverInfoLbl.Text = "Hover a cell to inspect"
	hoverInfoLbl.Font = Enum.Font.Gotham
	hoverInfoLbl.TextSize = 10
	hoverInfoLbl.TextColor3 = THEME.Muted
	hoverInfoLbl.TextXAlignment = Enum.TextXAlignment.Left
	hoverInfoLbl.TextTruncate = Enum.TextTruncate.AtEnd
	hoverInfoLbl.Parent = centerPanel
	corner(hoverInfoLbl, 4)
	local hiPad = Instance.new("UIPadding")
	hiPad.PaddingLeft, hiPad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
	hiPad.Parent = hoverInfoLbl

	local slotCounterLbl = Instance.new("TextLabel")
	slotCounterLbl.Size = UDim2.new(0, 44, 0, 22)
	slotCounterLbl.Position = UDim2.new(1, -50, 0, 34)
	slotCounterLbl.BackgroundColor3 = THEME.Input
	slotCounterLbl.BorderSizePixel = 0
	slotCounterLbl.Font = Enum.Font.GothamBold
	slotCounterLbl.TextSize = 10
	slotCounterLbl.TextColor3 = THEME.Text
	slotCounterLbl.Parent = centerPanel
	corner(slotCounterLbl, 4)

	local hiveBoard = Instance.new("Frame")
	hiveBoard.Size = UDim2.fromOffset(204, 426)
	hiveBoard.Position = UDim2.new(0.5, -102, 0, 58)
	hiveBoard.BackgroundColor3 = THEME.Input
	hiveBoard.BorderSizePixel = 0
	hiveBoard.Parent = centerPanel
	corner(hiveBoard, 8)

	local plannedPanel = Instance.new("ScrollingFrame")
	plannedPanel.Size = UDim2.fromOffset(264, 424)
	plannedPanel.Position = UDim2.new(0.5, -132, 0, 60)
	plannedPanel.BackgroundColor3 = THEME.Input
	plannedPanel.BorderSizePixel = 0
	plannedPanel.ScrollBarThickness = 3
	plannedPanel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	plannedPanel.CanvasSize = UDim2.new(0, 0, 0, 0)
	plannedPanel.Visible = false
	plannedPanel.Parent = centerPanel
	corner(plannedPanel, 6)

	local pLayout = Instance.new("UIListLayout")
	pLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pLayout.Padding = UDim.new(0, 5)
	pLayout.Parent = plannedPanel
	local pPad = Instance.new("UIPadding")
	pPad.PaddingTop, pPad.PaddingLeft, pPad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6)
	pPad.Parent = plannedPanel

	local draftAtBees = 26
	local draftAction = "Replace"
	local draftFromBee, draftFromGifted = "Basic", false
	local draftToBee, draftToGifted = "Precise", false

	local atRow = Instance.new("Frame")
	atRow.Size = UDim2.new(1, 0, 0, 24)
	atRow.LayoutOrder = 1
	atRow.BackgroundTransparency = 1
	atRow.Parent = plannedPanel

	local atLbl = Instance.new("TextLabel")
	atLbl.Size = UDim2.new(0.62, 0, 1, 0)
	atLbl.BackgroundTransparency = 1
	atLbl.Text = "When hive reaches (bees):"
	atLbl.Font = Enum.Font.GothamMedium
	atLbl.TextSize = 10
	atLbl.TextColor3 = THEME.Muted
	atLbl.TextXAlignment = Enum.TextXAlignment.Left
	atLbl.Parent = atRow

	local atBox = Instance.new("TextBox")
	atBox.Size = UDim2.new(0.38, 0, 1, 0)
	atBox.Position = UDim2.new(0.62, 0, 0, 0)
	atBox.BackgroundColor3 = THEME.Card
	atBox.BorderSizePixel = 0
	atBox.Text = "26"
	atBox.PlaceholderText = "26"
	atBox.Font = Enum.Font.GothamBold
	atBox.TextSize = 11
	atBox.TextColor3 = THEME.Text
	atBox.Parent = atRow
	corner(atBox, 4)
	atBox:GetPropertyChangedSignal("Text"):Connect(function()
		draftAtBees = tonumber(atBox.Text) or 26
	end)

	local actBtn = Instance.new("TextButton")
	actBtn.Size = UDim2.new(1, 0, 0, 24)
	actBtn.LayoutOrder = 2
	actBtn.BackgroundColor3 = THEME.Card
	actBtn.BorderSizePixel = 0
	actBtn.Font = Enum.Font.GothamBold
	actBtn.TextSize = 11
	actBtn.TextColor3 = THEME.Accent
	actBtn.Parent = plannedPanel
	corner(actBtn, 4)

	local fromBtn = Instance.new("TextButton")
	fromBtn.Size = UDim2.new(1, 0, 0, 24)
	fromBtn.LayoutOrder = 3
	fromBtn.BackgroundColor3 = THEME.Card
	fromBtn.BorderSizePixel = 0
	fromBtn.Font = Enum.Font.Gotham
	fromBtn.TextSize = 10
	fromBtn.TextColor3 = THEME.Text
	fromBtn.Parent = plannedPanel
	corner(fromBtn, 4)

	local toBtn = Instance.new("TextButton")
	toBtn.Size = UDim2.new(1, 0, 0, 24)
	toBtn.LayoutOrder = 4
	toBtn.BackgroundColor3 = THEME.Card
	toBtn.BorderSizePixel = 0
	toBtn.Font = Enum.Font.Gotham
	toBtn.TextSize = 10
	toBtn.TextColor3 = THEME.Text
	toBtn.Parent = plannedPanel
	corner(toBtn, 4)

	local function refreshDraftButtons()
		local isReplace = (draftAction == "Replace")
		actBtn.Text = isReplace and "Mode: Replace Bee" or "Mode: Add Bee"
		fromBtn.Visible = isReplace
		fromBtn.Text = "Replace FROM (left): " .. draftFromBee .. (draftFromGifted and " (G)" or "")
		if isReplace then
			toBtn.Text = "Replace TO (left): " .. draftToBee .. (draftToGifted and " (G)" or "")
		else
			toBtn.Text = "Bee to ADD (left): " .. draftToBee .. (draftToGifted and " (G)" or "")
		end
	end
	refreshDraftButtons()

	actBtn.MouseButton1Click:Connect(function()
		draftAction = (draftAction == "Replace") and "Add" or "Replace"
		refreshDraftButtons()
	end)
	fromBtn.MouseButton1Click:Connect(function()
		draftFromBee, draftFromGifted = brushBee, brushGifted
		refreshDraftButtons()
	end)
	toBtn.MouseButton1Click:Connect(function()
		draftToBee, draftToGifted = brushBee, brushGifted
		refreshDraftButtons()
	end)

	local rulesListFrame = Instance.new("Frame")
	rulesListFrame.Size = UDim2.new(1, 0, 0, 0)
	rulesListFrame.AutomaticSize = Enum.AutomaticSize.Y
	rulesListFrame.LayoutOrder = 6
	rulesListFrame.BackgroundTransparency = 1
	rulesListFrame.Parent = plannedPanel
	local rlLayout = Instance.new("UIListLayout")
	rlLayout.Padding = UDim.new(0, 3)
	rlLayout.Parent = rulesListFrame

	refreshMilestoneRules()

	local giftPanel = Instance.new("ScrollingFrame")
	giftPanel.Size = UDim2.fromOffset(264, 424)
	giftPanel.Position = UDim2.new(0.5, -132, 0, 60)
	giftPanel.BackgroundColor3 = THEME.Input
	giftPanel.BorderSizePixel = 0
	giftPanel.ScrollBarThickness = 3
	giftPanel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	giftPanel.CanvasSize = UDim2.new(0, 0, 0, 0)
	giftPanel.Visible = false
	giftPanel.Parent = centerPanel
	corner(giftPanel, 6)

	local gLayout = Instance.new("UIListLayout")
	gLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gLayout.Padding = UDim.new(0, 5)
	gLayout.Parent = giftPanel
	local gPad = Instance.new("UIPadding")
	gPad.PaddingTop, gPad.PaddingLeft, gPad.PaddingRight, gPad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6)
	gPad.Parent = giftPanel

	local starTreatRow = Instance.new("TextButton")
	starTreatRow.Size = UDim2.new(1, 0, 0, 24)
	starTreatRow.LayoutOrder = 1
	starTreatRow.BackgroundColor3 = THEME.Card
	starTreatRow.BorderSizePixel = 0
	starTreatRow.Text = ""
	starTreatRow.AutoButtonColor = false
	starTreatRow.Parent = giftPanel
	corner(starTreatRow, 5)

	local stLbl = Instance.new("TextLabel")
	stLbl.Size = UDim2.new(1, -46, 1, 0)
	stLbl.Position = UDim2.new(0, 8, 0, 0)
	stLbl.BackgroundTransparency = 1
	stLbl.Text = "Auto Use Star Treat"
	stLbl.Font = Enum.Font.GothamMedium
	stLbl.TextSize = 10
	stLbl.TextColor3 = THEME.Text
	stLbl.TextXAlignment = Enum.TextXAlignment.Left
	stLbl.Parent = starTreatRow

	local stPill = Instance.new("Frame")
	stPill.Size = UDim2.fromOffset(30, 14)
	stPill.Position = UDim2.new(1, -38, 0.5, -7)
	stPill.BorderSizePixel = 0
	stPill.Parent = starTreatRow
	corner(stPill, 7)

	local stKnob = Instance.new("Frame")
	stKnob.Size = UDim2.fromOffset(10, 10)
	stKnob.BackgroundColor3 = THEME.Text
	stKnob.BorderSizePixel = 0
	stKnob.Parent = stPill
	corner(stKnob, 5)

	local function refreshStarTreatSwitch()
		local on = (cfg.AutoUseStarTreat == true)
		stPill.BackgroundColor3 = on and THEME.Success or THEME.Input
		stKnob.Position = on and UDim2.new(1, -12, 0.5, -5) or UDim2.new(0, 2, 0.5, -5)
	end
	refreshStarTreatSwitch()
	starTreatRow.MouseButton1Click:Connect(function()
		cfg.AutoUseStarTreat = not (cfg.AutoUseStarTreat == true)
		refreshStarTreatSwitch()
		ctx.ConfigManager.ScheduleAutoSave()
	end)

	local gPickHdr = Instance.new("TextLabel")
	gPickHdr.Size = UDim2.new(1, 0, 0, 14)
	gPickHdr.LayoutOrder = 2
	gPickHdr.BackgroundTransparency = 1
	gPickHdr.Text = "Add Event Bee (even before owning):"
	gPickHdr.Font = Enum.Font.GothamBold
	gPickHdr.TextSize = 10
	gPickHdr.TextColor3 = THEME.Muted
	gPickHdr.TextXAlignment = Enum.TextXAlignment.Left
	gPickHdr.Parent = giftPanel

	local eventPoolFrame = Instance.new("Frame")
	eventPoolFrame.Size = UDim2.new(1, 0, 0, 0)
	eventPoolFrame.AutomaticSize = Enum.AutomaticSize.Y
	eventPoolFrame.LayoutOrder = 3
	eventPoolFrame.BackgroundTransparency = 1
	eventPoolFrame.Parent = giftPanel

	local epGrid = Instance.new("UIGridLayout")
	epGrid.CellSize = UDim2.fromOffset(80, 22)
	epGrid.CellPadding = UDim2.fromOffset(4, 4)
	epGrid.SortOrder = Enum.SortOrder.LayoutOrder
	epGrid.Parent = eventPoolFrame

	local gListHdr = Instance.new("TextLabel")
	gListHdr.Size = UDim2.new(1, 0, 0, 14)
	gListHdr.LayoutOrder = 4
	gListHdr.BackgroundTransparency = 1
	gListHdr.Text = "Strict Gifting Order:"
	gListHdr.Font = Enum.Font.GothamBold
	gListHdr.TextSize = 10
	gListHdr.TextColor3 = THEME.Muted
	gListHdr.TextXAlignment = Enum.TextXAlignment.Left
	gListHdr.Parent = giftPanel

	local giftOrderListFrame = Instance.new("Frame")
	giftOrderListFrame.Size = UDim2.new(1, 0, 0, 0)
	giftOrderListFrame.AutomaticSize = Enum.AutomaticSize.Y
	giftOrderListFrame.LayoutOrder = 5
	giftOrderListFrame.BackgroundTransparency = 1
	giftOrderListFrame.Parent = giftPanel
	local golLayout = Instance.new("UIListLayout")
	golLayout.SortOrder = Enum.SortOrder.LayoutOrder
	golLayout.Padding = UDim.new(0, 3)
	golLayout.Parent = giftOrderListFrame

	local clearGiftOrderBtn = Instance.new("TextButton")
	clearGiftOrderBtn.Size = UDim2.new(1, 0, 0, 22)
	clearGiftOrderBtn.LayoutOrder = 6
	clearGiftOrderBtn.BackgroundColor3 = THEME.Card
	clearGiftOrderBtn.BorderSizePixel = 0
	clearGiftOrderBtn.Text = "Clear Gift Order"
	clearGiftOrderBtn.Font = Enum.Font.GothamMedium
	clearGiftOrderBtn.TextSize = 10
	clearGiftOrderBtn.TextColor3 = THEME.Danger
	clearGiftOrderBtn.Parent = giftPanel
	corner(clearGiftOrderBtn, 4)

	local eventPoolBtns = {}
	local refreshGiftOrderUI

	refreshGiftOrderUI = function()
		snap = ctx.HiveData.GetHiveSnapshot()
		local ownedState = {}
		for _, cell in ipairs(snap.bees) do
			ownedState[cell.beeType] = cell.gifted and "G" or "In"
		end

		local orderIndex = {}
		for idx, name in ipairs(cfg.EventGiftOrder) do
			orderIndex[name] = idx
		end

		for beeName, btn in pairs(eventPoolBtns) do
			local idx = orderIndex[beeName]
			btn.BackgroundColor3 = idx and THEME.Success or THEME.Card
			btn.Text = idx and string.format("#%d %s", idx, beeName) or beeName
		end

		for _, ch in ipairs(giftOrderListFrame:GetChildren()) do
			if ch:IsA("Frame") then ch:Destroy() end
		end

		for idx, beeName in ipairs(cfg.EventGiftOrder) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 24)
			row.LayoutOrder = idx
			row.BackgroundColor3 = THEME.Card
			row.BorderSizePixel = 0
			row.Parent = giftOrderListFrame
			corner(row, 4)

			local st = ownedState[beeName]
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -92, 1, 0)
			lbl.Position = UDim2.new(0, 6, 0, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text = string.format("#%d %s", idx, beeName)
			lbl.Font = Enum.Font.GothamMedium
			lbl.TextSize = 10
			lbl.TextColor3 = THEME.Text
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Parent = row

			local tagLbl = Instance.new("TextLabel")
			tagLbl.Size = UDim2.fromOffset(26, 18)
			tagLbl.Position = UDim2.new(1, -88, 0.5, -9)
			tagLbl.BackgroundTransparency = 1
			tagLbl.Font = Enum.Font.GothamBold
			tagLbl.TextSize = 9
			tagLbl.Text = (st == "G") and "[G]" or (st == "In" and "[In]" or "[--]")
			tagLbl.TextColor3 = (st == "G") and THEME.Gifted or (st == "In" and THEME.Success or THEME.Muted)
			tagLbl.Parent = row

			local upBtn = Instance.new("TextButton")
			upBtn.Size = UDim2.fromOffset(18, 18)
			upBtn.Position = UDim2.new(1, -60, 0.5, -9)
			upBtn.BackgroundColor3 = THEME.Input
			upBtn.BorderSizePixel = 0
			upBtn.Text = "^"
			upBtn.Font = Enum.Font.GothamBold
			upBtn.TextSize = 10
			upBtn.TextColor3 = THEME.Text
			upBtn.Parent = row
			corner(upBtn, 3)
			upBtn.MouseButton1Click:Connect(function()
				if idx > 1 then
					cfg.EventGiftOrder[idx], cfg.EventGiftOrder[idx - 1] = cfg.EventGiftOrder[idx - 1], cfg.EventGiftOrder[idx]
					ctx.ConfigManager.ScheduleAutoSave()
					refreshGiftOrderUI()
				end
			end)

			local dnBtn = Instance.new("TextButton")
			dnBtn.Size = UDim2.fromOffset(18, 18)
			dnBtn.Position = UDim2.new(1, -40, 0.5, -9)
			dnBtn.BackgroundColor3 = THEME.Input
			dnBtn.BorderSizePixel = 0
			dnBtn.Text = "v"
			dnBtn.Font = Enum.Font.GothamBold
			dnBtn.TextSize = 10
			dnBtn.TextColor3 = THEME.Text
			dnBtn.Parent = row
			corner(dnBtn, 3)
			dnBtn.MouseButton1Click:Connect(function()
				if idx < #cfg.EventGiftOrder then
					cfg.EventGiftOrder[idx], cfg.EventGiftOrder[idx + 1] = cfg.EventGiftOrder[idx + 1], cfg.EventGiftOrder[idx]
					ctx.ConfigManager.ScheduleAutoSave()
					refreshGiftOrderUI()
				end
			end)

			local delBtn = Instance.new("TextButton")
			delBtn.Size = UDim2.fromOffset(18, 18)
			delBtn.Position = UDim2.new(1, -20, 0.5, -9)
			delBtn.BackgroundColor3 = THEME.Danger
			delBtn.BorderSizePixel = 0
			delBtn.Text = "X"
			delBtn.Font = Enum.Font.GothamBold
			delBtn.TextSize = 9
			delBtn.TextColor3 = THEME.Text
			delBtn.Parent = row
			corner(delBtn, 3)
			delBtn.MouseButton1Click:Connect(function()
				table.remove(cfg.EventGiftOrder, idx)
				ctx.ConfigManager.ScheduleAutoSave()
				refreshGiftOrderUI()
			end)
		end
	end

	local evOrder = 0
	for _, b in ipairs(allBees) do
		if b.rarity == "Event" then
			evOrder = evOrder + 1
			local eb = Instance.new("TextButton")
			eb.LayoutOrder = evOrder
			eb.BackgroundColor3 = THEME.Card
			eb.BorderSizePixel = 0
			eb.Text = b.name
			eb.Font = Enum.Font.GothamMedium
			eb.TextSize = 10
			eb.TextColor3 = THEME.Text
			eb.Parent = eventPoolFrame
			corner(eb, 4)
			eventPoolBtns[b.name] = eb

			eb.MouseButton1Click:Connect(function()
				local foundIdx = nil
				for i, name in ipairs(cfg.EventGiftOrder) do
					if name == b.name then foundIdx = i break end
				end
				if foundIdx then
					table.remove(cfg.EventGiftOrder, foundIdx)
				else
					table.insert(cfg.EventGiftOrder, b.name)
				end
				ctx.ConfigManager.ScheduleAutoSave()
				refreshGiftOrderUI()
			end)
		end
	end

	clearGiftOrderBtn.MouseButton1Click:Connect(function()
		table.clear(cfg.EventGiftOrder)
		ctx.ConfigManager.ScheduleAutoSave()
		refreshGiftOrderUI()
	end)
	refreshGiftOrderUI()

	local function readTargetCounts(entry)
		if type(entry) ~= "table" then
			return tonumber(entry) or 0, 0
		end
		if type(entry.gifted) == "boolean" then
			local c = tonumber(entry.count) or 0
			return entry.gifted and 0 or c, entry.gifted and c or 0
		end
		return tonumber(entry.normal) or 0, tonumber(entry.gifted) or 0
	end

	local function writeTargetCounts(beeName, nCount, gCount)
		nCount = math.max(0, math.floor(nCount or 0))
		gCount = math.max(0, math.floor(gCount or 0))
		if nCount == 0 and gCount == 0 then
			cfg.TargetBees[beeName] = nil
		else
			cfg.TargetBees[beeName] = { normal = nCount, gifted = gCount }
		end
	end

	local function syncTargetsFromHive(currentSnap)
		table.clear(cfg.TargetBees)
		for _, cell in ipairs(currentSnap.bees) do
			local n, g = readTargetCounts(cfg.TargetBees[cell.beeType])
			if cell.gifted then g = g + 1 else n = n + 1 end
			writeTargetCounts(cell.beeType, n, g)
		end
		cfg.HasCustomTargets = false
		ctx.ConfigManager.ScheduleAutoSave()
	end

	local function getTotalTargetCount()
		local sum = 0
		for _, v in pairs(cfg.TargetBees) do
			local n, g = readTargetCounts(v)
			sum = sum + n + g
		end
		return sum
	end

	if (not cfg.HasCustomTargets or next(cfg.TargetBees) == nil) and #snap.bees > 0 then
		syncTargetsFromHive(snap)
	end

	local renderHiveGrid
	local refreshBeeList
	local updateBeeCounters
	local refreshTargetColors
	local refreshBrushHeader
	local hexSlots = {}
	local ownedTagLabels = {}
	local targetCountLabels = {}

	-- ========================
	-- LEFT PANEL (3-Col Bee Faces)
	-- ========================
	local searchBox = Instance.new("TextBox")
	searchBox.Size = UDim2.new(1, -12, 0, 24)
	searchBox.Position = UDim2.new(0, 6, 0, 6)
	searchBox.BackgroundColor3 = THEME.Input
	searchBox.BorderSizePixel = 0
	searchBox.PlaceholderText = "Search bees..."
	searchBox.PlaceholderColor3 = THEME.Muted
	searchBox.Text = ""
	searchBox.ClearTextOnFocus = false
	searchBox.Font = Enum.Font.Gotham
	searchBox.TextSize = 11
	searchBox.TextColor3 = THEME.Text
	searchBox.Parent = leftPanel
	corner(searchBox, 5)

	local rarityBar = Instance.new("Frame")
	rarityBar.Size = UDim2.new(1, -12, 0, 20)
	rarityBar.Position = UDim2.new(0, 6, 0, 34)
	rarityBar.BackgroundTransparency = 1
	rarityBar.Parent = leftPanel

	local rBarLayout = Instance.new("UIListLayout")
	rBarLayout.FillDirection = Enum.FillDirection.Horizontal
	rBarLayout.Padding = UDim.new(0, 2)
	rBarLayout.Parent = rarityBar

	local rarityOpts = { "All", "Common", "Rare", "Epic", "Legendary", "Mythic", "Event" }
	local rarityBtns = {}
	for _, rName in ipairs(rarityOpts) do
		local rb = Instance.new("TextButton")
		rb.Size = UDim2.new(0, 32, 1, 0)
		rb.BackgroundColor3 = (rName == "All") and THEME.Accent or THEME.Card
		rb.BorderSizePixel = 0
		rb.Text = (rName == "All") and "All" or rName:sub(1, 3)
		rb.Font = Enum.Font.GothamBold
		rb.TextSize = 9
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
	giftedToggleBtn.Size = UDim2.new(1, -12, 0, 22)
	giftedToggleBtn.Position = UDim2.new(0, 6, 0, 58)
	giftedToggleBtn.BackgroundColor3 = THEME.Card
	giftedToggleBtn.BorderSizePixel = 0
	giftedToggleBtn.Text = "Target Mode: Normal"
	giftedToggleBtn.Font = Enum.Font.GothamMedium
	giftedToggleBtn.TextSize = 10
	giftedToggleBtn.TextColor3 = THEME.Text
	giftedToggleBtn.Parent = leftPanel
	corner(giftedToggleBtn, 4)

	giftedToggleBtn.MouseButton1Click:Connect(function()
		brushGifted = not brushGifted
		giftedToggleBtn.BackgroundColor3 = brushGifted and THEME.Gifted or THEME.Card
		giftedToggleBtn.TextColor3 = brushGifted and THEME.Bg or THEME.Text
		giftedToggleBtn.Text = brushGifted and "Target Mode: GIFTED" or "Target Mode: Normal"
		if refreshBrushHeader then refreshBrushHeader() end
		refreshBeeList()
	end)

	local beeScroll = Instance.new("ScrollingFrame")
	beeScroll.Size = UDim2.new(1, -12, 1, -90)
	beeScroll.Position = UDim2.new(0, 6, 0, 84)
	beeScroll.BackgroundTransparency = 1
	beeScroll.ClipsDescendants = true
	beeScroll.BorderSizePixel = 0
	beeScroll.ScrollBarThickness = 3
	beeScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	beeScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	beeScroll.Parent = leftPanel

	local beeGridLayout = Instance.new("UIGridLayout")
	beeGridLayout.CellSize = UDim2.fromOffset(74, 84)
	beeGridLayout.CellPadding = UDim2.fromOffset(5, 5)
	beeGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	beeGridLayout.Parent = beeScroll

	local function getCurrentHiveCounts()
		local normCounts, giftCounts = {}, {}
		for _, cell in ipairs(snap.bees) do
			if cell.gifted then
				giftCounts[cell.beeType] = (giftCounts[cell.beeType] or 0) + 1
			else
				normCounts[cell.beeType] = (normCounts[cell.beeType] or 0) + 1
			end
		end
		return normCounts, giftCounts
	end

	refreshTargetColors = function()
		local total = getTotalTargetCount()
		local isOver = total > snap.unlockedSlots
		slotCounterLbl.Text = string.format("%d/%d", total, snap.unlockedSlots)
		slotCounterLbl.TextColor3 = isOver and THEME.Danger or THEME.Text

		local normCounts, giftCounts = getCurrentHiveCounts()
		local ownedMap = brushGifted and giftCounts or normCounts

		for beeName, lbl in pairs(targetCountLabels) do
			if lbl and lbl.Parent then
				local n, g = readTargetCounts(cfg.TargetBees[beeName])
				local modeVal = brushGifted and g or n
				local ownedVal = ownedMap[beeName] or 0
				lbl.Text = tostring(modeVal)
				if isOver and modeVal > ownedVal then
					lbl.TextColor3 = THEME.Danger
				elseif modeVal ~= ownedVal then
					lbl.TextColor3 = THEME.Accent
				elseif modeVal > 0 then
					lbl.TextColor3 = THEME.Text
				else
					lbl.TextColor3 = THEME.Muted
				end
			end
		end
	end

	updateBeeCounters = function()
		snap = ctx.HiveData.GetHiveSnapshot()
		local normCounts, giftCounts = getCurrentHiveCounts()
		local ownedMap = brushGifted and giftCounts or normCounts
		for beeName, lbl in pairs(ownedTagLabels) do
			if lbl and lbl.Parent then
				lbl.Text = tostring(ownedMap[beeName] or 0)
			end
		end
		refreshTargetColors()
	end

	refreshBeeList = function()
		for _, ch in ipairs(beeScroll:GetChildren()) do
			if ch:IsA("Frame") then ch:Destroy() end
		end
		table.clear(ownedTagLabels)
		table.clear(targetCountLabels)
		snap = ctx.HiveData.GetHiveSnapshot()
		local normCounts, giftCounts = getCurrentHiveCounts()
		local ownedCounts = brushGifted and giftCounts or normCounts

		local order = 0
		for _, b in ipairs(allBees) do
			local matchSearch = (searchFilter == "") or b.name:lower():find(searchFilter:lower(), 1, true)
			local matchRarity = (rarityFilter == "All") or (b.rarity == rarityFilter)
			if matchSearch and matchRarity then
				order = order + 1
				local card = Instance.new("Frame")
				card.LayoutOrder = order
				card.BackgroundColor3 = (brushBee == b.name) and THEME.Hover or THEME.Card
				card.BorderSizePixel = 0
				card.Parent = beeScroll
				corner(card, 5)

				local nTarget, gTarget = readTargetCounts(cfg.TargetBees[b.name])
				local curTarget = brushGifted and gTarget or nTarget

				local selectBtn = Instance.new("TextButton")
				selectBtn.Size = UDim2.new(1, 0, 0, 62)
				selectBtn.BackgroundTransparency = 1
				selectBtn.Text = ""
				selectBtn.Parent = card
				selectBtn.MouseButton1Click:Connect(function()
					brushBee = b.name
					if refreshBrushHeader then refreshBrushHeader() end
					refreshBeeList()
				end)

				local vis = ctx.HiveData.GetBeeFaceVisual(b.name, brushGifted)
				local faceBg = Instance.new("Frame")
				faceBg.Size = UDim2.fromOffset(36, 36)
				faceBg.Position = UDim2.new(0.5, -18, 0, 3)
				faceBg.BackgroundColor3 = vis.bgColor
				faceBg.ClipsDescendants = true
				faceBg.BorderSizePixel = 0
				faceBg.ZIndex = 1
				faceBg.Parent = selectBtn
				corner(faceBg, 6)

				local icon = Instance.new("ImageLabel")
				icon.Size = UDim2.fromScale(0.84, 0.84)
				icon.Position = UDim2.fromScale(0.5, 0.5)
				icon.AnchorPoint = Vector2.new(0.5, 0.5)
				icon.ScaleType = Enum.ScaleType.Fit
				icon.BackgroundTransparency = 1
				icon.Image = vis.image
				icon.ImageColor3 = vis.imageColor
				icon.ZIndex = 2
				icon.Parent = faceBg

				local ownedTag = Instance.new("TextLabel")
				ownedTag.Size = UDim2.fromOffset(18, 12)
				ownedTag.Position = UDim2.new(1, -20, 0, 2)
				ownedTag.BackgroundTransparency = 1
				ownedTag.Text = tostring(ownedCounts[b.name] or 0)
				ownedTag.Font = Enum.Font.GothamBold
				ownedTag.TextSize = 9
				ownedTag.TextColor3 = THEME.Muted
				ownedTag.TextXAlignment = Enum.TextXAlignment.Right
				ownedTag.ZIndex = 3
				ownedTag.Parent = selectBtn
				ownedTagLabels[b.name] = ownedTag

				local nameLbl = Instance.new("TextLabel")
				nameLbl.Size = UDim2.new(1, -4, 0, 22)
				nameLbl.Position = UDim2.new(0, 2, 0, 38)
				nameLbl.BackgroundTransparency = 1
				nameLbl.Text = b.name
				nameLbl.TextWrapped = true
				nameLbl.Font = Enum.Font.GothamMedium
				nameLbl.TextSize = 9
				nameLbl.TextColor3 = THEME.Text
				nameLbl.Parent = selectBtn

				local minusBtn = Instance.new("TextButton")
				minusBtn.Size = UDim2.fromOffset(20, 18)
				minusBtn.Position = UDim2.new(0, 4, 1, -21)
				minusBtn.BackgroundColor3 = THEME.Input
				minusBtn.BorderSizePixel = 0
				minusBtn.Text = "-"
				minusBtn.Font = Enum.Font.GothamBold
				minusBtn.TextSize = 11
				minusBtn.TextColor3 = THEME.Text
				minusBtn.Parent = card
				corner(minusBtn, 3)

				local cntLbl = Instance.new("TextLabel")
				cntLbl.Size = UDim2.fromOffset(24, 18)
				cntLbl.Position = UDim2.new(0.5, -12, 1, -21)
				cntLbl.BackgroundTransparency = 1
				cntLbl.Text = tostring(curTarget)
				cntLbl.Font = Enum.Font.GothamBold
				cntLbl.TextSize = 10
				cntLbl.TextColor3 = THEME.Muted
				cntLbl.Parent = card
				targetCountLabels[b.name] = cntLbl

				local plusBtn = Instance.new("TextButton")
				plusBtn.Size = UDim2.fromOffset(20, 18)
				plusBtn.Position = UDim2.new(1, -24, 1, -21)
				plusBtn.BackgroundColor3 = THEME.Input
				plusBtn.BorderSizePixel = 0
				plusBtn.Text = "+"
				plusBtn.Font = Enum.Font.GothamBold
				plusBtn.TextSize = 11
				plusBtn.TextColor3 = THEME.Text
				plusBtn.Parent = card
				corner(plusBtn, 3)

				minusBtn.MouseButton1Click:Connect(function()
					local n, g = readTargetCounts(cfg.TargetBees[b.name])
					if brushGifted then
						g = math.max(0, g - 1)
					else
						n = math.max(0, n - 1)
					end
					cfg.HasCustomTargets = true
					writeTargetCounts(b.name, n, g)
					refreshTargetColors()
					ctx.ConfigManager.ScheduleAutoSave()
				end)

				plusBtn.MouseButton1Click:Connect(function()
					local n, g = readTargetCounts(cfg.TargetBees[b.name])
					if b.rarity == "Event" then
						-- Event bees are unique (max 1 total); clicking + in Gifted mode converts Normal -> Gifted
						if brushGifted then
							if g >= 1 then return end
							n, g = 0, 1
						else
							if n >= 1 then return end
							n, g = 1, 0
						end
					else
						if brushGifted then g = g + 1 else n = n + 1 end
					end
					cfg.HasCustomTargets = true
					writeTargetCounts(b.name, n, g)
					refreshTargetColors()
					ctx.ConfigManager.ScheduleAutoSave()
				end)
			end
		end
		refreshTargetColors()
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		searchFilter = searchBox.Text
		refreshBeeList()
	end)

	-- ========================
	-- HEXAGONAL HIVE RENDERING
	-- ========================
	local function updateHexSlot(slotKey, isLocked, cellData)
		local s = hexSlots[slotKey]
		if not s then return end

		s.isLocked = isLocked
		s.cellData = cellData

		local displayBee = cellData and cellData.beeType or nil
		local displayGifted = cellData and (cellData.gifted == true) or false
		local displayLvl = cellData and cellData.level or nil
		local displayMutas = cellData and cellData.mutas or nil

		local vis = displayBee and ctx.HiveData.GetBeeFaceVisual(displayBee, displayGifted) or nil
		local fillCol, assetId, imgCol, imgTrans
		if isLocked then
			fillCol = THEME.LockedFill
			assetId = HEX_NORMAL_ASSET
			imgCol = Color3.new(1, 1, 1)
			imgTrans = 1
		elseif vis then
			fillCol = vis.bgColor
			assetId = displayGifted and HEX_GIFTED_ASSET or HEX_NORMAL_ASSET
			imgCol = Color3.new(1, 1, 1)
			imgTrans = 0
		else
			fillCol = THEME.HexFill
			assetId = HEX_NORMAL_ASSET
			imgCol = Color3.new(1, 1, 1)
			imgTrans = 1
		end

		s.hasBee = (vis ~= nil)
		s.fillCol = fillCol
		s.assetId = assetId
		s.imgCol = imgCol
		s.imgTrans = imgTrans
		s.setVisual(fillCol, assetId, imgCol, imgTrans)

		if vis then
			s.img.Image = vis.image
			s.img.ImageColor3 = vis.imageColor
			s.img.Visible = true
		else
			s.img.Visible = false
		end

		if displayBee and displayLvl then
			local mutColor = ctx.HiveData.GetMutationColor(displayMutas)
			local lum = 0.299 * fillCol.R + 0.587 * fillCol.G + 0.114 * fillCol.B
			s.lvlLbl.Text = tostring(displayLvl)
			if mutColor then
				s.lvlLbl.TextColor3 = mutColor
				s.lvlLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
				s.lvlLbl.TextStrokeTransparency = 0.2
			else
				s.lvlLbl.TextColor3 = (lum > 0.58) and THEME.Bg or THEME.Text
				s.lvlLbl.TextStrokeColor3 = (lum > 0.58) and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
				s.lvlLbl.TextStrokeTransparency = 0.55
			end
			s.lvlLbl.Visible = true
		else
			s.lvlLbl.Visible = false
		end
	end

	local hoveredSlot = nil

	local function getHoverFill(baseColor)
		local lum = 0.299 * baseColor.R + 0.587 * baseColor.G + 0.114 * baseColor.B
		if lum > 0.85 then
			return baseColor:Lerp(Color3.fromRGB(185, 205, 255), 0.32)
		end
		return baseColor:Lerp(Color3.new(1, 1, 1), 0.28)
	end

	local function setHoveredSlot(targetSlot)
		if hoveredSlot == targetSlot then return end
		if hoveredSlot then
			local prev = hoveredSlot
			prev.setVisual(prev.fillCol, prev.assetId, prev.imgCol, prev.imgTrans)
		end
		hoveredSlot = targetSlot
		if hoveredSlot then
			hoveredSlot.setVisual(getHoverFill(hoveredSlot.fillCol), hoveredSlot.assetId, hoveredSlot.imgCol, hoveredSlot.imgTrans)
			if hoveredSlot.isLocked then
				hoverInfoLbl.Text = "[" .. hoveredSlot.keyLabel .. "] Locked slot"
			elseif hoveredSlot.cellData then
				local c = hoveredSlot.cellData
				hoverInfoLbl.Text = string.format("[%s] %s Lvl %d • %s • %s",
					hoveredSlot.keyLabel, c.beeType, c.level or 1, c.gifted and "Gifted" or "Norm", formatMutas(c.mutas))
			else
				hoverInfoLbl.Text = "[" .. hoveredSlot.keyLabel .. "] Empty slot"
			end
		end
	end

	local function buildHexBoardOnce()
		if next(hexSlots) ~= nil then return end
		hiveBoard.MouseLeave:Connect(function()
			setHoveredSlot(nil)
		end)
		local hexH = 40
		local dy = 38
		local dx = 33
		local startX = 36
		local bottomY = 394
		local idx = 0

		for row = 1, 10 do
			for col = 1, 5 do
				idx = idx + 1
				local slotKey = col .. ":" .. row
				local keyLabel = "x" .. col .. ":y" .. row
				local cx = startX + (col - 1) * dx
				local staggerY = (col % 2 == 0) and (-dy * 0.5) or 0
				local cy = bottomY - (row - 1) * dy + staggerY

				local hex, hitbox, setHexVisual = createHexCell(hiveBoard, cx, cy, hexH, THEME.HexFill)

				local img = Instance.new("ImageLabel")
				img.Size = UDim2.fromOffset(28, 28)
				img.Position = UDim2.fromScale(0.5, 0.5)
				img.AnchorPoint = Vector2.new(0.5, 0.5)
				img.ScaleType = Enum.ScaleType.Fit
				img.BackgroundTransparency = 1
				img.ZIndex = 2
				img.Visible = false
				img.Parent = hex

				local lvlLbl = Instance.new("TextLabel")
				lvlLbl.Size = UDim2.fromOffset(18, 14)
				lvlLbl.Position = UDim2.fromScale(0.15, 0.52)
				lvlLbl.AnchorPoint = Vector2.new(0, 0.5)
				lvlLbl.BackgroundTransparency = 1
				lvlLbl.Font = Enum.Font.GothamBold
				lvlLbl.TextSize = 10
				lvlLbl.TextStrokeTransparency = 0.55
				lvlLbl.TextXAlignment = Enum.TextXAlignment.Left
				lvlLbl.ZIndex = 5
				lvlLbl.Visible = false
				lvlLbl.Parent = hex

				local slotState = {
					slotIndex = idx,
					keyLabel = keyLabel,
					isLocked = false,
					cellData = nil,
					hasBee = false,
					fillCol = THEME.HexFill,
					assetId = HEX_NORMAL_ASSET,
					imgCol = Color3.new(1, 1, 1),
					imgTrans = 0,
					setVisual = setHexVisual,
					img = img,
					lvlLbl = lvlLbl,
				}
				hexSlots[slotKey] = slotState

				hitbox.MouseEnter:Connect(function()
					setHoveredSlot(slotState)
				end)

				hitbox.MouseLeave:Connect(function()
					if hoveredSlot == slotState then
						setHoveredSlot(nil)
					end
				end)
			end
		end
	end

	renderHiveGrid = function()
		buildHexBoardOnce()
		snap = ctx.HiveData.GetHiveSnapshot()

		local cellMap = {}
		for _, c in ipairs(snap.bees) do
			cellMap[c.col .. ":" .. c.row] = c
		end

		local slotIndex = 0
		for row = 1, 10 do
			for col = 1, 5 do
				slotIndex = slotIndex + 1
				local isLocked = slotIndex > snap.unlockedSlots
				local slotKey = col .. ":" .. row
				updateHexSlot(slotKey, isLocked, (not isLocked) and cellMap[slotKey] or nil)
			end
		end
	end

	local function selectCenterTab(which)
		curTabBtn.BackgroundColor3 = (which == "current") and THEME.Card or THEME.Input
		curTabBtn.TextColor3 = (which == "current") and THEME.Accent or THEME.Muted
		planTabBtn.BackgroundColor3 = (which == "planned") and THEME.Card or THEME.Input
		planTabBtn.TextColor3 = (which == "planned") and THEME.Accent or THEME.Muted
		giftTabBtn.BackgroundColor3 = (which == "gift") and THEME.Card or THEME.Input
		giftTabBtn.TextColor3 = (which == "gift") and THEME.Accent or THEME.Muted

		hiveBoard.Visible = (which == "current")
		plannedPanel.Visible = (which == "planned")
		giftPanel.Visible = (which == "gift")

		if which == "current" then
			renderHiveGrid()
		elseif which == "gift" then
			refreshGiftOrderUI()
		end
	end

	curTabBtn.MouseButton1Click:Connect(function() selectCenterTab("current") end)
	planTabBtn.MouseButton1Click:Connect(function() selectCenterTab("planned") end)
	giftTabBtn.MouseButton1Click:Connect(function() selectCenterTab("gift") end)

	-- ========================
	-- RIGHT PANEL (Rules & Sacrifice)
	-- ========================
	local rOrder = 0
	local function nextROrder() rOrder += 1 return rOrder end

	local function addMultiDropdown(titleText, items, mapTable)
		local open = false
		local wrap = Instance.new("Frame")
		wrap.Size = UDim2.new(1, 0, 0, 26)
		wrap.LayoutOrder = nextROrder()
		wrap.BackgroundTransparency = 1
		wrap.ClipsDescendants = true
		wrap.Parent = rightPanel

		local hdr = Instance.new("TextButton")
		hdr.Size = UDim2.new(1, 0, 0, 26)
		hdr.BackgroundColor3 = THEME.Card
		hdr.BorderSizePixel = 0
		hdr.Text = titleText .. "  v"
		hdr.Font = Enum.Font.GothamMedium
		hdr.TextSize = 11
		hdr.TextColor3 = THEME.Text
		hdr.Parent = wrap
		corner(hdr, 5)

		local listH = math.min(#items * 24 + 4, 120)
		local sc = Instance.new("ScrollingFrame")
		sc.Size = UDim2.new(1, 0, 0, listH)
		sc.Position = UDim2.new(0, 0, 0, 28)
		sc.BackgroundColor3 = THEME.Input
		sc.BorderSizePixel = 0
		sc.ScrollBarThickness = 3
		sc.CanvasSize = UDim2.new(0, 0, 0, #items * 24 + 4)
		sc.Visible = false
		sc.Parent = wrap
		corner(sc, 5)

		local l = Instance.new("UIListLayout")
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Padding = UDim.new(0, 2)
		l.Parent = sc

		hdr.MouseButton1Click:Connect(function()
			open = not open
			sc.Visible = open
			hdr.Text = titleText .. (open and "  ^" or "  v")
			wrap.Size = open and UDim2.new(1, 0, 0, 30 + listH) or UDim2.new(1, 0, 0, 26)
		end)

		for i, itemName in ipairs(items) do
			local ob = Instance.new("TextButton")
			ob.Size = UDim2.new(1, -4, 0, 22)
			ob.LayoutOrder = i
			ob.BackgroundColor3 = mapTable[itemName] and THEME.Success or THEME.Card
			ob.BorderSizePixel = 0
			ob.Text = itemName
			ob.Font = Enum.Font.Gotham
			ob.TextSize = 10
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

	local isFirstSection = true
	local function addRightSection(text)
		local h = isFirstSection and 16 or 22
		isFirstSection = false
		local wrap = Instance.new("Frame")
		wrap.Size = UDim2.new(1, 0, 0, h)
		wrap.LayoutOrder = nextROrder()
		wrap.BackgroundTransparency = 1
		wrap.Parent = rightPanel

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 0, 0, 14)
		lbl.Position = UDim2.new(0, 0, 1, -14)
		lbl.BackgroundTransparency = 1
		lbl.Text = text
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 10
		lbl.TextColor3 = THEME.Muted
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = wrap
	end

	local function addRightToggle(labelText, getter, setter, activeColor)
		local row = Instance.new("TextButton")
		row.Size = UDim2.new(1, 0, 0, 24)
		row.LayoutOrder = nextROrder()
		row.BackgroundColor3 = THEME.Card
		row.BorderSizePixel = 0
		row.Text = ""
		row.AutoButtonColor = false
		row.Parent = rightPanel
		corner(row, 5)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -46, 1, 0)
		lbl.Position = UDim2.new(0, 8, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = labelText
		lbl.Font = Enum.Font.GothamMedium
		lbl.TextSize = 10
		lbl.TextColor3 = THEME.Text
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row

		local pill = Instance.new("Frame")
		pill.Size = UDim2.fromOffset(30, 14)
		pill.Position = UDim2.new(1, -38, 0.5, -7)
		pill.BorderSizePixel = 0
		pill.Parent = row
		corner(pill, 7)

		local knob = Instance.new("Frame")
		knob.Size = UDim2.fromOffset(10, 10)
		knob.BackgroundColor3 = THEME.Text
		knob.BorderSizePixel = 0
		knob.Parent = pill
		corner(knob, 5)

		local function refresh()
			local on = (getter() == true)
			pill.BackgroundColor3 = on and (activeColor or THEME.Success) or THEME.Input
			knob.Position = on and UDim2.new(1, -12, 0.5, -5) or UDim2.new(0, 2, 0.5, -5)
		end
		refresh()
		row.MouseButton1Click:Connect(function()
			setter(not (getter() == true))
			refresh()
			ctx.ConfigManager.ScheduleAutoSave()
		end)
		return row
	end

	addRightSection("General")
	local jellyBtn = Instance.new("TextButton")
	jellyBtn.Size = UDim2.new(1, 0, 0, 26)
	jellyBtn.LayoutOrder = nextROrder()
	jellyBtn.BackgroundColor3 = THEME.Card
	jellyBtn.BorderSizePixel = 0
	jellyBtn.Text = "Roll: " .. (cfg.EggType or "RoyalJelly")
	jellyBtn.Font = Enum.Font.GothamBold
	jellyBtn.TextSize = 11
	jellyBtn.TextColor3 = THEME.Accent
	jellyBtn.Parent = rightPanel
	corner(jellyBtn, 5)
	jellyBtn.MouseButton1Click:Connect(function()
		cfg.EggType = (cfg.EggType == "RoyalJelly") and "StarJelly" or "RoyalJelly"
		jellyBtn.Text = "Roll: " .. cfg.EggType
		ctx.ConfigManager.ScheduleAutoSave()
	end)

	addRightToggle("Smart Roll (Auto-Jelly)", function() return cfg.SmartRoll ~= false end, function(v) cfg.SmartRoll = v end)

	local delayRow = Instance.new("Frame")
	delayRow.Size = UDim2.new(1, 0, 0, 24)
	delayRow.LayoutOrder = nextROrder()
	delayRow.BackgroundColor3 = THEME.Card
	delayRow.BorderSizePixel = 0
	delayRow.Parent = rightPanel
	corner(delayRow, 5)

	local delayLbl = Instance.new("TextLabel")
	delayLbl.Size = UDim2.new(1, -56, 1, 0)
	delayLbl.Position = UDim2.new(0, 8, 0, 0)
	delayLbl.BackgroundTransparency = 1
	delayLbl.Font = Enum.Font.GothamMedium
	delayLbl.TextSize = 10
	delayLbl.TextColor3 = THEME.Text
	delayLbl.TextXAlignment = Enum.TextXAlignment.Left
	delayLbl.Parent = delayRow

	local function refreshDelayLbl()
		delayLbl.Text = string.format("Roll Delay: %.2fs", tonumber(cfg.DelayBetweenRolls) or 0.45)
	end
	refreshDelayLbl()

	local dMinus = Instance.new("TextButton")
	dMinus.Size = UDim2.fromOffset(22, 18)
	dMinus.Position = UDim2.new(1, -50, 0.5, -9)
	dMinus.BackgroundColor3 = THEME.Input
	dMinus.BorderSizePixel = 0
	dMinus.Text = "-"
	dMinus.Font = Enum.Font.GothamBold
	dMinus.TextSize = 11
	dMinus.TextColor3 = THEME.Text
	dMinus.Parent = delayRow
	corner(dMinus, 4)

	local dPlus = Instance.new("TextButton")
	dPlus.Size = UDim2.fromOffset(22, 18)
	dPlus.Position = UDim2.new(1, -25, 0.5, -9)
	dPlus.BackgroundColor3 = THEME.Input
	dPlus.BorderSizePixel = 0
	dPlus.Text = "+"
	dPlus.Font = Enum.Font.GothamBold
	dPlus.TextSize = 11
	dPlus.TextColor3 = THEME.Text
	dPlus.Parent = delayRow
	corner(dPlus, 4)

	dMinus.MouseButton1Click:Connect(function()
		cfg.DelayBetweenRolls = math.max(0.10, math.round(((tonumber(cfg.DelayBetweenRolls) or 0.45) - 0.05) * 100) / 100)
		refreshDelayLbl()
		ctx.ConfigManager.ScheduleAutoSave()
	end)
	dPlus.MouseButton1Click:Connect(function()
		cfg.DelayBetweenRolls = math.min(2.00, math.round(((tonumber(cfg.DelayBetweenRolls) or 0.45) + 0.05) * 100) / 100)
		refreshDelayLbl()
		ctx.ConfigManager.ScheduleAutoSave()
	end)

	addRightSection("Free Roll")
	-- Free Roll: Until Rarity dropdown (None / Legendary / Mythic)
	local freeUntilOpts = { "None", "Legendary", "Mythic" }
	local freeUntilOpen = false
	local freeUntilWrap = Instance.new("Frame")
	freeUntilWrap.Size = UDim2.new(1, 0, 0, 24)
	freeUntilWrap.LayoutOrder = nextROrder()
	freeUntilWrap.BackgroundTransparency = 1
	freeUntilWrap.ClipsDescendants = true
	freeUntilWrap.Parent = rightPanel

	local freeUntilHdr = Instance.new("TextButton")
	freeUntilHdr.Size = UDim2.new(1, 0, 0, 24)
	freeUntilHdr.BackgroundColor3 = THEME.Card
	freeUntilHdr.BorderSizePixel = 0
	freeUntilHdr.Text = "Free Until: " .. (cfg.FreeRollUntil or "None") .. "  v"
	freeUntilHdr.Font = Enum.Font.GothamMedium
	freeUntilHdr.TextSize = 10
	freeUntilHdr.TextColor3 = THEME.Text
	freeUntilHdr.Parent = freeUntilWrap
	corner(freeUntilHdr, 5)

	local fuListH = #freeUntilOpts * 22 + 4
	local freeUntilList = Instance.new("Frame")
	freeUntilList.Size = UDim2.new(1, 0, 0, fuListH)
	freeUntilList.Position = UDim2.new(0, 0, 0, 26)
	freeUntilList.BackgroundColor3 = THEME.Input
	freeUntilList.BorderSizePixel = 0
	freeUntilList.Visible = false
	freeUntilList.Parent = freeUntilWrap
	corner(freeUntilList, 5)

	local fuLayout = Instance.new("UIListLayout")
	fuLayout.SortOrder = Enum.SortOrder.LayoutOrder
	fuLayout.Padding = UDim.new(0, 2)
	fuLayout.Parent = freeUntilList

	freeUntilHdr.MouseButton1Click:Connect(function()
		freeUntilOpen = not freeUntilOpen
		freeUntilList.Visible = freeUntilOpen
		freeUntilHdr.Text = "Free Until: " .. (cfg.FreeRollUntil or "None") .. (freeUntilOpen and "  ^" or "  v")
		freeUntilWrap.Size = freeUntilOpen and UDim2.new(1, 0, 0, 28 + fuListH) or UDim2.new(1, 0, 0, 24)
	end)

	for i, optName in ipairs(freeUntilOpts) do
		local fuBtn = Instance.new("TextButton")
		fuBtn.Size = UDim2.new(1, -4, 0, 20)
		fuBtn.LayoutOrder = i
		fuBtn.BackgroundColor3 = ((cfg.FreeRollUntil or "None") == optName) and THEME.Hover or THEME.Card
		fuBtn.BorderSizePixel = 0
		fuBtn.Text = optName
		fuBtn.Font = Enum.Font.Gotham
		fuBtn.TextSize = 10
		fuBtn.TextColor3 = THEME.Text
		fuBtn.Parent = freeUntilList
		corner(fuBtn, 4)
		fuBtn.MouseButton1Click:Connect(function()
			cfg.FreeRollUntil = optName
			freeUntilOpen = false
			freeUntilList.Visible = false
			freeUntilWrap.Size = UDim2.new(1, 0, 0, 24)
			freeUntilHdr.Text = "Free Until: " .. optName .. "  v"
			for _, ch in ipairs(freeUntilList:GetChildren()) do
				if ch:IsA("TextButton") then
					ch.BackgroundColor3 = (ch.Text == optName) and THEME.Hover or THEME.Card
				end
			end
			ctx.ConfigManager.ScheduleAutoSave()
		end)
	end

	addRightToggle("Require Gifted", function() return cfg.FreeRollRequireGifted == true end, function(v) cfg.FreeRollRequireGifted = v end)
	addRightToggle("Skip Duplicates", function() return cfg.FreeRollSkipDupes == true end, function(v) cfg.FreeRollSkipDupes = v end)
	addRightToggle("Free Roll (Sacrifice Only)", function() return cfg.FreeRollMode == true end, function(v) cfg.FreeRollMode = v end, THEME.Accent)

	addRightSection("Fast Roll")
	addRightToggle("Fast Roll (Until Bee)", function() return cfg.FastRoll == true end, function(v) cfg.FastRoll = v end, THEME.Accent)

	-- Fast Roll Bee picker
	local fastBeeOpts = { "Auto" }
	for _, b in ipairs(allBees) do
		if b.rarity ~= "Event" then
			table.insert(fastBeeOpts, b.name)
		end
	end
	local fastBeeOpen = false
	local fastBeeWrap = Instance.new("Frame")
	fastBeeWrap.Size = UDim2.new(1, 0, 0, 24)
	fastBeeWrap.LayoutOrder = nextROrder()
	fastBeeWrap.BackgroundTransparency = 1
	fastBeeWrap.ClipsDescendants = true
	fastBeeWrap.Parent = rightPanel

	local fastBeeHdr = Instance.new("TextButton")
	fastBeeHdr.Size = UDim2.new(1, 0, 0, 24)
	fastBeeHdr.BackgroundColor3 = THEME.Card
	fastBeeHdr.BorderSizePixel = 0
	fastBeeHdr.Text = "Fast Bee: " .. (cfg.FastRollBee or "Auto") .. "  v"
	fastBeeHdr.Font = Enum.Font.GothamMedium
	fastBeeHdr.TextSize = 10
	fastBeeHdr.TextColor3 = THEME.Text
	fastBeeHdr.Parent = fastBeeWrap
	corner(fastBeeHdr, 5)

	local fbListH = math.min(#fastBeeOpts * 22 + 4, 130)
	local fastBeeScroll = Instance.new("ScrollingFrame")
	fastBeeScroll.Size = UDim2.new(1, 0, 0, fbListH)
	fastBeeScroll.Position = UDim2.new(0, 0, 0, 26)
	fastBeeScroll.BackgroundColor3 = THEME.Input
	fastBeeScroll.BorderSizePixel = 0
	fastBeeScroll.ScrollBarThickness = 3
	fastBeeScroll.CanvasSize = UDim2.new(0, 0, 0, #fastBeeOpts * 22 + 4)
	fastBeeScroll.Visible = false
	fastBeeScroll.Parent = fastBeeWrap
	corner(fastBeeScroll, 5)

	local fbLayout = Instance.new("UIListLayout")
	fbLayout.SortOrder = Enum.SortOrder.LayoutOrder
	fbLayout.Padding = UDim.new(0, 2)
	fbLayout.Parent = fastBeeScroll

	fastBeeHdr.MouseButton1Click:Connect(function()
		fastBeeOpen = not fastBeeOpen
		fastBeeScroll.Visible = fastBeeOpen
		fastBeeHdr.Text = "Fast Bee: " .. (cfg.FastRollBee or "Auto") .. (fastBeeOpen and "  ^" or "  v")
		fastBeeWrap.Size = fastBeeOpen and UDim2.new(1, 0, 0, 28 + fbListH) or UDim2.new(1, 0, 0, 24)
	end)

	for i, optName in ipairs(fastBeeOpts) do
		local fbBtn = Instance.new("TextButton")
		fbBtn.Size = UDim2.new(1, -4, 0, 20)
		fbBtn.LayoutOrder = i
		fbBtn.BackgroundColor3 = ((cfg.FastRollBee or "Auto") == optName) and THEME.Hover or THEME.Card
		fbBtn.BorderSizePixel = 0
		fbBtn.Text = optName
		fbBtn.Font = Enum.Font.Gotham
		fbBtn.TextSize = 10
		fbBtn.TextColor3 = THEME.Text
		fbBtn.Parent = fastBeeScroll
		corner(fbBtn, 4)
		fbBtn.MouseButton1Click:Connect(function()
			cfg.FastRollBee = optName
			fastBeeOpen = false
			fastBeeScroll.Visible = false
			fastBeeWrap.Size = UDim2.new(1, 0, 0, 24)
			fastBeeHdr.Text = "Fast Bee: " .. optName .. "  v"
			for _, ch in ipairs(fastBeeScroll:GetChildren()) do
				if ch:IsA("TextButton") then
					ch.BackgroundColor3 = (ch.Text == optName) and THEME.Hover or THEME.Card
				end
			end
			ctx.ConfigManager.ScheduleAutoSave()
		end)
	end

	addRightToggle("Stop for Higher Rarity", function() return cfg.FastRollStopHigher ~= false end, function(v) cfg.FastRollStopHigher = v end)

	local rarityCycle = { "Auto", "Epic", "Legendary", "Mythic" }
	local stopRarBtn = Instance.new("TextButton")
	stopRarBtn.Size = UDim2.new(1, 0, 0, 24)
	stopRarBtn.LayoutOrder = nextROrder()
	stopRarBtn.BackgroundColor3 = THEME.Card
	stopRarBtn.BorderSizePixel = 0
	stopRarBtn.Font = Enum.Font.GothamMedium
	stopRarBtn.TextSize = 10
	stopRarBtn.TextColor3 = THEME.Accent
	stopRarBtn.Parent = rightPanel
	corner(stopRarBtn, 5)
	local function refreshStopRarText()
		local r = cfg.FastRollStopRarity or "Auto"
		stopRarBtn.Text = "Stop Rarity: " .. (r == "Auto" and "Auto" or (r .. "+"))
	end
	refreshStopRarText()
	stopRarBtn.MouseButton1Click:Connect(function()
		local cur = cfg.FastRollStopRarity or "Auto"
		local nextIdx = 1
		for idx, val in ipairs(rarityCycle) do
			if val == cur then nextIdx = (idx % #rarityCycle) + 1 break end
		end
		cfg.FastRollStopRarity = rarityCycle[nextIdx]
		refreshStopRarText()
		ctx.ConfigManager.ScheduleAutoSave()
	end)

	addRightSection("Protection")
	addRightToggle("Keep 1st Unique Gifted", function() return cfg.KeepFirstGifted == true end, function(v) cfg.KeepFirstGifted = v end)

	local beeNames = {}
	for _, b in ipairs(allBees) do table.insert(beeNames, b.name) end
	addMultiDropdown("Keep Gifted Dupes", beeNames, cfg.KeepGiftedDupes)
	addMultiDropdown("Never Skip Bees", beeNames, cfg.NeverSkipBees)
	addMultiDropdown("Never Skip Rarities", { "Common", "Rare", "Epic", "Legendary", "Mythic", "Event" }, cfg.NeverSkipRarities)

	addRightSection("Sacrifice Priority")
	local sacLbl = Instance.new("TextLabel")
	sacLbl.Size = UDim2.new(1, 0, 0, 14)
	sacLbl.LayoutOrder = nextROrder()
	sacLbl.BackgroundTransparency = 1
	sacLbl.Font = Enum.Font.GothamMedium
	sacLbl.TextSize = 10
	sacLbl.TextColor3 = THEME.Accent
	sacLbl.TextXAlignment = Enum.TextXAlignment.Left
	sacLbl.Parent = rightPanel

	refreshBrushHeader = function()
		sacLbl.Text = "Selected: " .. brushBee .. (brushGifted and " (Gifted)" or " (Normal)")
	end
	refreshBrushHeader()

	local sacListLbl = Instance.new("TextLabel")
	sacListLbl.Size = UDim2.new(1, 0, 0, 36)
	sacListLbl.AutomaticSize = Enum.AutomaticSize.Y
	sacListLbl.LayoutOrder = nextROrder()
	sacListLbl.BackgroundColor3 = THEME.Input
	sacListLbl.TextWrapped = true
	sacListLbl.Font = Enum.Font.Gotham
	sacListLbl.TextSize = 10
	sacListLbl.TextColor3 = THEME.Text
	sacListLbl.Parent = rightPanel
	corner(sacListLbl, 5)
	local sacPad = Instance.new("UIPadding")
	sacPad.PaddingTop, sacPad.PaddingBottom, sacPad.PaddingLeft, sacPad.PaddingRight = UDim.new(0, 5), UDim.new(0, 5), UDim.new(0, 6), UDim.new(0, 6)
	sacPad.Parent = sacListLbl

	local function refreshSacLabel()
		if #cfg.SacrificePriority == 0 then
			sacListLbl.Text = "Empty (click a bee on left)"
			return
		end
		-- Group consecutive identical entries as "Bee(G) xN" for compact display
		local groups = {}
		for _, entry in ipairs(cfg.SacrificePriority) do
			local b = type(entry) == "table" and entry.bee or tostring(entry)
			local g = type(entry) == "table" and (entry.gifted == true) or false
			local last = groups[#groups]
			if last and last.bee == b and last.gifted == g then
				last.cnt = last.cnt + 1
			else
				table.insert(groups, { bee = b, gifted = g, cnt = 1 })
			end
		end
		local parts = {}
		for _, grp in ipairs(groups) do
			local tag = grp.bee .. (grp.gifted and "(G)" or "") .. (grp.cnt > 1 and (" x" .. grp.cnt) or "")
			table.insert(parts, tag)
		end
		sacListLbl.Text = table.concat(parts, " > ")
	end
	refreshSacLabel()
	ctx.AutoHiveBuilder.OnSacrificeChanged = refreshSacLabel

	local function getOwnedAndSacCounts(beeName, isGifted)
		snap = ctx.HiveData.GetHiveSnapshot()
		local owned, otherOwned = 0, 0
		for _, cell in ipairs(snap.bees) do
			if cell.beeType == beeName then
				if cell.gifted == isGifted then
					owned = owned + 1
				else
					otherOwned = otherOwned + 1
				end
			end
		end
		local inSac = 0
		for _, ex in ipairs(cfg.SacrificePriority) do
			if type(ex) == "table" and ex.bee == beeName and (ex.gifted == true) == isGifted then
				inSac = inSac + 1
			end
		end
		return owned, inSac, otherOwned
	end

	local sacRow = Instance.new("Frame")
	sacRow.Size = UDim2.new(1, 0, 0, 24)
	sacRow.LayoutOrder = nextROrder()
	sacRow.BackgroundTransparency = 1
	sacRow.Parent = rightPanel

	local statusLbl -- forward declaration for add button hints

	local function reportSacLimit(owned, inSac, otherOwned)
		if not statusLbl then return end
		if owned == 0 then
			if otherOwned > 0 then
				statusLbl.Text = string.format("Status: Need %s mode (%d in hive)", brushGifted and "Normal" or "GIFTED", otherOwned)
			else
				statusLbl.Text = string.format("Status: No %s%s in hive", brushGifted and "Gifted " or "", brushBee)
			end
		else
			statusLbl.Text = string.format("Status: Max %d/%d added", inSac, owned)
		end
	end

	local addSacBtn = Instance.new("TextButton")
	addSacBtn.Size = UDim2.new(0.32, 0, 1, 0)
	addSacBtn.BackgroundColor3 = THEME.Card
	addSacBtn.BorderSizePixel = 0
	addSacBtn.Text = "+ Add"
	addSacBtn.Font = Enum.Font.GothamMedium
	addSacBtn.TextSize = 10
	addSacBtn.TextColor3 = THEME.Text
	addSacBtn.Parent = sacRow
	corner(addSacBtn, 4)
	addSacBtn.MouseButton1Click:Connect(function()
		local owned, inSac, otherOwned = getOwnedAndSacCounts(brushBee, brushGifted)
		if inSac >= owned then
			reportSacLimit(owned, inSac, otherOwned)
			return
		end
		table.insert(cfg.SacrificePriority, { bee = brushBee, gifted = brushGifted })
		refreshSacLabel()
		ctx.ConfigManager.ScheduleAutoSave()
	end)

	local addAllSacBtn = Instance.new("TextButton")
	addAllSacBtn.Size = UDim2.new(0.32, 0, 1, 0)
	addAllSacBtn.Position = UDim2.new(0.34, 0, 0, 0)
	addAllSacBtn.BackgroundColor3 = THEME.Card
	addAllSacBtn.BorderSizePixel = 0
	addAllSacBtn.Text = "+ All"
	addAllSacBtn.Font = Enum.Font.GothamMedium
	addAllSacBtn.TextSize = 10
	addAllSacBtn.TextColor3 = THEME.Accent
	addAllSacBtn.Parent = sacRow
	corner(addAllSacBtn, 4)
	addAllSacBtn.MouseButton1Click:Connect(function()
		local owned, inSac, otherOwned = getOwnedAndSacCounts(brushBee, brushGifted)
		local toAdd = owned - inSac
		if toAdd <= 0 then
			reportSacLimit(owned, inSac, otherOwned)
			return
		end
		for _ = 1, toAdd do
			table.insert(cfg.SacrificePriority, { bee = brushBee, gifted = brushGifted })
		end
		refreshSacLabel()
		ctx.ConfigManager.ScheduleAutoSave()
	end)

	local clrSacBtn = Instance.new("TextButton")
	clrSacBtn.Size = UDim2.new(0.32, 0, 1, 0)
	clrSacBtn.Position = UDim2.new(0.68, 0, 0, 0)
	clrSacBtn.BackgroundColor3 = THEME.Card
	clrSacBtn.BorderSizePixel = 0
	clrSacBtn.Text = "Clear"
	clrSacBtn.Font = Enum.Font.GothamMedium
	clrSacBtn.TextSize = 10
	clrSacBtn.TextColor3 = THEME.Danger
	clrSacBtn.Parent = sacRow
	corner(clrSacBtn, 4)
	clrSacBtn.MouseButton1Click:Connect(function()
		table.clear(cfg.SacrificePriority)
		refreshSacLabel()
		ctx.ConfigManager.ScheduleAutoSave()
	end)

	addRightSection("Controls")
	statusLbl = Instance.new("TextLabel")
	statusLbl.Size = UDim2.new(1, 0, 0, 22)
	statusLbl.LayoutOrder = nextROrder()
	statusLbl.BackgroundColor3 = THEME.Input
	statusLbl.Text = "Status: " .. ctx.AutoHiveBuilder.Status
	statusLbl.Font = Enum.Font.Gotham
	statusLbl.TextSize = 10
	statusLbl.TextColor3 = THEME.Accent
	statusLbl.Parent = rightPanel
	corner(statusLbl, 4)

	ctx.AutoHiveBuilder.OnStatusChanged = function(msg)
		if statusLbl and statusLbl.Parent then
			statusLbl.Text = "Status: " .. msg
		end
	end

	ctx.AutoHiveBuilder.OnHiveChanged = function(col, row, beeType, gifted)
		if not cfg.HasCustomTargets then
			syncTargetsFromHive(ctx.HiveData.GetHiveSnapshot())
		end
		if not builderGui or not builderGui.Enabled then return end
		local slotKey = tostring(col) .. ":" .. tostring(row)
		local s = hexSlots[slotKey]
		if s and beeType then
			local prev = s.cellData
			updateHexSlot(slotKey, false, {
				col = col,
				row = row,
				beeType = beeType,
				gifted = (gifted == true),
				level = (prev and prev.level) or 1,
				mutas = prev and prev.mutas or nil,
			})
		else
			renderHiveGrid()
		end
		updateBeeCounters()
		if giftPanel.Visible then
			refreshGiftOrderUI()
		end
	end

	local startBtn = Instance.new("TextButton")
	startBtn.Size = UDim2.new(1, 0, 0, 28)
	startBtn.LayoutOrder = nextROrder()
	startBtn.BackgroundColor3 = THEME.Success
	startBtn.BorderSizePixel = 0
	startBtn.Text = "Start Roll"
	startBtn.Font = Enum.Font.GothamBold
	startBtn.TextSize = 11
	startBtn.TextColor3 = THEME.Text
	startBtn.Parent = rightPanel
	corner(startBtn, 5)
	startBtn.MouseButton1Click:Connect(function() ctx.AutoHiveBuilder.Start() end)

	local stopBtn = Instance.new("TextButton")
	stopBtn.Size = UDim2.new(1, 0, 0, 28)
	stopBtn.LayoutOrder = nextROrder()
	stopBtn.BackgroundColor3 = THEME.Danger
	stopBtn.BorderSizePixel = 0
	stopBtn.Text = "Stop Roll"
	stopBtn.Font = Enum.Font.GothamBold
	stopBtn.TextSize = 11
	stopBtn.TextColor3 = THEME.Text
	stopBtn.Parent = rightPanel
	corner(stopBtn, 5)
	stopBtn.MouseButton1Click:Connect(function() ctx.AutoHiveBuilder.Stop() end)

	local syncRow = Instance.new("Frame")
	syncRow.Size = UDim2.new(1, 0, 0, 24)
	syncRow.LayoutOrder = nextROrder()
	syncRow.BackgroundTransparency = 1
	syncRow.Parent = rightPanel

	local syncHiveBtn = Instance.new("TextButton")
	syncHiveBtn.Size = UDim2.new(0.5, -2, 1, 0)
	syncHiveBtn.BackgroundColor3 = THEME.Card
	syncHiveBtn.BorderSizePixel = 0
	syncHiveBtn.Text = "Sync from Hive"
	syncHiveBtn.Font = Enum.Font.GothamMedium
	syncHiveBtn.TextSize = 10
	syncHiveBtn.TextColor3 = THEME.Accent
	syncHiveBtn.Parent = syncRow
	corner(syncHiveBtn, 4)
	syncHiveBtn.MouseButton1Click:Connect(function()
		task.spawn(function()
			ctx.State.RefreshStats()
			snap = ctx.HiveData.GetHiveSnapshot()
			syncTargetsFromHive(snap)
			renderHiveGrid()
			updateBeeCounters()
		end)
	end)

	local clearTargetsBtn = Instance.new("TextButton")
	clearTargetsBtn.Size = UDim2.new(0.5, -2, 1, 0)
	clearTargetsBtn.Position = UDim2.new(0.5, 2, 0, 0)
	clearTargetsBtn.BackgroundColor3 = THEME.Card
	clearTargetsBtn.BorderSizePixel = 0
	clearTargetsBtn.Text = "Clear"
	clearTargetsBtn.Font = Enum.Font.GothamMedium
	clearTargetsBtn.TextSize = 10
	clearTargetsBtn.TextColor3 = THEME.Danger
	clearTargetsBtn.Parent = syncRow
	corner(clearTargetsBtn, 4)
	clearTargetsBtn.MouseButton1Click:Connect(function()
		table.clear(cfg.TargetBees)
		cfg.HasCustomTargets = true
		ctx.ConfigManager.ScheduleAutoSave()
		refreshTargetColors()
	end)

	-- Live sync on manual egg hatch / royal jelly roll / reopen
	local beePopup = ReplicatedStorage.Events:WaitForChild("BeePopup")
	ctx.State.TrackConnection(beePopup.OnClientEvent:Connect(function(newBee, _, _, newGifted, success, cCol, cRow)
		if ctx.AutoHiveBuilder.Running or not builderGui or not builderGui.Enabled then return end
		if success ~= false and newBee and cCol and cRow then
			local clean = tostring(newBee):gsub("^%s*(.-)%s*$", "%1"):gsub("%s+Bee$", "")
			local slotKey = tostring(cCol) .. ":" .. tostring(cRow)
			local s = hexSlots[slotKey]
			local prev = s and s.cellData
			updateHexSlot(slotKey, false, {
				col = tonumber(cCol),
				row = tonumber(cRow),
				beeType = clean,
				gifted = (newGifted == true),
				level = (prev and prev.level) or 1,
				mutas = prev and prev.mutas or nil,
			})
		end
		task.delay(0.25, function()
			if builderGui and builderGui.Enabled and not ctx.AutoHiveBuilder.Running then
				if not cfg.HasCustomTargets then
					syncTargetsFromHive(ctx.HiveData.GetHiveSnapshot())
				end
				renderHiveGrid()
				updateBeeCounters()
			end
		end)
	end))

	local function syncWithServerAsync()
		task.spawn(function()
			ctx.State.RefreshStats()
			if builderGui and builderGui.Enabled and not ctx.AutoHiveBuilder.Running then
				snap = ctx.HiveData.GetHiveSnapshot()
				if (not cfg.HasCustomTargets or next(cfg.TargetBees) == nil) and #snap.bees > 0 then
					syncTargetsFromHive(snap)
				end
				renderHiveGrid()
				updateBeeCounters()
			end
		end)
	end

	ctx.State.TrackConnection(gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if gui.Enabled then
			renderHiveGrid()
			updateBeeCounters()
			syncWithServerAsync()
		end
	end))

	refreshBeeList()
	renderHiveGrid()
	syncWithServerAsync()
end

function HiveBuilderWindow.Destroy()
	if builderGui then
		pcall(function() builderGui:Destroy() end)
		builderGui = nil
	end
end

return HiveBuilderWindow
