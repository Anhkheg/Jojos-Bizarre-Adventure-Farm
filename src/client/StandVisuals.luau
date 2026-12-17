-- One visual treatment for farm actors and Index portraits. Never mutate bank templates.
local Atlas = require(game.ReplicatedStorage.Shared.Atlas)
local FX = {}
local cf, rot, V, hex = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromHex
local white, ink = hex("FFFFEC"), hex("0F0A1E")
local function inSet(effect, list)
	return string.find(" " .. list .. " ", " " .. effect .. " ", 1, true) ~= nil
end

function FX.apply(stand, index, world)
	local form = Atlas.forms[index]
	local color = index == 1 and stand:GetAttribute("Aura") or hex(form[2])
	local bounds, size = stand:GetBoundingBox()
	local pivot = stand:GetPivot()
	local offset = pivot:ToObjectSpace(bounds)
	local r = math.max(size.X * .48, size.Y * .37)
	local body = stand:GetDescendants()
	local moving = Instance.new("Model")
	moving.Name = "Aura"
	moving.WorldPivot = bounds
	local prismatic, pulsing, orbit = {}, {}, {}
	local function shape(position, scale, tint, kind, alpha, angle, material)
		local p = Instance.new(kind == "Wedge" and "WedgePart" or "Part")
		if kind and kind ~= "Wedge" then
			p.Shape = Enum.PartType[kind]
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Name = "Energy"
		if kind == "Ball" and (scale.X ~= scale.Y or scale.X ~= scale.Z) then
			p.Shape = Enum.PartType.Block
			local sphere = Instance.new("SpecialMesh", p)
			sphere.MeshType = Enum.MeshType.Sphere
		end
		p.Size = scale
		p.CFrame = bounds * cf(position) * (angle or CFrame.identity)
		p.Color = tint
		p.Material = material or Enum.Material.Neon
		p.Transparency = alpha or .12
		p.Parent = moving
		return p
	end
	local function line(a, b, w, tint)
		shape((a + b) / 2, V(w, w, (a - b).Magnitude + .03), tint, nil, .09, cf(a, b).Rotation)
	end
	local function loop(center, radius, tint, tilt, limit)
		local last
		for j = 0, 16 do
			local t = j * (limit or math.pi * 2) / 16
			local q = center + tilt:VectorToWorldSpace(V(radius * math.cos(t), radius * math.sin(t), 0))
			if last then
				line(last, q, .067, tint)
			end
			last = q
		end
	end
	local function layer(effect, tint, blend)
		local black = inSet(effect, "dark lava drip hole singular fallen demon eclipse chain")
		local shiny = inSet(effect, "metal gold crescent circuit plates")
		local pale = inSet(effect, "angel heaven")
		for j, p in body do
			if effect == "base" or not p:IsA("BasePart") or p.Material == Enum.Material.Neon then
				continue
			end
			local target = black and ink or pale and white or tint
			-- Metallic and Golden replace most of the base palette so the body reads as polished steel or gold.
			local metal = effect == "metal"
			local gold = effect == "gold"
			p.Color = p.Color:Lerp(target, blend and .32 or black and .88 or (metal or gold) and .87 or .63)
			if shiny or pale then
				p.Material = metal and Enum.Material.Foil or Enum.Material.Metal
				p.Reflectance = gold and .42 or metal and .36 or .24
			elseif effect == "ghost" then
				p.Transparency = math.max(p.Transparency, .5)
			elseif effect == "rainbow" then
				table.insert(prismatic, p)
			elseif effect == "ice" then
				p.Material = Enum.Material.Ice
			elseif effect == "crystal" then
				p.Material = Enum.Material.Glass
				p.Reflectance = .32
			end
			if effect == "ghost" and j % 3 == 0 and p.Size.Magnitude > 1 then
				local q = shape(
					bounds:PointToObjectSpace(p.Position) + V(.48, .11, .61),
					p.Size,
					tint,
					nil,
					.82,
					bounds:ToObjectSpace(p.CFrame).Rotation
				)
				table.insert(pulsing, q)
			end
		end
		local rear = V(0, .45, 1.24)
		if inSet(effect, "moon eclipse hole singular clock") then
			local radius = effect == "moon" and 1.46 or 1.97
			shape(rear, V(radius * 1.96, radius * 1.96, .22), effect == "moon" and tint or ink, "Ball", 0)
			loop(rear, radius, tint, CFrame.identity)
			if effect == "clock" then
				for j = 1, 12 do
					local d = V(math.sin(j * .524), math.cos(j * .524), 0)
					line(rear + d * 1.52, rear + d * 1.85, .1, tint)
				end
				line(rear + V(0, 0, -.15), rear + V(.97, .64, -.15), .09, tint)
				line(rear + V(0, 0, -.15), rear + V(-.55, 1.24, -.15), .07, white)
			elseif effect == "singular" then
				loop(Vector3.zero, r * 1.22, white, rot(1.36, 0, .4))
				loop(Vector3.zero, r * 1.38, tint, rot(-1.1, .35, -.3))
			end
		end
		if inSet(effect, "angel fallen heaven") then
			loop(V(0, size.Y * .56, 0), .98, tint, rot(1.57, 0, 0), effect == "fallen" and 4.6 or nil)
			if effect == "heaven" then
				loop(V(0, size.Y * .62, 0), 1.32, white, rot(1.57, 0, .18))
			end
		end
		if effect == "lava" then
			-- Glowing molten fissures across the blackened body
			for j = -1, 1 do
				line(V(j * .55, -size.Y * .25, -.52), V(j * .35 + .22, size.Y * .22, -.52), .07, tint)
			end
		end
		if effect == "circuit" then
			loop(V(0, .2, 0), r * 1.08, tint, rot(1.4, .2, 0))
		end
		for _, s in { -1, 1 } do
			if inSet(effect, "demon angel fallen") then
				for j = 1, 5 do
					shape(
						V(s * (1.32 + j * .351), j * .345, .87),
						V(.496, 2.75 - j * .18, .35),
						black and ink or white,
						"Wedge",
						.06,
						rot(0, 0, -s * .48)
					)
				end
			end
			if inSet(effect, "demon dragon") then
				shape(V(s * .65, size.Y * .453, 0), V(.38, 1.17, .41), tint, "Wedge", 0, rot(0, 0, -s * .44))
			end
			if inSet(effect, "bolt lava storm circuit stars") then
				local last
				for j = 0, 8 do
					local pos = V(s * (r * .63 + .48 * math.cos(j * 4)), j * .62 - 2.31, -.86)
					if last then
						line(last, pos, .06, tint)
					end
					if effect == "stars" or effect == "circuit" then
						shape(pos, V(.152, .152, .152), white, "Ball")
					end
					last = pos
				end
			end
			if effect == "crystal" then
				for j = 1, 4 do
					local pos = V(s * (r * .58 + (j % 2) * .25), j * .95 - 1.7, (j % 2 == 0) and .38 or -.28)
					local crystal = shape(pos, V(.30, 1.05, .30), j % 2 == 0 and tint or white, "Wedge", .14, rot(s * .28, j * .5, -s * .45))
					table.insert(pulsing, crystal)
				end
			end
			if inSet(effect, "storm fog galaxy dark portals") then
				for j = 1, 4 do
					local cloud = shape(
						V(s * (r - .43 + j * .19), effect == "storm" and 2.75 or j - 2, .64),
						V(1.54, 1, 1),
						tint,
						"Ball",
						.68
					)
					table.insert(pulsing, cloud)
				end
			end
			if inSet(effect, "crescent portals") then
				loop(V(s * r, 1, .1), .731, tint, rot(0, s * .4, 0), effect == "crescent" and 3.76 or nil)
			end
			if effect == "chain" then
				for j = 0, 4 do
					loop(V(s * (r - j * .16), 1.8 - j * .429, -.65), .243, tint, rot(0, j % 2, 0))
				end
			end
			if inSet(effect, "rune heaven") then
				for j = 1, 3 do
					local pos = V(s * 1.08, j - 2, -.918)
					line(pos - V(.17, .26, 0), pos + V(.17, .26, 0), .055, tint)
					line(pos + V(.17, -.26, 0), pos + V(-.17, .26, 0), .055, tint)
					line(pos, pos + V(0, .38, 0), .05, tint)
				end
			end
			for j = 1, 4 do
				local p = V(s * (r - .26 + j % 2 * .25), j * 1.17 - 2.72, -.17)
				if inSet(effect, "fire ice dragon plates glitch") then
					local block = inSet(effect, "plates glitch")
					local shard = shape(
						p,
						V(block and .76 or .31, block and .24 or 1.017, .26),
						j % 2 == 0 and tint or tint:Lerp(white, .31),
						block and "Block" or "Wedge",
						.16,
						rot(0, 0, -s * .32)
					)
					table.insert(pulsing, shard)
				elseif effect == "drip" then
					shape(p, V(.14, .68, .14), tint, "Ball")
				elseif effect == "gold" then
					local sparkle = shape(p, V(.16, .16, .16), white, "Ball", .1)
					table.insert(pulsing, sparkle)
				end
			end
		end
		if inSet(effect, "planets galaxy portals rainbow singular") then
			loop(Vector3.zero, r * 1.17, tint, rot(1.29, 0, -.34))
			for j = 1, 5 do
				local planet = shape(
					V(r * math.cos(j * 1.24), j - 3, r * math.sin(j * 1.24)),
					V(.45, .45, .45),
					Color3.fromHSV(j / 5, .59, 1),
					"Ball"
				)
				table.insert(orbit, planet)
			end
		end
	end

	if index == 1 then
		local name = stand:GetAttribute("Design")
		if name == "The Palm" or name == "Sticky Knuckles" or name == "Reverb ACT 3" or name == "Aero Ace" then
			loop(Vector3.zero, r * 1.12, color, rot(1.31, 0, -.38), 5.35)
		elseif name == "White Hot Pepper" then
			for _, s in { -1, 1 } do
				for j = 0, 5 do
					line(
						V(s * (r + .29 * (j % 2)), j * .82 - 2, .45),
						V(s * (r + .29 * ((j + 1) % 2)), j * .82 - 1.18, .45),
						.057,
						color
					)
				end
			end
		elseif name == "Sorcerer's Red" or name == "Star Palladium" or name == "Violet Haze" or name == "The Realm" then
			for _, s in { -1, 1 } do
				for j = 1, 6 do
					local p = shape(
						V(s * (r + .17 * math.sin(j)), j * .832 - 3.1, .62),
						V(.145, .747, .121),
						color,
						"Wedge",
						.38,
						rot(0, 0, .34 * math.sin(j * 3.4))
					)
					table.insert(pulsing, p)
				end
			end
		elseif name == "Hierarch Emerald" then
			loop(Vector3.zero, r * 1.08, color, rot(1.15, .3, -.25), 5.8)
		end
	end
	layer(form.effect, color, false)
	if form.recipe then
		local other = Atlas.forms[form.recipe[2]]
		layer(other.effect, hex(other[2]), true)
	end
	for j = 1, 10 do
		local t = j * 2.4
		local pos = V((r + .086) * math.cos(t), size.Y * (j / 11 - .5), r * .62 * math.sin(t))
		table.insert(pulsing, shape(pos, V(.075, .23, .075), color, nil, .3, rot(0, 0, .43)))
	end
	moving.Parent = stand
	if world then
		local glow = Instance.new("Highlight")
		glow.FillColor = color
		glow.FillTransparency = index == 1 and .96 or .82
		glow.OutlineColor = color
		glow.OutlineTransparency = .21
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Parent = stand
		local anchor = stand:FindFirstChildWhichIsA("BasePart", true)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(color, color:Lerp(white, .53))
		emitter.Texture = inSet(form.effect, "fog storm dark galaxy")
				and "rbxasset://textures/particles/smoke_main.dds"
			or "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Lifetime = NumberRange.new(.55, 1.35)
		emitter.Speed = NumberRange.new(1, 3)
		emitter.Rate = index == 1 and 5 or 14
		emitter.SpreadAngle = Vector2.new(80, 80)
		emitter.LightEmission = .72
		emitter.Size = NumberSequence.new(.65, 0)
		emitter.Parent = anchor
	end
	return function(t)
		moving:PivotTo(stand:GetPivot() * offset * cf(0, .115 * math.sin(t * 2), 0) * rot(0, .115 * math.sin(t), 0))
		for j, p in pulsing do
			p.Transparency = .48 + .28 * math.sin(j + t * 3)
		end
		for j, p in orbit do
			local a = t + j * 1.256
			p.CFrame = moving:GetPivot() * cf(r * math.cos(a), .81 * math.sin(a + .6), r * math.sin(a))
		end
		for j, p in prismatic do
			p.Color = Color3.fromHSV((t * .24 + j * .032) % 1, .68, 1)
		end
	end
