local UserInputService = game:GetService("UserInputService")

local UI = {}
local orderCounters = {}
local refreshCallbacks = {}
local suppressSync = false

-- Soft, low-contrast desktop slate palette (1920x1080)
UI.THEME = {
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

function UI.NextOrder(parent)
	orderCounters[parent] = (orderCounters[parent] or 0) + 1
	return orderCounters[parent]
end

function UI.AddCorner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 6)
	c.Parent = parent
end

function UI.MakeDraggable(ctx, handle, target)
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

function UI.AddSection(parent, text)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 20)
	lbl.LayoutOrder = UI.NextOrder(parent)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.TextColor3 = UI.THEME.Muted
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = parent
end

function UI.AddButton(parent, text, callback, bgColor)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
	btn.LayoutOrder = UI.NextOrder(parent)
	btn.BackgroundColor3 = bgColor or UI.THEME.Card
	btn.BorderSizePixel = 0
	btn.Text = text
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 13
	btn.TextColor3 = UI.THEME.Text
	btn.AutoButtonColor = true
	btn.Parent = parent
	UI.AddCorner(btn, 6)
	btn.MouseButton1Click:Connect(function()
		task.spawn(callback)
	end)
	return btn
end

function UI.AddToggle(ctx, parent, text, getter, setter)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
	btn.LayoutOrder = UI.NextOrder(parent)
	btn.BackgroundColor3 = UI.THEME.Card
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Parent = parent
	UI.AddCorner(btn, 6)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -56, 1, 0)
	lbl.Position = UDim2.new(0, 12, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 13
	lbl.TextColor3 = UI.THEME.Text
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = btn

	local pill = Instance.new("Frame")
	pill.Size = UDim2.new(0, 36, 0, 18)
	pill.Position = UDim2.new(1, -46, 0.5, -9)
	pill.BorderSizePixel = 0
	pill.Parent = btn
	UI.AddCorner(pill, 9)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.new(0, 12, 0, 12)
	knob.BackgroundColor3 = UI.THEME.Text
	knob.BorderSizePixel = 0
	knob.Parent = pill
	UI.AddCorner(knob, 6)

	local function refresh()
		local state = getter() == true
		pill.BackgroundColor3 = state and UI.THEME.Success or UI.THEME.Input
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

function UI.AddSlider(ctx, parent, text, minVal, maxVal, getter, setter)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 50)
	card.LayoutOrder = UI.NextOrder(parent)
	card.BackgroundColor3 = UI.THEME.Card
	card.BorderSizePixel = 0
	card.Parent = parent
	UI.AddCorner(card, 6)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -24, 0, 22)
	lbl.Position = UDim2.new(0, 12, 0, 4)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 13
	lbl.TextColor3 = UI.THEME.Text
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = card

	local track = Instance.new("TextButton")
	track.Size = UDim2.new(1, -24, 0, 8)
	track.Position = UDim2.new(0, 12, 0, 32)
	track.BackgroundColor3 = UI.THEME.Input
	track.BorderSizePixel = 0
	track.Text = ""
	track.AutoButtonColor = false
	track.Parent = card
	UI.AddCorner(track, 4)

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = UI.THEME.Accent
	fill.BorderSizePixel = 0
	fill.Parent = track
	UI.AddCorner(fill, 4)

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

