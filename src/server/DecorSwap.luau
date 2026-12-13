-- Replaces the pink blossom trees baked into the place with colosseum decor:
-- marble brazier columns and gladiator shield trophies with the Joestar star.
-- Runs once at server start, so it works without editing the place file.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local P = Config.Palette

local DecorSwap = {}

-- Pastel pink canopy color (not the saturated neon pinks used for trim/pads).
local function isPastelPink(p: BasePart): boolean
	if p.Material == Enum.Material.Neon then
		return false
	end
	local h, s, v = p.Color:ToHSV()
	return h >= 0.82 and h <= 0.99 and s >= 0.12 and s <= 0.75 and v >= 0.65
end

local function looksLikePinkTree(model: Model): boolean
	if model:FindFirstChildOfClass("Humanoid") then
		return false
	end
	local total, pink, other = 0, 0, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			total += 1
			if total > 60 then
				return false -- too big to be a single tree
			end
			if isPastelPink(d) then
				pink += 1
			else
				other += 1
			end
		end
	end
	return pink > 0 and other > 0 and pink / total >= 0.4
end

local function findTrees(): { Model }
	local found: { Model } = {}
	local function visit(inst: Instance)
		for _, child in inst:GetChildren() do
			if child:IsA("Model") and not child:IsA("WorldModel") then
				-- Matched by color: the baked trees may be plain unnamed Models.
				if looksLikePinkTree(child) then
					table.insert(found, child)
					continue -- don't search inside a matched tree
				end
			end
			if child:IsA("Folder") or child:IsA("Model") then
				visit(child)
			end
		end
	end
	visit(Workspace)
	return found
end

------------------------------------------------------------------ builders

local function part(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Marble
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- Vertical cylinder centered at `cf` (Roblox cylinders run along local X).
local function cylinder(cf: CFrame, height: number, diameter: number): (CFrame, Vector3)
	return cf * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(height, diameter, diameter)
end

local function plinth(model: Model, base: CFrame, s: number)
	part({
		Name = "Plinth",
		Size = Vector3.new(7, 2, 7) * s,
		CFrame = base * CFrame.new(0, 1 * s, 0),
		Color = P.Marble,
	}, model)
	part({
		Name = "PlinthTrim",
		Size = Vector3.new(7.4 * s, 0.4 * s, 7.4 * s),
		CFrame = base * CFrame.new(0, 2.2 * s, 0),
		Color = P.Gold,
		Material = Enum.Material.Metal,
		Reflectance = 0.15,
	}, model)
	part({
		Name = "PlinthTop",
		Size = Vector3.new(6, 0.8, 6) * s,
		CFrame = base * CFrame.new(0, 2.8 * s, 0),
		Color = P.Sandstone,
	}, model)
end

local function buildBrazierColumn(base: CFrame, s: number): Model
	local model = Instance.new("Model")
	model.Name = "BrazierColumn"
	plinth(model, base, s)

	local shaftH = 11 * s
	local shaftY = 3.2 * s + shaftH / 2
	do
		local cf, size = cylinder(base * CFrame.new(0, shaftY, 0), shaftH, 3 * s)
		part({ Name = "Shaft", Shape = Enum.PartType.Cylinder, Size = size, CFrame = cf, Color = P.Marble }, model)
	end
	-- Fluting
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		part({
			Name = "Flute",
			Size = Vector3.new(0.35 * s, shaftH, 0.35 * s),
			CFrame = base * CFrame.Angles(0, a, 0) * CFrame.new(0, shaftY, 1.45 * s),
			Color = P.Marble:Lerp(P.Sandstone, 0.45),
			CanCollide = false,
		}, model)
	end
	-- Gold bands
	for _, y in { 3.6 * s, 3.2 * s + shaftH - 0.4 * s } do
		local cf, size = cylinder(base * CFrame.new(0, y, 0), 0.5 * s, 3.5 * s)
		part({
			Name = "Band",
			Shape = Enum.PartType.Cylinder,
			Size = size,
			CFrame = cf,
			Color = P.Gold,
			Material = Enum.Material.Metal,
			Reflectance = 0.15,
		}, model)
	end
	local topY = 3.2 * s + shaftH
	part({
		Name = "Capital",
		Size = Vector3.new(4.6, 1, 4.6) * s,
		CFrame = base * CFrame.new(0, topY + 0.5 * s, 0),
		Color = P.Sandstone,
	}, model)

	-- Brazier bowl
	local bowlY = topY + 1.6 * s
	do
		local cf, size = cylinder(base * CFrame.new(0, bowlY, 0), 1.2 * s, 5 * s)
		part({
			Name = "Bowl",
			Shape = Enum.PartType.Cylinder,
			Size = size,
			CFrame = cf,
			Color = P.Gold,
			Material = Enum.Material.Metal,
			Reflectance = 0.2,
		}, model)
	end
	do
		local cf, size = cylinder(base * CFrame.new(0, bowlY + 0.55 * s, 0), 0.2 * s, 4.2 * s)
		local coals = part({
			Name = "Embers",
			Shape = Enum.PartType.Cylinder,
			Size = size,
			CFrame = cf,
			Color = P.CoralRed,
			Material = Enum.Material.Neon,
			CanCollide = false,
		}, model)
		local fire = Instance.new("Fire")
		fire.Size = 6 * s
		fire.Heat = 9
		fire.Color = Color3.fromRGB(255, 150, 40)
		fire.SecondaryColor = P.Crimson
		fire.Parent = coals
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 170, 90)
		light.Range = 20
		light.Brightness = 1.6
		light.Shadows = false
		light.Parent = coals
	end
	return model
