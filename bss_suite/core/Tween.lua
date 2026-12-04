local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Import = ...
local Config = Import("core/Config.lua")
local State = Import("core/State.lua")

local Tween = {}
local activeTween = nil
local noclipConn = nil

local function getCharacterParts()
	local char = State.LocalPlayer.Character
	if not char then return nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hrp, hum
end

local function setNoclip(enabled)
	if noclipConn then
		noclipConn:Disconnect()
		noclipConn = nil
	end
	if not enabled then return end

	noclipConn = RunService.Stepped:Connect(function()
		local char = State.LocalPlayer.Character
		if not char then return end
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then
				part.CanCollide = false
			end
		end
	end)
end

function Tween.Cancel()
	if activeTween then
		pcall(function() activeTween:Cancel() end)
		activeTween = nil
	end
	setNoclip(false)
end

function Tween.ToCFrame(targetCFrame, customSpeed)
	Tween.Cancel()

	local hrp, hum = getCharacterParts()
	if not hrp or not hum or hum.Health <= 0 then
		return false
	end

	local speed = customSpeed or Config.Tween.Speed
	local dist = (hrp.Position - targetCFrame.Position).Magnitude
	if dist < 2 then
		return true
	end

	local duration = math.max(0.05, dist / math.max(10, speed))
	local info = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)

	setNoclip(true)
	local completed = false
	local wasCancelled = false

	activeTween = TweenService:Create(hrp, info, { CFrame = targetCFrame })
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

	setNoclip(false)
	activeTween = nil
	return not wasCancelled
end

function Tween.ToPart(part, dropOffset, customSpeed)
	if not part or not part:IsA("BasePart") then
		return false
	end
	local offset = dropOffset ~= nil and dropOffset or Config.Tween.DropOffset
	local topCenter = part.CFrame * CFrame.new(0, (part.Size.Y * 0.5) + offset, 0)
	local ok = Tween.ToCFrame(topCenter, customSpeed)
	if ok then
		-- Brief settle so character lands cleanly on the platform
		task.wait(0.2)
	end
	return ok
end

return Tween