function UI.AddInput(ctx, parent, labelText, placeholder, getter, setter, skipAutoSave)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 56)
	card.LayoutOrder = UI.NextOrder(parent)
	card.BackgroundColor3 = UI.THEME.Card
	card.BorderSizePixel = 0
	card.Parent = parent
	UI.AddCorner(card, 6)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -20, 0, 20)
	lbl.Position = UDim2.new(0, 10, 0, 4)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 12
	lbl.TextColor3 = UI.THEME.Muted
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = card

	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, -20, 0, 24)
	box.Position = UDim2.new(0, 10, 0, 26)
	box.BackgroundColor3 = UI.THEME.Input
	box.BorderSizePixel = 0
	box.ClearTextOnFocus = false
	box.ClipsDescendants = true
	box.PlaceholderText = placeholder or ""
	box.PlaceholderColor3 = UI.THEME.Muted
	box.Font = Enum.Font.Gotham
	box.TextSize = 12
	box.TextColor3 = UI.THEME.Text
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.Parent = card
	UI.AddCorner(box, 4)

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

	box:GetPropertyChangedSignal("Text"):Connect(function()
		if suppressSync then return end
		setter(box.Text)
		if not skipAutoSave then
			ctx.ConfigManager.ScheduleAutoSave()
		end
	end)
	return box, refresh
end

function UI.AddDropdown(parent, labelText, options, defaultOption, onSelected)
	local selected = defaultOption or options[1] or ""
	local isOpen = false
	local itemH = 28
	local listHeight = 34

	local wrapper = Instance.new("Frame")
	wrapper.Size = UDim2.new(1, 0, 0, 34)
	wrapper.LayoutOrder = UI.NextOrder(parent)
	wrapper.BackgroundTransparency = 1
	wrapper.ClipsDescendants = true
	wrapper.Parent = parent

	local header = Instance.new("TextButton")
	header.Size = UDim2.new(1, 0, 0, 34)
	header.BackgroundColor3 = UI.THEME.Card
	header.BorderSizePixel = 0
	header.Text = ""
	header.AutoButtonColor = false
	header.Parent = wrapper
	UI.AddCorner(header, 6)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -34, 1, 0)
	titleLbl.Position = UDim2.new(0, 12, 0, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamMedium
	titleLbl.TextSize = 13
	titleLbl.TextColor3 = UI.THEME.Text
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = header

	local arrow = Instance.new("TextLabel")
	arrow.Size = UDim2.new(0, 24, 1, 0)
	arrow.Position = UDim2.new(1, -28, 0, 0)
	arrow.BackgroundTransparency = 1
	arrow.Text = "v"
	arrow.Font = Enum.Font.GothamBold
	arrow.TextSize = 12
	arrow.TextColor3 = UI.THEME.Muted
	arrow.Parent = header

	local listFrame = Instance.new("ScrollingFrame")
	listFrame.Position = UDim2.new(0, 0, 0, 38)
	listFrame.BackgroundColor3 = UI.THEME.Surface
	listFrame.BorderSizePixel = 0
	listFrame.ScrollBarThickness = 4
	listFrame.ScrollBarImageColor3 = UI.THEME.Scroll
	listFrame.Visible = false
	listFrame.Parent = wrapper
	UI.AddCorner(listFrame, 6)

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
			optBtn.BackgroundColor3 = (opt == selected) and UI.THEME.Card or UI.THEME.Input
			optBtn.BorderSizePixel = 0
			optBtn.Text = opt
			optBtn.Font = Enum.Font.Gotham
			optBtn.TextSize = 12
			optBtn.TextColor3 = (opt == selected) and UI.THEME.Accent or UI.THEME.Text
			optBtn.Parent = listFrame
			UI.AddCorner(optBtn, 4)

			optBtn.MouseButton1Click:Connect(function()
				selected = opt
				titleLbl.Text = labelText .. ": " .. selected
				for _, ch in ipairs(listFrame:GetChildren()) do
					if ch:IsA("TextButton") then
						ch.BackgroundColor3 = (ch.Text == selected) and UI.THEME.Card or UI.THEME.Input
						ch.TextColor3 = (ch.Text == selected) and UI.THEME.Accent or UI.THEME.Text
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

function UI.OnRefresh(fn)
	if type(fn) == "function" then
		table.insert(refreshCallbacks, fn)
	end
end

function UI.RefreshAll()
	for _, fn in ipairs(refreshCallbacks) do
		pcall(fn)
	end
end

function UI.Reset()
	table.clear(orderCounters)
	table.clear(refreshCallbacks)
end

return UI