end

local function buildShieldTrophy(base: CFrame, s: number): Model
	local model = Instance.new("Model")
	model.Name = "GladiatorTrophy"
	plinth(model, base, s)

	local topY = 3.2 * s
	-- Crossed spears behind the shield
	for _, side in { -1, 1 } do
		local spear = base * CFrame.new(0, topY + 6 * s, 0.6 * s) * CFrame.Angles(0, 0, math.rad(side * 28))
		part({
			Name = "SpearShaft",
			Size = Vector3.new(0.35 * s, 13 * s, 0.35 * s),
			CFrame = spear,
			Color = P.InkDeep:Lerp(P.Sandstone, 0.35),
			Material = Enum.Material.Wood,
			CanCollide = false,
		}, model)
		part({
			Name = "SpearHead",
			Size = Vector3.new(0.9 * s, 2 * s, 0.2 * s),
			CFrame = spear * CFrame.new(0, 7.4 * s, 0) * CFrame.Angles(0, 0, math.rad(45)),
			Color = P.Gold,
			Material = Enum.Material.Metal,
			Reflectance = 0.25,
			CanCollide = false,
		}, model)
	end

	-- Round shield facing outward (local -Z)
	local shieldCF = base * CFrame.new(0, topY + 5.2 * s, -0.4 * s)
	local faceRot = CFrame.Angles(0, math.rad(90), 0) -- cylinder axis -> Z
	part({
		Name = "ShieldRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6 * s, 7.4 * s, 7.4 * s),
		CFrame = shieldCF * faceRot,
		Color = P.Gold,
		Material = Enum.Material.Metal,
		Reflectance = 0.2,
	}, model)
	part({
		Name = "ShieldFace",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.7 * s, 6.4 * s, 6.4 * s),
		CFrame = shieldCF * faceRot,
		Color = P.GothCrimson,
		Material = Enum.Material.Fabric,
	}, model)
	-- Joestar star emblem on both faces: 5 rotated thin wedges approximated with blocks
	for _, dir in { -1, 1 } do
		for i = 0, 4 do
			part({
				Name = "StarArm",
				Size = Vector3.new(0.9 * s, 2.6 * s, 0.1 * s),
				CFrame = shieldCF
					* CFrame.new(0, 0, dir * 0.4 * s)
					* CFrame.Angles(0, 0, math.rad(i * 72))
					* CFrame.new(0, 1.05 * s, 0),
				Color = P.GoldBright,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CastShadow = false,
			}, model)
		end
		part({
			Name = "Boss",
			Size = Vector3.new(1.1 * s, 1.1 * s, 0.12 * s),
			CFrame = shieldCF * CFrame.new(0, 0, dir * 0.42 * s) * CFrame.Angles(0, 0, math.rad(45)),
			Color = P.Gold,
			Material = Enum.Material.Metal,
			CanCollide = false,
		}, model)
	end
	return model
end

------------------------------------------------------------------ entry point

function DecorSwap.run()
	local trees = findTrees()
	if #trees == 0 then
		return
	end

	local folder = Workspace:FindFirstChild("ColosseumDecor")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ColosseumDecor"
		folder.Parent = Workspace
	end

	for i, tree in trees do
		local cf, size = tree:GetBoundingBox()
		local groundY = cf.Position.Y - size.Y / 2
		local pos = Vector3.new(cf.Position.X, groundY, cf.Position.Z)
		-- Face the trophy toward the world center so the emblem reads from the plaza.
		local lookTarget = Vector3.new(0, groundY, 0)
		local base = if (pos - lookTarget).Magnitude > 1 then CFrame.lookAt(pos, lookTarget) else CFrame.new(pos)
		local s = math.clamp(math.max(size.X, size.Z) / 10, 0.8, 1.5)

		local parent = tree.Parent
		tree:Destroy()

		local decor = if i % 2 == 1 then buildBrazierColumn(base, s) else buildShieldTrophy(base, s)
		decor.Parent = if parent and parent ~= Workspace then parent else folder
	end
end

return DecorSwap
