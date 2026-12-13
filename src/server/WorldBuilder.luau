-- Builds the background city, plaza, and the 6 player plots with stand platforms.
-- Only builds what is missing: if Workspace already has "Map" / "Plots" (baked in
-- Studio), those are left alone.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.Colors

local WorldBuilder = {}

local function part(props: { [string]: any }, parent: Instance): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function billboard(adornee: BasePart, text: string, color: Color3, size: UDim2, offset: number): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = size
	gui.StudsOffset = Vector3.new(0, offset, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 250
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(20, 10, 30)
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = adornee
	return label
end

------------------------------------------------------------------ lighting

function WorldBuilder.setupLighting()
	-- Warm dusk sky with purple/pink haze, like the anime's bold palette.
	Lighting.ClockTime = 17.6
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(90, 70, 120)
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 110, 170)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 190, 140)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.5

	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.32
		atmo.Offset = 0.2
		atmo.Color = Color3.fromRGB(220, 140, 200)
		atmo.Decay = Color3.fromRGB(110, 60, 150)
		atmo.Glare = 0.4
		atmo.Haze = 1.4
		atmo.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.6
		bloom.Size = 28
		bloom.Threshold = 1.6
		bloom.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Saturation = 0.25
		cc.Contrast = 0.08
		cc.TintColor = Color3.fromRGB(255, 240, 255)
		cc.Parent = Lighting
	end
end

------------------------------------------------------------------ background

local function buildGroundAndRoads(map: Folder)
	part({
		Name = "Ground",
		Size = Vector3.new(560, 2, 560),
		CFrame = CFrame.new(0, -1, 0),
		Color = C.Ground,
		Material = Enum.Material.Concrete,
	}, map)

	local roads = Instance.new("Folder")
	roads.Name = "Roads"
	roads.Parent = map

	-- Two east-west roads between the plaza and each row of plots.
	for _, z in { -60, 60 } do
		part({
			Name = "Road",
			Size = Vector3.new(400, 0.2, 22),
			CFrame = CFrame.new(0, 0.1, z),
			Color = C.Road,
			Material = Enum.Material.Asphalt,
		}, roads)
		for x = -190, 190, 20 do
			part({
				Name = "Dash",
				Size = Vector3.new(8, 0.1, 0.8),
				CFrame = CFrame.new(x, 0.25, z),
				Color = C.RoadLine,
				Material = Enum.Material.Neon,
				CanCollide = false,
			}, roads)
		end
	end
	-- Outer ring road framing the play area.
	for _, spec in {
		{ Vector3.new(420, 0.2, 18), Vector3.new(0, 0.1, -195) },
		{ Vector3.new(420, 0.2, 18), Vector3.new(0, 0.1, 195) },
		{ Vector3.new(18, 0.2, 408), Vector3.new(-201, 0.1, 0) },
		{ Vector3.new(18, 0.2, 408), Vector3.new(201, 0.1, 0) },
	} do
		part({
			Name = "RingRoad",
			Size = spec[1],
			CFrame = CFrame.new(spec[2]),
			Color = C.Road,
			Material = Enum.Material.Asphalt,
		}, roads)
	end
end

