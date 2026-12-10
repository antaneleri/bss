local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local Import = ...
local Config = Import("core/Config.lua")
local State = Import("core/State.lua")

local Tween = {}
local activeTween = nil
local noclipConn = nil
local savedCollide = {}
local cachedAtlasStopBtn = nil
local atlasLocks = {}
local atlasPaused = false

local function trimLower(str)
	return (tostring(str or ""):gsub("^%s*(.-)%s*$", "%1"):lower())
end

local function findAtlasToggle()
	if cachedAtlasStopBtn and cachedAtlasStopBtn.Parent then
		return cachedAtlasStopBtn
	end

	local robloxGui = CoreGui:FindFirstChild("RobloxGui")
	if not robloxGui then return nil end

	local window, homeBtn
	for _, gui in ipairs(robloxGui:GetChildren()) do
		local win = gui:FindFirstChild("Window")
		local tb = win and win:FindFirstChild("TabButtons")
		local sf = tb and tb:FindFirstChild("ScrollingFrame")
		if sf then
			for _, obj in ipairs(sf:GetDescendants()) do
				if obj:IsA("GuiButton") and trimLower(obj.Text) == "home" then
					window, homeBtn = win, obj
					break
				end
			end
		end
		if window then break end
	end
	if not window then return nil end

	local function findStopBtn()
		for _, d in ipairs(window:GetDescendants()) do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and trimLower(d.Text) == "stop everything" then
				return (d:IsA("GuiButton") and d)
					or d:FindFirstAncestorWhichIsA("GuiButton")
					or (d.Parent and d.Parent:FindFirstChildWhichIsA("GuiButton", true))
					or (d.Parent and d.Parent.Parent and d.Parent.Parent:FindFirstChildWhichIsA("GuiButton"))
			end
		end
		return nil
	end

	local stopBtn = findStopBtn()
	if not stopBtn and homeBtn then
		State.ClickButton(homeBtn)
		task.wait(0.1)
		stopBtn = findStopBtn()
	end

	if stopBtn then
		cachedAtlasStopBtn = stopBtn
	end
	return stopBtn
end

local function setAtlasPaused(shouldPause)
	if atlasPaused == shouldPause then
		return true
	end
	local btn = findAtlasToggle()
	if not btn then return false end

	local ok = State.ClickButton(btn)
	if ok then
		atlasPaused = shouldPause
		if shouldPause then
			task.wait(0.15)
		end
	end
	return ok
end

function Tween.SyncAtlasState()
	local shouldPause = (Config.Tween.DisableAtlas == true)
	if not shouldPause and Config.Tween.StopAtlas ~= false then
		shouldPause = (next(atlasLocks) ~= nil)
	end
	return setAtlasPaused(shouldPause)
end

function Tween.AcquireAtlasLock(key)
	if not key then return false end
	atlasLocks[key] = true
	return Tween.SyncAtlasState()
end

function Tween.ReleaseAtlasLock(key)
	if not key then return false end
	atlasLocks[key] = nil
	return Tween.SyncAtlasState()
end

function Tween.SetAtlasDisabled(disabled)
	Config.Tween.DisableAtlas = (disabled == true)
	return Tween.SyncAtlasState()
end

function Tween.ResetAtlasLocks()
	table.clear(atlasLocks)
	return setAtlasPaused(false)
end

function Tween.StopAtlas(force)
	if force then
		return Tween.SetAtlasDisabled(true)
	end
	return Tween.SyncAtlasState()
end

local function getCharacterParts()
	local char = State.LocalPlayer.Character
	if not char then return nil, nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	return char, hrp, hum
end

local function setFlightPhysics(enabled)
	if noclipConn then
		noclipConn:Disconnect()
		noclipConn = nil
	end

	local char, hrp, hum = getCharacterParts()

	if enabled then
		table.clear(savedCollide)
		if char then
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") then
					savedCollide[part] = part.CanCollide
				end
			end
		end
		if hum then
			hum.AutoRotate = false
			hum.PlatformStand = true
		end
		noclipConn = RunService.Stepped:Connect(function()
			local c = State.LocalPlayer.Character
			if not c then return end
			for _, part in ipairs(c:GetDescendants()) do
				if part:IsA("BasePart") and part.CanCollide then
					part.CanCollide = false
				end
			end
		end)
	else
		-- Restore collisions BEFORE releasing PlatformStand
		for part, wasCollide in pairs(savedCollide) do
			if part and part.Parent then
				part.CanCollide = wasCollide
			end
		end
		table.clear(savedCollide)

		if char then
			for _, name in ipairs({ "LowerTorso", "UpperTorso", "Torso", "Head" }) do
				local p = char:FindFirstChild(name)
				if p and p:IsA("BasePart") then
					p.CanCollide = true
				end
			end
		end
		if hrp then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
		end
		if hum then
			hum.PlatformStand = false
			hum.AutoRotate = true
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end
end

function Tween.Cancel()
	if activeTween then
		pcall(function() activeTween:Cancel() end)
		activeTween = nil
	end
	setFlightPhysics(false)
	Tween.ReleaseAtlasLock("_tween")
end

function Tween.ToPosition(targetPos, customSpeed)
	Tween.Cancel()

	local _, hrp, hum = getCharacterParts()
	if not hrp or not hum or hum.Health <= 0 then
		return false
	end

	local speed = customSpeed or Config.Tween.Speed
	local dist = (hrp.Position - targetPos).Magnitude
	if dist < 2 then
		return true
	end

	Tween.AcquireAtlasLock("_tween")

	-- Keep character strictly upright (no gyroscope tilt)
	local flatLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	local uprightRot = (flatLook.Magnitude > 0.01)
		and CFrame.lookAt(Vector3.zero, flatLook.Unit)
		or CFrame.identity
	local goalCFrame = CFrame.new(targetPos) * uprightRot

	local duration = math.max(0.05, dist / math.max(10, speed))
	local info = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)

	setFlightPhysics(true)
	local completed = false
	local wasCancelled = false

	activeTween = TweenService:Create(hrp, info, { CFrame = goalCFrame })
	local conn
	conn = activeTween.Completed:Connect(function(playbackState)
		if conn then conn:Disconnect() end
		if playbackState ~= Enum.PlaybackState.Completed then
			wasCancelled = true
		end
		completed = true
	end)

	activeTween:Play()
	while not completed do
		if not hrp or not hrp.Parent then
			wasCancelled = true
			break
		end
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		task.wait()
	end

	activeTween = nil
	setFlightPhysics(false)
	Tween.ReleaseAtlasLock("_tween")
	return not wasCancelled
end

function Tween.ToCFrame(targetCFrame, customSpeed)
	return Tween.ToPosition(targetCFrame.Position, customSpeed)
end

function Tween.ToPart(part, dropOffset, customSpeed)
	if not part or not part:IsA("BasePart") then
		return false
	end

	local cf = part.CFrame
	local sz = part.Size
	-- World-space vertical half-extent (handles rotated cylinders/pads accurately)
	local worldHalfY = 0.5 * (
		math.abs(cf.RightVector.Y) * sz.X +
		math.abs(cf.UpVector.Y)    * sz.Y +
		math.abs(cf.LookVector.Y)  * sz.Z
	)

	local offset = dropOffset ~= nil and dropOffset or Config.Tween.DropOffset
	local targetPos = part.Position + Vector3.new(0, worldHalfY + offset, 0)

	local ok = Tween.ToPosition(targetPos, customSpeed)
	if ok then
		task.wait(0.25)
	end
	return ok
end

return Tween
