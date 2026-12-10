local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StatCache = require(ReplicatedStorage:WaitForChild("ClientStatCache"))

local State = {
	LocalPlayer = Players.LocalPlayer,
	Connections = {},
	Instances = {},
	CurrentStatusSource = "Suite",
	CurrentStatusText = "Idle",
}

local latestStats = nil
local cellPatches = {}
local statusListeners = {}
local popupTrackerStarted = false

local function cleanBee(name)
	return tostring(name or ""):gsub("^%s*(.-)%s*$", "%1"):gsub("%s+Bee$", "")
end

local function ensurePopupTracker()
	if popupTrackerStarted then return end
	popupTrackerStarted = true
	local events = ReplicatedStorage:FindFirstChild("Events")
	local beePopup = events and events:FindFirstChild("BeePopup")
	if beePopup then
		State.TrackConnection(beePopup.OnClientEvent:Connect(function(newBee, _, _, newGifted, success, cCol, cRow)
			if success ~= false and newBee and cCol and cRow then
				local col, row = tonumber(cCol), tonumber(cRow)
				if col and row then
					State.PatchCell(col, row, cleanBee(newBee), newGifted == true)
				end
			end
		end))
	end
end

function State.PatchCell(col, row, beeType, gifted)
	if not col or not row or not beeType or beeType == "" then return end
	cellPatches[tostring(col) .. ":" .. tostring(row)] = {
		beeType = cleanBee(beeType),
		gifted = (gifted == true),
	}
end

function State.GetCellPatches()
	return cellPatches
end

function State.GetStats()
	ensurePopupTracker()
	return latestStats or StatCache:Get()
end

function State.RefreshStats()
	ensurePopupTracker()
	local retrieve = ReplicatedStorage.Events:FindFirstChild("RetrievePlayerStats")
	if retrieve then
		local ok, res = pcall(retrieve.InvokeServer, retrieve)
		if ok and type(res) == "table" and res.Honeycomb then
			latestStats = res
			table.clear(cellPatches)
			return res
		end
	end
	return latestStats or StatCache:Get()
end

function State.ApplyConstructResult(itemName, newEggCount, newHoneycomb)
	local stats = latestStats or StatCache:Get()
	if type(stats) == "table" then
		if type(stats.Eggs) == "table" and itemName and type(newEggCount) == "number" then
			stats.Eggs[itemName] = newEggCount
		end
		if type(newHoneycomb) == "table" then
			stats.Honeycomb = newHoneycomb
			latestStats = stats
			table.clear(cellPatches)
		end
	end
	return stats
end

function State.TrackConnection(conn)
	if conn then
		table.insert(State.Connections, conn)
	end
	return conn
end

function State.TrackInstance(inst)
	if inst then
		table.insert(State.Instances, inst)
	end
	return inst
end

function State.ClickButton(btn)
	if not btn then return false end
	local signals = { btn.MouseButton1Click, btn.Activated, btn.MouseButton1Down }
	if typeof(getconnections) == "function" then
		for _, sig in ipairs(signals) do
			local conns = getconnections(sig)
			if #conns > 0 then
				if typeof(firesignal) == "function" then
					firesignal(sig)
				else
					for _, c in ipairs(conns) do
						c:Fire()
					end
				end
				return true
			end
		end
	elseif typeof(firesignal) == "function" then
		firesignal(btn.MouseButton1Click)
		return true
	end
	return false
end

function State.SetStatus(source, text)
	State.CurrentStatusSource = tostring(source or "Suite")
	State.CurrentStatusText = tostring(text or "Idle")
	for _, fn in ipairs(statusListeners) do
		pcall(fn, State.CurrentStatusSource, State.CurrentStatusText)
	end
end

function State.OnStatusChanged(fn)
	if type(fn) == "function" then
		table.insert(statusListeners, fn)
		pcall(fn, State.CurrentStatusSource, State.CurrentStatusText)
	end
end

function State.Cleanup()
	popupTrackerStarted = false
	latestStats = nil
	table.clear(cellPatches)
	table.clear(statusListeners)
	State.CurrentStatusSource = "Suite"
	State.CurrentStatusText = "Idle"
	for _, conn in ipairs(State.Connections) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(State.Connections)

	for _, inst in ipairs(State.Instances) do
		pcall(function() inst:Destroy() end)
	end
	table.clear(State.Instances)
end

return State
