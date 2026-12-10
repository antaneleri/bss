local Import = ...
local UI = Import("ui/Components.lua")

return {
	Title = "Shops",
	Build = function(ctx, page)
		local theme = UI.THEME
		local sCfg = ctx.Config.Shops
		local Shops = ctx.Shops

		UI.AddSection(page, "Dispenser Shop")

		local infoLbl = Instance.new("TextLabel")
		infoLbl.Size = UDim2.new(1, 0, 0, 38)
		infoLbl.LayoutOrder = UI.NextOrder(page)
		infoLbl.BackgroundColor3 = theme.Input
		infoLbl.BorderSizePixel = 0
		infoLbl.TextWrapped = true
		infoLbl.Font = Enum.Font.GothamMedium
		infoLbl.TextSize = 11
		infoLbl.TextColor3 = theme.Text
		infoLbl.Parent = page
		UI.AddCorner(infoLbl, 6)

		local buyPreviewLbl, topUpPreviewLbl
		local claimInfoLbl

		local function refreshShopUI()
			local shopKey = sCfg.SelectedShop or Shops.OrderedNames[1]
			local def = Shops.Defs[shopKey]
			if not def then return end

			local stats = ctx.State.GetStats()
			local owned = Shops.GetOwned(shopKey, stats)
			local bal = Shops.GetBalance(def.currency, stats)
			local maxAff = Shops.GetMaxAffordable(shopKey, stats)

			infoLbl.Text = string.format(
				"In Bag: %s %s  |  Balance: %s %s\nMax Affordable: %s",
				Shops.FormatNum(owned), def.displayItem,
				Shops.FormatNum(bal), def.currency,
				Shops.FormatNum(maxAff)
			)

			if buyPreviewLbl then
				local amt = math.floor(tonumber(sCfg.BuyAmount) or 0)
				if amt <= 0 then
					buyPreviewLbl.Text = "Cost: Enter amount > 0"
					buyPreviewLbl.TextColor3 = theme.Muted
				else
					local c = Shops.GetCost(shopKey, amt, stats)
					if c.limitReached then
						buyPreviewLbl.Text = "Cost: Exceeds purchase limit"
						buyPreviewLbl.TextColor3 = theme.Danger
					elseif c.amount > bal then
						buyPreviewLbl.Text = string.format("Cost: %s %s (Not enough!)", Shops.FormatNum(c.amount), c.currency)
						buyPreviewLbl.TextColor3 = theme.Danger
					else
						buyPreviewLbl.Text = string.format("Cost: %s %s", Shops.FormatNum(c.amount), c.currency)
						buyPreviewLbl.TextColor3 = theme.Success
					end
				end
			end

			if topUpPreviewLbl then
				local tgt = math.floor(tonumber(sCfg.TopUpTarget) or 0)
				if tgt <= 0 then
					topUpPreviewLbl.Text = string.format("Top-Up: Enter target > %s", Shops.FormatNum(owned))
					topUpPreviewLbl.TextColor3 = theme.Muted
				elseif tgt <= owned then
					topUpPreviewLbl.Text = string.format("Invalid: must be > %s (in bag)", Shops.FormatNum(owned))
					topUpPreviewLbl.TextColor3 = theme.Danger
				else
					local delta = tgt - owned
					local c = Shops.GetCost(shopKey, delta, stats)
					if c.limitReached then
						topUpPreviewLbl.Text = string.format("+%s -> Exceeds purchase limit", Shops.FormatNum(delta))
						topUpPreviewLbl.TextColor3 = theme.Danger
					elseif c.amount > bal then
						topUpPreviewLbl.Text = string.format("Will buy +%s | Cost: %s %s (Not enough!)", Shops.FormatNum(delta), Shops.FormatNum(c.amount), c.currency)
						topUpPreviewLbl.TextColor3 = theme.Danger
					else
						topUpPreviewLbl.Text = string.format("Will buy +%s | Cost: %s %s", Shops.FormatNum(delta), Shops.FormatNum(c.amount), c.currency)
						topUpPreviewLbl.TextColor3 = theme.Success
					end
				end
			end

			if claimInfoLbl then
				local vSt = Shops.GetClaimState("Vicious", stats)
				local gSt = Shops.GetClaimState("Gummy", stats)
				local vTxt = vSt.claimed and "Claimed" or string.format("%d/%d Stingers", vSt.ownedResource, vSt.costAmount)
				local gTxt = gSt.claimed and "Claimed" or string.format("%d/%d Gumdrops", gSt.ownedResource, gSt.costAmount)
				claimInfoLbl.Text = string.format("Vicious: %s  |  Gummy: %s", vTxt, gTxt)
			end
		end

		local shopDrop = UI.AddDropdown(page, "Shop", Shops.OrderedNames, sCfg.SelectedShop or Shops.OrderedNames[1], function(choice)
			sCfg.SelectedShop = choice
			ctx.ConfigManager.ScheduleAutoSave()
			refreshShopUI()
		end)

		-- Input 1: Direct Buy Amount
		UI.AddInput(ctx, page, "Buy Amount (+N)", "e.g. 100",
			function() return tostring(sCfg.BuyAmount or 10) end,
			function(t)
				sCfg.BuyAmount = math.max(0, math.floor(tonumber(t) or 0))
				refreshShopUI()
			end
		)

		buyPreviewLbl = Instance.new("TextLabel")
		buyPreviewLbl.Size = UDim2.new(1, 0, 0, 18)
		buyPreviewLbl.LayoutOrder = UI.NextOrder(page)
		buyPreviewLbl.BackgroundTransparency = 1
		buyPreviewLbl.Font = Enum.Font.GothamMedium
		buyPreviewLbl.TextSize = 11
		buyPreviewLbl.TextXAlignment = Enum.TextXAlignment.Left
		buyPreviewLbl.Parent = page

		UI.AddButton(page, "Buy Amount", function()
			Shops.Buy(sCfg.SelectedShop, sCfg.BuyAmount)
			refreshShopUI()
		end, theme.Success)

		-- Input 2: Top-Up To Target
		UI.AddInput(ctx, page, "Top-Up To (Target > In Bag)", "e.g. 1000",
			function() return (tonumber(sCfg.TopUpTarget) or 0) > 0 and tostring(sCfg.TopUpTarget) or "" end,
			function(t)
				sCfg.TopUpTarget = math.max(0, math.floor(tonumber(t) or 0))
				refreshShopUI()
			end
		)

		topUpPreviewLbl = Instance.new("TextLabel")
		topUpPreviewLbl.Size = UDim2.new(1, 0, 0, 18)
		topUpPreviewLbl.LayoutOrder = UI.NextOrder(page)
		topUpPreviewLbl.BackgroundTransparency = 1
		topUpPreviewLbl.Font = Enum.Font.GothamMedium
		topUpPreviewLbl.TextSize = 11
		topUpPreviewLbl.TextXAlignment = Enum.TextXAlignment.Left
		topUpPreviewLbl.Parent = page

		UI.AddButton(page, "Top-Up to Target", function()
			Shops.BuyTopUp(sCfg.SelectedShop, sCfg.TopUpTarget)
			refreshShopUI()
		end, theme.Accent)

		UI.AddButton(page, "Stop Shop Task", function()
			Shops.Stop()
		end, theme.Danger)

		UI.AddSection(page, "Event Bee Claimers")

		claimInfoLbl = Instance.new("TextLabel")
		claimInfoLbl.Size = UDim2.new(1, 0, 0, 26)
		claimInfoLbl.LayoutOrder = UI.NextOrder(page)
		claimInfoLbl.BackgroundColor3 = theme.Input
		claimInfoLbl.BorderSizePixel = 0
		claimInfoLbl.Font = Enum.Font.GothamMedium
		claimInfoLbl.TextSize = 11
		claimInfoLbl.TextColor3 = theme.Text
		claimInfoLbl.Parent = page
		UI.AddCorner(claimInfoLbl, 6)

		UI.AddButton(page, "Claim Vicious Bee (250 Stingers)", function()
			Shops.ClaimVicious()
			refreshShopUI()
		end, theme.Card)

		UI.AddButton(page, "Claim Gummy Bee (2500 Gumdrops)", function()
			Shops.ClaimGummy()
			refreshShopUI()
		end, theme.Card)

		UI.OnRefresh(function()
			shopDrop.SetOptions(Shops.OrderedNames, sCfg.SelectedShop or Shops.OrderedNames[1])
			refreshShopUI()
		end)
		ctx.State.TrackConnection(page:GetPropertyChangedSignal("Visible"):Connect(function()
			if page.Visible then
				refreshShopUI()
			end
		end))

		refreshShopUI()
	end,
}
