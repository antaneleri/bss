local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local Import = ...
local UI = Import("ui/Components.lua")

local TAB_PATHS = {
	"ui/tabs/TeleportTab.lua",
	"ui/tabs/FeedTab.lua",
	"ui/tabs/HiveBuilderTab.lua",
	"ui/tabs/ShopsTab.lua",
	"ui/tabs/StickerStackTab.lua",
	"ui/tabs/AmuletsTab.lua",
	"ui/tabs/WebhookTab.lua",
	"ui/tabs/ConfigsTab.lua",
}

local Interface = {
	RefreshAll = UI.RefreshAll,
}
local rootGui = nil

function Interface.Build(ctx)
	Interface.Destroy()

	local theme = UI.THEME
	local gui = Instance.new("ScreenGui")
	gui.Name = "BSS_Suite_UI"
	gui.ResetOnSpawn = false
	gui.Parent = (typeof(gethui) == "function" and gethui()) or CoreGui
	rootGui = gui

	local main = Instance.new("Frame")
	main.Size = UDim2.fromOffset(660, 450)
	main.Position = UDim2.new(0.5, -330, 0.5, -225)
	main.BackgroundColor3 = theme.Bg
	main.BorderSizePixel = 0
	main.Parent = gui
	UI.AddCorner(main, 10)

	local togglePill = Instance.new("TextButton")
	togglePill.Size = UDim2.fromOffset(92, 30)
	togglePill.Position = UDim2.new(0, 20, 0, 90)
	togglePill.BackgroundColor3 = theme.Surface
	togglePill.BorderSizePixel = 0
	togglePill.Text = "BSS Menu"
	togglePill.Font = Enum.Font.GothamBold
	togglePill.TextSize = 12
	togglePill.TextColor3 = theme.Accent
	togglePill.Parent = gui
	UI.AddCorner(togglePill, 8)
	UI.MakeDraggable(ctx, togglePill, togglePill)

	local statusHud = Instance.new("Frame")
	statusHud.Name = "StatusHUD"
	statusHud.Size = UDim2.fromOffset(270, 44)
	statusHud.AnchorPoint = Vector2.new(1, 1)
	statusHud.Position = UDim2.new(1, -18, 1, -18)
	statusHud.BackgroundColor3 = theme.Surface
	statusHud.BorderSizePixel = 0
	statusHud.Visible = (ctx.Config.UI and ctx.Config.UI.ShowStatus ~= false)
	statusHud.Parent = gui
	UI.AddCorner(statusHud, 8)
	UI.MakeDraggable(ctx, statusHud, statusHud)

	local statusAccent = Instance.new("Frame")
	statusAccent.Size = UDim2.new(0, 3, 1, -12)
	statusAccent.Position = UDim2.new(0, 6, 0, 6)
	statusAccent.BackgroundColor3 = theme.Accent
	statusAccent.BorderSizePixel = 0
	statusAccent.Parent = statusHud
	UI.AddCorner(statusAccent, 2)

	local statusHeader = Instance.new("TextLabel")
	statusHeader.Size = UDim2.new(1, -22, 0, 14)
	statusHeader.Position = UDim2.new(0, 15, 0, 5)
	statusHeader.BackgroundTransparency = 1
	statusHeader.Text = "STATUS • Suite"
	statusHeader.Font = Enum.Font.GothamBold
	statusHeader.TextSize = 10
	statusHeader.TextColor3 = theme.Muted
	statusHeader.TextXAlignment = Enum.TextXAlignment.Left
	statusHeader.Parent = statusHud

	local statusBody = Instance.new("TextLabel")
	statusBody.Size = UDim2.new(1, -22, 0, 18)
	statusBody.Position = UDim2.new(0, 15, 0, 20)
	statusBody.BackgroundTransparency = 1
	statusBody.Text = "Idle"
	statusBody.Font = Enum.Font.GothamMedium
	statusBody.TextSize = 12
	statusBody.TextColor3 = theme.Text
	statusBody.TextXAlignment = Enum.TextXAlignment.Left
	statusBody.TextTruncate = Enum.TextTruncate.AtEnd
	statusBody.Parent = statusHud

	ctx.State.OnStatusChanged(function(source, text)
		if statusHud and statusHud.Parent then
			statusHeader.Text = "STATUS • " .. tostring(source)
			statusBody.Text = tostring(text)
		end
	end)

	UI.OnRefresh(function()
		if statusHud and statusHud.Parent then
			statusHud.Visible = (ctx.Config.UI and ctx.Config.UI.ShowStatus ~= false)
		end
	end)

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
	header.BackgroundColor3 = theme.Surface
	header.BorderSizePixel = 0
	header.Parent = main
	UI.AddCorner(header, 10)
	UI.MakeDraggable(ctx, header, main)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -170, 1, 0)
	title.Position = UDim2.new(0, 14, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "BSS Suite  •  " .. ctx.State.LocalPlayer.Name
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextColor3 = theme.Accent
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	local hideBtn = Instance.new("TextButton")
	hideBtn.Size = UDim2.fromOffset(56, 24)
	hideBtn.Position = UDim2.new(1, -138, 0.5, -12)
	hideBtn.BackgroundColor3 = theme.Card
	hideBtn.BorderSizePixel = 0
	hideBtn.Text = "Hide"
	hideBtn.Font = Enum.Font.GothamMedium
	hideBtn.TextSize = 11
	hideBtn.TextColor3 = theme.Text
	hideBtn.Parent = header
	UI.AddCorner(hideBtn, 6)
	hideBtn.MouseButton1Click:Connect(toggleMenu)

	local unloadBtn = Instance.new("TextButton")
	unloadBtn.Size = UDim2.fromOffset(66, 24)
	unloadBtn.Position = UDim2.new(1, -74, 0.5, -12)
	unloadBtn.BackgroundColor3 = theme.Danger
	unloadBtn.BorderSizePixel = 0
	unloadBtn.Text = "Unload"
	unloadBtn.Font = Enum.Font.GothamBold
	unloadBtn.TextSize = 11
	unloadBtn.TextColor3 = theme.Text
	unloadBtn.Parent = header
	UI.AddCorner(unloadBtn, 6)
	unloadBtn.MouseButton1Click:Connect(ctx.Unload)

	local sidebar = Instance.new("Frame")
	sidebar.Size = UDim2.new(0, 118, 1, -56)
	sidebar.Position = UDim2.new(0, 10, 0, 48)
	sidebar.BackgroundColor3 = theme.Surface
	sidebar.BorderSizePixel = 0
	sidebar.Parent = main
	UI.AddCorner(sidebar, 8)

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
		page.ScrollBarImageColor3 = theme.Scroll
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
		tabBtn.LayoutOrder = UI.NextOrder(sidebar)
		tabBtn.BackgroundColor3 = theme.Card
		tabBtn.BorderSizePixel = 0
		tabBtn.Text = name
		tabBtn.Font = Enum.Font.GothamMedium
		tabBtn.TextSize = 12
		tabBtn.TextColor3 = theme.Muted
		tabBtn.Parent = sidebar
		UI.AddCorner(tabBtn, 6)
		tabBtns[name] = tabBtn

		tabBtn.MouseButton1Click:Connect(function()
			for n, p in pairs(pages) do
				p.Visible = (n == name)
				tabBtns[n].TextColor3 = (n == name) and theme.Accent or theme.Muted
			end
		end)
		return page
	end

	for i, path in ipairs(TAB_PATHS) do
		local tabMod = Import(path)
		local page = createTab(tabMod.Title)
		tabMod.Build(ctx, page)
		if i == 1 then
			page.Visible = true
			tabBtns[tabMod.Title].TextColor3 = theme.Accent
		end
	end
end

function Interface.Destroy()
	UI.Reset()
	if rootGui then
		pcall(function() rootGui:Destroy() end)
		rootGui = nil
	end
end

return Interface
