-- Shared configuration for the JoJo card-pack farm.
local Config = {}

Config.PLOT_COUNT = 6
Config.PLOT_SIZE = 108
Config.FORECOURT_DEPTH = 32
Config.PADS_PER_SIDE = 5 -- stand platforms per row (2 rows per plot)

-- JoJo design palette: the source of truth for every world and UI color.
-- Base mood: pitch-ink shadows + crisp off-white highlights.
-- Dominant pair: royal violet / gold (Part 3/5 "Classic Dramatic"),
-- clashing accent hot pink. Stand neons (cyan / lime / magenta) are reserved
-- for energy effects, eyes, glow strips and typography.
local hex = Color3.fromHex
Config.Palette = {
	-- Base mood
	Ink = hex("#0A0A0D"), -- heavy shadows, outlines, UIStroke
	InkDeep = hex("#0D0D12"),
	OffWhite = hex("#F8F8F2"), -- stark highlights
	-- Classic Dramatic (default vibe)
	RoyalViolet = hex("#5B2C6F"),
	Indigo = hex("#4B0082"),
	Gold = hex("#D4AF37"), -- metallic luxury trim
	GoldBright = hex("#F1C40F"),
	HotPink = hex("#FF1493"),
	Crimson = hex("#DC143C"),
	-- Stand accent neons (energy / eyes / type only)
	Magenta = hex("#FF00FF"),
	Lime = hex("#7CFF00"),
	Cyan = hex("#00E5FF"),
	-- Pop-Art Surreal (Part 4), used for "color shift" moments
	AcidYellow = hex("#E6FF00"),
	CoralRed = hex("#FF4057"),
	DeepNavy = hex("#101820"),
	-- Gothic / Baroque (Part 1/6)
	GothCrimson = hex("#900C3F"),
	Teal = hex("#008080"),
	Lavender = hex("#C39BD3"),
	Charcoal = hex("#141414"),
	-- Colosseum stone (warm marble, saturated rather than muddy)
	Marble = hex("#E8DCC4"),
	Sandstone = hex("#C9A46A"),
}
local P = Config.Palette

-- Semantic world colors, all drawn from the palette.
Config.Colors = {
	Ground = P.RoyalViolet,
	Road = P.InkDeep,
	RoadLine = P.Cyan, -- conveyor chevrons glow neon
	PlotFloor = P.RoyalViolet,
	PlotTile = P.Indigo,
	PlotTrim = P.Gold,
	Aisle = P.Ink,
	Chevron = P.Cyan,
	PadBase = P.InkDeep,
	PlazaFloor = P.RoyalViolet:Lerp(P.GothCrimson, 0.38),
	PlazaTile = P.Gold:Lerp(P.Marble, 0.5),
	PlazaTrim = P.Gold,
	Building = { P.Marble, P.Sandstone, P.Marble, P.Sandstone }, -- colosseum
	Window = { P.GoldBright, P.HotPink, P.Cyan, P.Lavender },
	Banner = P.Indigo, -- Joestar birthmark banners
	BannerStar = P.Gold,
	Vine = P.Lavender, -- Hermit Purple
	Menacing = P.Magenta, -- ゴゴゴゴ katakana
}

-- UI theme for HUD buttons / panels (reference: ornate gold frame, ink body,
-- one jewel color per button).
Config.UI = {
	Frame = P.Gold,
	FrameShadow = P.Ink,
	Text = P.GoldBright,
	TextStroke = P.Ink,
	Panel = P.InkDeep,
	Highlight = P.OffWhite:Lerp(P.GoldBright, 0.25),
	Bronze = P.Gold:Lerp(P.GothCrimson, 0.38),
	Menu = { Inventory = P.Indigo, Shop = P.GothCrimson, Store = P.Teal },
	Buttons = { Sell = P.Charcoal, Home = P.GothCrimson, Plaza = P.Indigo },
}

-- Each plot has its own Stand accent color for its pads.
Config.PlotAccents = { P.Gold, P.HotPink, P.Cyan, P.Lime, P.Lavender, P.Crimson }

-- Three plots north of the plaza, three south, all facing the plaza.
Config.PlotCFrames = {}
do
	local xs = { -133, 0, 133 }
	local index = 0
	for _, z in { -170, 170 } do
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
