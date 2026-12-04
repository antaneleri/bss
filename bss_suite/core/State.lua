local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StatCache = require(ReplicatedStorage:WaitForChild("ClientStatCache"))

local State = {
	LocalPlayer = Players.LocalPlayer,
	Connections = {},
	Instances = {},
}

function State.GetStats()
	return StatCache:Get()
end

function State.RefreshStats()
	local retrieve = ReplicatedStorage.Events:FindFirstChild("RetrievePlayerStats")
	if retrieve then
		pcall(retrieve.InvokeServer, retrieve)
	end
	return StatCache:Get()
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

function State.Cleanup()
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