local function buildBuilding(parent: Instance, rng: Random, cf: CFrame, w: number, d: number, h: number)
	local model = Instance.new("Model")
	model.Name = "Building"
	local body = part({
		Name = "Body",
		Size = Vector3.new(w, h, d),
		CFrame = cf * CFrame.new(0, h / 2, 0),
		Color = C.Building[rng:NextInteger(1, #C.Building)],
		Material = Enum.Material.Concrete,
	}, model)
	model.PrimaryPart = body

	-- Rooftop trim
	part({
		Name = "Roof",
		Size = Vector3.new(w + 1, 1.5, d + 1),
		CFrame = cf * CFrame.new(0, h + 0.75, 0),
		Color = Color3.fromRGB(26, 18, 40),
	}, model)

	-- Neon windows on the face pointing toward the plaza (local -Z).
	local cols = math.max(2, math.floor(w / 9))
	local rows = math.max(2, math.floor(h / 14))
	local spacingX = w / cols
	local windowColor = C.Window[rng:NextInteger(1, #C.Window)]
	for r = 1, rows do
		for c = 1, cols do
			if rng:NextNumber() < 0.7 then
				local x = -w / 2 + spacingX * (c - 0.5)
				local y = 8 + (r - 1) * ((h - 12) / math.max(rows - 1, 1))
				part({
					Name = "Window",
					Size = Vector3.new(spacingX * 0.55, 5, 0.4),
					CFrame = cf * CFrame.new(x, y, -d / 2 - 0.2),
					Color = rng:NextNumber() < 0.2 and C.Window[rng:NextInteger(1, #C.Window)] or windowColor,
					Material = Enum.Material.Neon,
					CanCollide = false,
					CastShadow = false,
				}, model)
			end
		end
	end

	-- Occasional billboard panel, a colorful sign like the reference city.
	if rng:NextNumber() < 0.3 and h > 70 then
		local panel = part({
			Name = "Billboard",
			Size = Vector3.new(math.min(w * 0.8, 30), 18, 0.6),
			CFrame = cf * CFrame.new(0, h * 0.6, -d / 2 - 0.8),
			Color = Config.PlotAccents[rng:NextInteger(1, #Config.PlotAccents)],
			Material = Enum.Material.Neon,
			CanCollide = false,
		}, model)
		part({
			Name = "Frame",
			Size = panel.Size + Vector3.new(2, 2, -0.2),
			CFrame = panel.CFrame * CFrame.new(0, 0, 0.3),
			Color = Color3.fromRGB(20, 14, 30),
			CanCollide = false,
		}, model)
	end

	model.Parent = parent
end

local function buildSkyline(map: Folder)
	local skyline = Instance.new("Folder")
	skyline.Name = "Skyline"
	skyline.Parent = map

	local rng = Random.new(4) -- fixed seed so the city looks the same every server
	local function ring(radius: number, count: number, minH: number, maxH: number)
		for i = 1, count do
			local angle = (i / count) * math.pi * 2 + rng:NextNumber(-0.04, 0.04)
			local pos = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			local cf = CFrame.lookAt(pos, Vector3.zero)
			buildBuilding(
				skyline,
				rng,
				cf,
				rng:NextInteger(26, 44),
				rng:NextInteger(22, 36),
				rng:NextInteger(minH, maxH)
			)
		end
	end
	ring(255, 36, 50, 120)
	ring(320, 30, 110, 230)
end

local function buildStreetLights(map: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "StreetLights"
	folder.Parent = map
	for _, z in { -48, 48 } do
		for x = -180, 180, 45 do
			local pole = part({
				Name = "Pole",
				Size = Vector3.new(0.8, 16, 0.8),
				CFrame = CFrame.new(x, 8, z),
				Color = Color3.fromRGB(30, 24, 44),
				Material = Enum.Material.Metal,
			}, folder)
			local lamp = part({
				Name = "Lamp",
				Size = Vector3.new(2.4, 1, 2.4),
				CFrame = pole.CFrame * CFrame.new(0, 8.5, 0),
				Color = Color3.fromRGB(255, 220, 140),
				Material = Enum.Material.Neon,
				CanCollide = false,
			}, folder)
			local light = Instance.new("PointLight")
			light.Range = 28
			light.Brightness = 1.4
			light.Color = Color3.fromRGB(255, 200, 150)
			light.Parent = lamp
		end
	end
end

------------------------------------------------------------------ plaza

local function buildPlaza(map: Folder)
	local plaza = Instance.new("Model")
	plaza.Name = "Plaza"

	local floor = part({
		Name = "Floor",
		Size = Vector3.new(160, 1, 80),
		CFrame = Config.PLAZA_CFRAME * CFrame.new(0, 0.5, 0),
		Color = C.PlazaFloor,
		Material = Enum.Material.Slate,
	}, plaza)
	plaza.PrimaryPart = floor

	-- Neon border
	for _, spec in {
		{ Vector3.new(160, 0.3, 1), Vector3.new(0, 1.1, -39.5) },
		{ Vector3.new(160, 0.3, 1), Vector3.new(0, 1.1, 39.5) },
		{ Vector3.new(1, 0.3, 80), Vector3.new(-79.5, 1.1, 0) },
		{ Vector3.new(1, 0.3, 80), Vector3.new(79.5, 1.1, 0) },
	} do
		part({
			Name = "Trim",
			Size = spec[1],
			CFrame = CFrame.new(spec[2]),
			Color = C.PlazaTrim,
			Material = Enum.Material.Neon,
			CanCollide = false,
		}, plaza)
	end

	-- Central raised circle
	part({
		ClassName = "Part",
		Shape = Enum.PartType.Cylinder,
		Name = "CenterStage",
		Size = Vector3.new(1.2, 30, 30),
		CFrame = CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(70, 46, 120),
	}, plaza)
	part({
		ClassName = "Part",
		Shape = Enum.PartType.Cylinder,
		Name = "CenterRing",
		Size = Vector3.new(1.3, 32, 32),
		CFrame = CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = C.PlotTrim,
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, plaza)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlazaSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Size = Vector3.new(8, 0.4, 8)
	spawn.CFrame = CFrame.new(0, 2.4, 0)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 0
	spawn.Parent = plaza

	-- Sell pad (empty spot for a future sell NPC/stall)
	local sellPad = part({
		Name = "SellPad",
		ClassName = "Part",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, 14, 14),
		CFrame = Config.SELL_CFRAME * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(80, 230, 120),
		Material = Enum.Material.Neon,
	}, plaza)
	billboard(sellPad, "SELL", Color3.fromRGB(120, 255, 150), UDim2.fromOffset(200, 60), 6)

	local plazaSign = part({
		Name = "PlazaSignAnchor",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(0, 2, 0),
		Transparency = 1,
		CanCollide = false,
	}, plaza)
	billboard(plazaSign, "PLAZA", C.PlotTrim, UDim2.fromOffset(260, 70), 12)

	plaza.Parent = map
end

------------------------------------------------------------------ plots

local function buildPlot(plots: Folder, index: number)
	local plotCF: CFrame = Config.PlotCFrames[index]
	local size = Config.PLOT_SIZE
	local half = size / 2
	local accent = Config.PlotAccents[index]

	local plot = Instance.new("Model")
	plot.Name = "Plot" .. index
	plot:SetAttribute("PlotIndex", index)
	plot:SetAttribute("OwnerUserId", 0)

	local function at(x: number, y: number, z: number): CFrame
		-- Local -Z points toward the plaza (the plot entrance).
		return plotCF * CFrame.new(x, y, z)
	end

	local floor = part({
		Name = "Floor",
		Size = Vector3.new(size, 1, size),
		CFrame = at(0, 0.5, 0),
		Color = C.PlotFloor,
		Material = Enum.Material.Slate,
	}, plot)
	plot.PrimaryPart = floor

	-- Checker tiles for the brick-floor look from the reference
	local tiles = Instance.new("Folder")
	tiles.Name = "Tiles"
	tiles.Parent = plot
	local tileSize = 10
	for ix = 0, size / tileSize - 1 do
		for iz = 0, size / tileSize - 1 do
			if (ix + iz) % 2 == 0 then
				part({
					Name = "Tile",
					Size = Vector3.new(tileSize, 0.1, tileSize),
					CFrame = at(-half + tileSize * (ix + 0.5), 1.02, -half + tileSize * (iz + 0.5)),
					Color = C.PlotTile,
					Material = Enum.Material.Slate,
					CanCollide = false,
					CastShadow = false,
				}, tiles)
			end
		end
	end

	-- Raised gold border with an entrance gap at the front.
	local border = Instance.new("Folder")
	border.Name = "Border"
	border.Parent = plot
	local function wall(sx: number, sz: number, x: number, z: number)
		part({
			Name = "Wall",
			Size = Vector3.new(sx, 1.4, sz),
			CFrame = at(x, 1.7, z),
			Color = Color3.fromRGB(40, 28, 66),
		}, border)
		part({
			Name = "Glow",
			Size = Vector3.new(sx + 0.2, 0.3, sz + 0.2),
			CFrame = at(x, 2.5, z),
			Color = C.PlotTrim,
			Material = Enum.Material.Neon,
			CanCollide = false,
		}, border)
	end
	wall(size, 2, 0, half - 1) -- back
	wall(2, size, -half + 1, 0) -- left
	wall(2, size, half - 1, 0) -- right
	local gap = 16
	local frontLen = (size - gap) / 2
	wall(frontLen, 2, -(gap / 2 + frontLen / 2), -half + 1)
	wall(frontLen, 2, gap / 2 + frontLen / 2, -half + 1)

	-- Center aisle with chevrons (future card-pack lane)
	part({
		Name = "Aisle",
		Size = Vector3.new(10, 0.2, size - 24),
		CFrame = at(0, 1.1, 6),
		Color = C.Aisle,
		Material = Enum.Material.SmoothPlastic,
	}, plot)
	for z = -24, 36, 6 do
		for _, side in { -1, 1 } do
			part({
				Name = "Chevron",
				Size = Vector3.new(3.4, 0.1, 0.6),
				CFrame = at(side * 1.5, 1.25, z) * CFrame.Angles(0, math.rad(side * 35), 0),
				Color = C.Chevron,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CastShadow = false,
			}, plot)
		end
	end

	-- Stand platforms: two rows of pads either side of the aisle.
	local pads = Instance.new("Folder")
	pads.Name = "StandPads"
	pads.Parent = plot
	local padIndex = 0
	for _, side in { -1, 1 } do
		for row = 1, Config.PADS_PER_SIDE do
			padIndex += 1
			local x = side * 18
			local z = -18 + (row - 1) * 12
			local pad = Instance.new("Model")
			pad.Name = "StandPad" .. padIndex
			pad:SetAttribute("PadIndex", padIndex)
			pad:SetAttribute("StandId", "")

			local base = part({
				Name = "Base",
				Size = Vector3.new(14, 1.2, 9),
				CFrame = at(x, 1.6, z),
				Color = C.PadBase,
			}, pad)
			part({
				Name = "Edge",
				Size = Vector3.new(14.4, 0.25, 9.4),
				CFrame = at(x, 2.15, z),
				Color = accent,
				Material = Enum.Material.Neon,
				CanCollide = false,
			}, pad)
			part({
				ClassName = "Part",
				Shape = Enum.PartType.Cylinder,
				Name = "Platform",
				Size = Vector3.new(0.6, 6, 6),
				CFrame = at(x, 2.5, z) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(235, 225, 255),
				Material = Enum.Material.Marble,
			}, pad)
			part({
				ClassName = "Part",
				Shape = Enum.PartType.Cylinder,
				Name = "Ring",
				Size = Vector3.new(0.4, 7, 7),
				CFrame = at(x, 2.35, z) * CFrame.Angles(0, 0, math.rad(90)),
				Color = accent,
				Material = Enum.Material.Neon,
				CanCollide = false,
			}, pad)
			part({
				Name = "StandAnchor",
				Size = Vector3.new(1, 1, 1),
				CFrame = at(x, 3.3, z),
				Transparency = 1,
				CanCollide = false,
				CanQuery = false,
			}, pad)
			pad.PrimaryPart = base
			pad.Parent = pads
		end
	end

	-- Spawn point just inside the entrance, facing into the plot.
	part({
		Name = "PlotSpawn",
		Size = Vector3.new(4, 1, 4),
		CFrame = at(0, 1.5, -half + 8) * CFrame.Angles(0, math.pi, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	}, plot)

	-- Owner sign at the entrance.
	local signPost = part({
		Name = "SignPost",
		Size = Vector3.new(1, 1, 1),
		CFrame = at(0, 4, -half + 2),
		Transparency = 1,
		CanCollide = false,
	}, plot)
	local label = billboard(signPost, "Unclaimed Plot", Color3.fromRGB(255, 255, 255), UDim2.fromOffset(300, 60), 6)
	label.Name = "OwnerLabel"

	plot.Parent = plots
end

------------------------------------------------------------------ entry point

function WorldBuilder.build()
	WorldBuilder.setupLighting()

	if not Workspace:FindFirstChild("Map") then
		local map = Instance.new("Folder")
		map.Name = "Map"
		buildGroundAndRoads(map)
		buildSkyline(map)
		buildStreetLights(map)
		buildPlaza(map)
		map.Parent = Workspace
	end

	local plots = Workspace:FindFirstChild("Plots")
	if not plots then
		plots = Instance.new("Folder")
		plots.Name = "Plots"
		plots.Parent = Workspace
	end
	for i = 1, Config.PLOT_COUNT do
		if not plots:FindFirstChild("Plot" .. i) then
			buildPlot(plots, i)
		end
	end

	-- Remove the default baseplate if it is still there.
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate:Destroy()
	end

	return plots
end

return WorldBuilder
