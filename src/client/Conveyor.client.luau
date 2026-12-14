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
	local pivot = arrow:GetPivot()
	local first = #parts + 1
	for _, part in arrow:GetChildren() do
		table.insert(parts, part)
		table.insert(offsets, pivot:ToObjectSpace(part.CFrame))
	end
	table.insert(groups, { distance = arrow:GetAttribute("Distance"), first = first, last = #parts })
end

local speed = belt:GetAttribute("Speed")
local travel = (workspace:GetServerTimeNow() * speed) % Path.length
belt:GetAttributeChangedSignal("Speed"):Connect(function()
	speed = belt:GetAttribute("Speed")
end)

RunService.PreRender:Connect(function(dt)
	travel = (travel + speed * dt) % Path.length
	for _, group in groups do
		local pivot = Path.at(group.distance + travel)
		for i = group.first, group.last do
			frames[i] = pivot * offsets[i]
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end)
