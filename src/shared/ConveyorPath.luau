-- The baked plaza track and the moving chevrons use the same centerline.
-- Each frame's local +X points along travel, +Z toward the outer edge.
local Path = {}

Path.radius = 24
local x, z = 152 - Path.radius, 60 - Path.radius
local turn = math.pi / 2
local arc = turn * Path.radius
Path.sides = {
	{ start = CFrame.new(-x, 0, 60), length = 2 * x },
	{ start = CFrame.new(152, 0, z) * CFrame.Angles(0, turn, 0), length = 2 * z },
	{ start = CFrame.new(x, 0, -60) * CFrame.Angles(0, 2 * turn, 0), length = 2 * x },
	{ start = CFrame.new(-152, 0, -z) * CFrame.Angles(0, 3 * turn, 0), length = 2 * z },
}
Path.length = 4 * (x + z + arc)

function Path.at(distance: number): CFrame
	local d = distance % Path.length
	for _, side in Path.sides do
		if d < side.length then
			return side.start * CFrame.new(d, 0, 0)
		end
		d -= side.length
		if d < arc then
			return side.start * CFrame.new(side.length, 0, -Path.radius)
				* CFrame.Angles(0, d / Path.radius, 0) * CFrame.new(0, 0, Path.radius)
		end
		d -= arc
	end
	return Path.sides[1].start
end

return Path