end

-- The Stand pack ships Motor6D rigs but no animation clips. Drive each joint by its
-- name, with axes measured from the clone's rest pose so every rig family (R6, swarms,
-- wheels, wings, tails) moves along its own layout. Call once per frame on a farm clone.
function FX.rig(stand)
	local root = stand.PrimaryPart or stand:FindFirstChildWhichIsA("BasePart", true)
	local joints = {}
	if not root then
		return function() end
	end
	local rest = root.CFrame
	for _, m in stand:GetDescendants() do
		if not m:IsA("Motor6D") or not m.Part0 or not m.Part1 then
			continue
		end
		local name = string.lower(m.Name)
		local frame = rest:ToObjectSpace(m.Part0.CFrame * m.C0)
		local j = {
			motor = m,
			n = tonumber(name:match("(%d+)$")) or #joints,
			side = name:find("left") and 1 or name:find("right") and -1 or 0,
		}
		local function axis(v)
			return frame:VectorToObjectSpace(v)
		end
		if name:find("shoulder") or (name:find("^pose") and name:find(" arm$")) then
			j.kind, j.axis = "punch", axis(V(1, 0, 0))
		elseif name:find("^spin") or name:find("^turn") or name:find("^roll") then
			local s = m.Part1.Size
			local a = (s.X <= s.Y and s.X <= s.Z) and V(1, 0, 0) or (s.Z < s.Y and V(0, 0, 1) or V(0, 1, 0))
			j.kind, j.axis = "spin", m.C1:VectorToObjectSpace(a)
			j.speed = name:find("^spin") and 16 or name:find("^roll") and 5 or name:find("hour") and .4 or 1.6
		elseif name:find("wing") then
			j.kind, j.axis = "flap", axis(V(0, 0, 1))
		elseif name:find("tail") then
			j.kind, j.axis = "sway", axis(V(0, 1, 0))
		elseif name:find("^neck") then
			j.kind, j.axis = "look", axis(V(0, 1, 0))
		elseif name == "bite" then
			j.kind, j.axis = "bite", axis(V(1, 0, 0))
		elseif name:find("^pose %a+ %d+$") then
			j.kind, j.frame = "swarm", frame
		elseif name:find("coil") or name:find("curl") or name:find("crown") or name:find("braid") then
			j.kind, j.axis = "coil", axis(V(0, 1, 0))
		end
		if j.kind then
			table.insert(joints, j)
		end
	end
	return function(t, thrust, advance)
		thrust, advance = thrust or 0, advance or 0
		for _, j in joints do
			local k, n = j.kind, j.n
			local pose
			if k == "punch" then
				local punch = j.side == 0 and math.abs(thrust) or math.max(0, thrust * j.side)
				pose = CFrame.fromAxisAngle(j.axis, 1.45 * punch + .07 * math.sin(t * 2 + j.side))
			elseif k == "spin" then
				pose = CFrame.fromAxisAngle(j.axis, (t * j.speed) % (math.pi * 2))
			elseif k == "flap" then
				pose = CFrame.fromAxisAngle(j.axis, -j.side * .38 * math.sin(t * 6))
			elseif k == "sway" then
				pose = CFrame.fromAxisAngle(j.axis, .22 * math.sin(t * 3 - n * .6))
			elseif k == "look" then
				pose = CFrame.fromAxisAngle(j.axis, .14 * math.sin(t * 1.3))
			elseif k == "bite" then
				pose = CFrame.fromAxisAngle(j.axis, -.3 * (.5 + .5 * math.sin(t * 5)))
			elseif k == "coil" then
				pose = CFrame.fromAxisAngle(j.axis, .12 * math.sin(t * 2 + n))
			else
				local v = V(.16 * math.sin(t * 4 + n), .23 * math.sin(t * 3 + n), -advance * (1 + .7 * math.sin(n + t * 6)))
				pose = CFrame.new(j.frame:VectorToObjectSpace(v))
			end
			j.motor.Transform = pose
		end
	end
end

return FX
