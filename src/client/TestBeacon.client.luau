--!strict
-- TestBeacon: show "Beacon pinged!" on the HUD for 2 seconds when the server pings us.
-- The TestBeaconGui ScreenGui is owned by the UI builder; a minimal fallback is made only if it is missing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SHOW_SECONDS = 2
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local pinged = ReplicatedStorage:WaitForChild("TestBeaconPinged") :: RemoteEvent

local function makeFallbackGui(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "TestBeaconGui"
	gui.ResetOnSpawn = false

	local label = Instance.new("TextLabel")
	label.Name = "TestBeaconLabel"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0.15, 0)
	label.Size = UDim2.fromOffset(200, 40)
	label.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = "Beacon pinged!"
	label.Visible = false
	label.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = label

	gui.Parent = playerGui
	return gui
end

local function getLabel(): TextLabel?
	local gui = playerGui:FindFirstChild("TestBeaconGui") or playerGui:WaitForChild("TestBeaconGui", 3)
	if not gui then
		gui = makeFallbackGui()
	end
	local label = gui:FindFirstChild("TestBeaconLabel", true) or gui:FindFirstChildWhichIsA("TextLabel", true)
	return label :: TextLabel?
end

local showToken = 0

pinged.OnClientEvent:Connect(function()
	local label = getLabel()
	if not label then
		return
	end
	local gui = label:FindFirstAncestorWhichIsA("ScreenGui")
	if gui then
		gui.Enabled = true
	end
	label.Text = "Beacon pinged!"
	label.Visible = true
	showToken += 1
	local myToken = showToken
	task.delay(SHOW_SECONDS, function()
		if showToken == myToken and label.Parent then
			label.Visible = false
		end
	end)
end)
