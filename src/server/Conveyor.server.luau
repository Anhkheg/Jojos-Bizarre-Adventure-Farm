-- An anchored floor with surface velocity carries idle riders and lets
-- the character controller add walking, jumping and stepping off normally.
local map = workspace:WaitForChild("Map")
local belt = map:FindFirstChild("Conveyor")
if not belt then
	return
end

local deck = belt:WaitForChild("Deck")
local function drive()
	local speed = belt:GetAttribute("Speed") or 0
	for _, section in deck:GetChildren() do
		if section:IsA("BasePart") then
			-- The outer strips ease riders away from the edge so small
			-- sideways errors at the turns don't accumulate over many laps.
			local guide = section:GetAttribute("Guide") or 0
			local frame = section.CFrame
			section.AssemblyLinearVelocity = frame.RightVector * speed + frame.ZVector * (guide * math.abs(speed))
		end
	end
end

drive()
belt:GetAttributeChangedSignal("Speed"):Connect(drive)
