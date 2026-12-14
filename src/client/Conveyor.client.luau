-- Only the non-colliding inlays move visually. The server drives the floor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Path = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ConveyorPath"))

local belt = workspace:WaitForChild("Map"):WaitForChild("Conveyor", 30)
if not belt then
	return
end

-- Arrows stream as one persistent model so the far side of the loop
-- cannot disappear while its arrows travel toward the local player.
local arrows = belt:WaitForChild("Arrows")
local groups = {}
local parts, offsets, frames = {}, {}, {}
for _, arrow in arrows:GetChildren() do
	local distance = arrow:GetAttribute("Distance")
	if typeof(distance) ~= "number" then
		continue
	end
	local pivot = arrow:GetPivot()
	local first = #parts + 1
	for _, part in arrow:GetDescendants() do
		-- BulkMoveTo only accepts BaseParts; skip attachments, GUIs, etc.
		if part:IsA("BasePart") then
			table.insert(parts, part)
			table.insert(offsets, pivot:ToObjectSpace(part.CFrame))
		end
	end
	if #parts >= first then
		-- Path frames sit at Y = 0, so keep each arrow's baked deck height.
		table.insert(groups, { distance = distance, height = pivot.Position.Y, first = first, last = #parts })
	end
end

local speed = belt:GetAttribute("Speed") or 0
local travel = (workspace:GetServerTimeNow() * speed) % Path.length
belt:GetAttributeChangedSignal("Speed"):Connect(function()
	speed = belt:GetAttribute("Speed") or 0
end)

RunService.PreRender:Connect(function(dt)
	travel = (travel + speed * dt) % Path.length
	for _, group in groups do
		local pivot = Path.at(group.distance + travel) + Vector3.new(0, group.height, 0)
		for i = group.first, group.last do
			frames[i] = pivot * offsets[i]
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end)
