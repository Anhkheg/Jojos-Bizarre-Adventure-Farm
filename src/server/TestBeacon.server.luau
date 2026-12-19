--!strict
-- TestBeacon: when a player triggers the TestBeacon ProximityPrompt, tell that player.
-- The TestBeacon part (with its ProximityPrompt) is built in Workspace by the world builder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local remote = ReplicatedStorage:FindFirstChild("TestBeaconPinged")
if not remote then
	local created = Instance.new("RemoteEvent")
	created.Name = "TestBeaconPinged"
	created.Parent = ReplicatedStorage
	remote = created
end
local pinged = remote :: RemoteEvent

local hooked: { [ProximityPrompt]: boolean } = {}

local function hookPrompt(prompt: ProximityPrompt)
	if hooked[prompt] then
		return
	end
	hooked[prompt] = true
	if prompt.ActionText == "" then
		prompt.ActionText = "Ping"
	end
	prompt.Triggered:Connect(function(player: Player)
		if player and player.Parent == Players then
			pinged:FireClient(player)
		end
	end)
	prompt.Destroying:Connect(function()
		hooked[prompt] = nil
	end)
end

local function isBeaconPrompt(inst: Instance): boolean
	return inst:IsA("ProximityPrompt") and inst.Parent ~= nil and inst.Parent.Name == "TestBeacon"
end

for _, inst in workspace:GetDescendants() do
	if isBeaconPrompt(inst) then
		hookPrompt(inst :: ProximityPrompt)
	end
end

workspace.DescendantAdded:Connect(function(inst)
	if isBeaconPrompt(inst) then
		hookPrompt(inst :: ProximityPrompt)
	end
end)
