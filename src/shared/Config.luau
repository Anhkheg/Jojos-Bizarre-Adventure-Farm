-- Shared configuration for the JoJo card-pack farm.
local Config = {}

Config.PLOT_COUNT = 6
Config.PLOT_SIZE = 90
Config.PADS_PER_SIDE = 5 -- stand platforms per row (2 rows per plot)

-- Anime-inspired palette: deep purple, gold, magenta, teal, lime.
Config.Colors = {
	Ground = Color3.fromRGB(58, 40, 92),
	Road = Color3.fromRGB(34, 28, 52),
	RoadLine = Color3.fromRGB(255, 214, 72),
	PlotFloor = Color3.fromRGB(120, 92, 178),
	PlotTile = Color3.fromRGB(96, 70, 150),
	PlotTrim = Color3.fromRGB(255, 196, 46),
	Aisle = Color3.fromRGB(28, 20, 44),
	Chevron = Color3.fromRGB(255, 240, 200),
	PadBase = Color3.fromRGB(46, 32, 76),
	PlazaFloor = Color3.fromRGB(150, 116, 210),
	PlazaTrim = Color3.fromRGB(255, 84, 180),
	Building = {
		Color3.fromRGB(44, 30, 90),
		Color3.fromRGB(62, 36, 110),
		Color3.fromRGB(34, 40, 96),
		Color3.fromRGB(80, 34, 96),
	},
	Window = {
		Color3.fromRGB(255, 220, 110),
		Color3.fromRGB(255, 120, 210),
		Color3.fromRGB(110, 230, 255),
		Color3.fromRGB(190, 160, 255),
	},
}

-- Each plot has its own accent color for its stand pads.
Config.PlotAccents = {
	Color3.fromRGB(255, 196, 46), -- gold
	Color3.fromRGB(255, 84, 180), -- magenta
	Color3.fromRGB(70, 220, 255), -- teal
	Color3.fromRGB(150, 255, 90), -- lime
	Color3.fromRGB(190, 120, 255), -- violet
	Color3.fromRGB(255, 120, 70), -- orange
}

-- Three plots north of the plaza, three south, all facing the plaza.
Config.PlotCFrames = {}
do
	local xs = { -110, 0, 110 }
	local index = 0
	for _, z in { -125, 125 } do
		for _, x in xs do
			index += 1
			local pos = Vector3.new(x, 0, z)
			Config.PlotCFrames[index] = CFrame.lookAt(pos, Vector3.new(x, 0, 0))
		end
	end
end

Config.PLAZA_CFRAME = CFrame.new(0, 0, 0)
Config.SELL_CFRAME = CFrame.new(-30, 0, 0)

Config.TELEPORT_COOLDOWN = 1.5
Config.TeleportTargets = { "Sell", "Home", "Plaza" }

return Config
