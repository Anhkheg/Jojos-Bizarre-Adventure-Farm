-- Client-only scenery follows the replicated server timestamps. Streamed plots
-- rejoin the same production cycle without spawning a second payout loop.
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Atlas = require(RS:WaitForChild("Shared"):WaitForChild("Atlas"))
local FX = require(script.Parent:WaitForChild("StandVisuals"))
local models = RS:WaitForChild("StandModels")
local plots = workspace:WaitForChild("Plots")
local cf, rot = CFrame.new,CFrame.Angles
local sin,pi = math.sin, math.pi
local actors = {}
local lastStationOffer = {}
local exitingOffers = {}
local stationFlows = {}

local ringTemplate = Instance.new("Model")
do
	local p = Instance.new("Part")
	p.Name = "Ring"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Neon
	p.Size = Vector3.new(0.22, 4.5, 4.5)
	p.CFrame = CFrame.Angles(0, 0, pi / 2)
	p.Parent = ringTemplate
	ringTemplate.PrimaryPart = p
end

local burstTemplate = Instance.new("Model")
do
	local p = Instance.new("Part")
	p.Name = "Burst"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Transparency = 0.25
	p.Size = Vector3.new(2.2, 2.2, 2.2)
	p.Parent = burstTemplate
	burstTemplate.PrimaryPart = p
end

local function getFlows(a)
	local list = stationFlows[a]
	if list then return list end
	list = {}
	local ap = a:GetPivot()
	for _, c in a:GetChildren() do
		if c.Name == "Flow" and c:IsA("BasePart") then
			table.insert(list, { part = c, x = ap:PointToObjectSpace(c.Position).X, base = c.Color })
		end
	end
	stationFlows[a] = list
	return list
end
local function clear(key)
	local old = actors[key]
	if not old then return end
	for _,item in old do
		if typeof(item) == "Instance" and item:IsA("Model") then item:Destroy() end
	end
	old.folder:Destroy()
	actors[key]=nil
end

local function scene(key, serial)
	local current = actors[key]
	if current and current.serial == serial then return current end
	clear(key)
	local folder = Instance.new("Folder")
	folder.Name = "FarmEffects"
	folder.Parent = workspace
	local state = {folder=folder, serial=serial}
	actors[key] = state
	return state
end

-- Keep a clear lane for the User throughout the lunge. Measure before adding
-- aura geometry and fit only the displayed clone to the space between pads.
local maxYaw = .16
local function fitPair(s, pair, frame, pad)
	local user, stand = pair.User, pair.Stand
	local bounds, size = user:GetBoundingBox()
	local center = pair:GetPivot():PointToObjectSpace(bounds.Position)
	local platform = pad:FindFirstChild("Platform")
	local radius = platform and platform.Size.Y / 2 or 3.6
	local floorY = platform and platform.Position.Y + platform.Size.X / 2 - frame.Y or -.47
	local userX = radius - size.X / 2 - .22
	local shift = cf(userX - center.X, floorY + size.Y / 2 - center.Y, 0)
	user:PivotTo(pair:GetPivot() * shift * pair:GetPivot():ToObjectSpace(user:GetPivot()))

	local extent = stand:GetExtentsSize()
	local span = extent.X + math.sin(maxYaw) * extent.Z
	local fit = math.min(1, radius * 1.94 / span)
	if fit < 1 then stand:ScaleTo(stand:GetScale() * fit) end
	s.standX = userX - size.X / 2 - .35 - span * fit / 2
end

local function show(s, name, template, frame, scale, form, pad)
	local m = s[name]
	if not m then
		m = template:Clone()
		if scale then m:ScaleTo(scale) end
		if name=="pair" then
			fitPair(s, m, frame, pad)
			s.motion = FX.apply(m.Stand,form,true)
			s.limbs = {}
			for _,limb in m.Stand:GetChildren() do
				if limb:IsA("Model") and limb.Name~="Aura" then
					s.limbs[limb] = m.Stand:GetPivot():ToObjectSpace(limb:GetPivot())
				end
			end
			-- Pack Stands are Motor6D rigs; drive their joints instead of loose limb models.
			s.rig = FX.rig(m.Stand)
		elseif form then
			local color = Color3.fromHex(Atlas.forms[form][2])
			for _,part in m:GetDescendants() do
				if part.Name=="Flux" or part.Name=="Satellite" or part.Name=="CrestGem" then part.Color=color end
			end
			if form > 1 then
				local aura = Instance.new("Highlight")
				aura.DepthMode = Enum.HighlightDepthMode.Occluded
				aura.FillColor = color
				aura.FillTransparency = .88
				aura.OutlineColor = color
				aura.OutlineTransparency = .2
				aura.Parent = m
			end
		end
		s[name] = m
	end
	if name ~= "pair" or not m.Parent then m:PivotTo(frame) end
	if not m.Parent then m.Parent=s.folder end
	return m
end

local function hide(s,key)
	if s[key] then s[key].Parent=nil end
end

local function arrow(i) return models.Arrows["Arrow"..i] end
local function station(a,t)
	local arrival = a:GetAttribute("Arrival")
	local family = a:GetAttribute("Family")
	local form = a:GetAttribute("Form")
	local held = a:GetAttribute("Held")
	if not arrival or not family or held then
		if held then lastStationOffer[a] = nil end
		clear(a)
		return
	end
	local prev = lastStationOffer[a]
	if prev and prev.arrival ~= arrival then
		if exitingOffers[a] and exitingOffers[a].model then
			exitingOffers[a].model:Destroy()
		end
		local exitModel = arrow(prev.family):Clone()
		exitModel:ScaleTo(1.4)
		if prev.form then
			local c = Color3.fromHex(Atlas.forms[prev.form][2])
			for _, part in exitModel:GetDescendants() do
				if part.Name=="Flux" or part.Name=="Satellite" or part.Name=="CrestGem" then part.Color=c end
			end
		end
		exitModel.Parent = workspace
		exitingOffers[a] = { model = exitModel, start = t, anchor = a.Offer.CFrame }
	end
	lastStationOffer[a] = { arrival = arrival, family = family, form = form }

	local ex = exitingOffers[a]
	if ex then
		local dt = t - ex.start
		if dt >= 0.85 or not ex.model.Parent then
			ex.model:Destroy()
			exitingOffers[a] = nil
		else
			local exX = dt * 34
			ex.model:PivotTo(ex.anchor * cf(exX, 0.65 + 0.21*sin(t*3), 0) * rot(0, t*2.5, 1.13))
		end
	end

	local flows = getFlows(a)
	local rolling = t < arrival
	for _, fl in flows do
		local wave = rolling and (0.5 + 0.5 * sin(fl.x * 0.45 + t * 14)) or (0.15 + 0.15 * sin(t * 2))
		fl.part.Color = fl.base:Lerp(Color3.new(1, 1, 1), wave * (rolling and 0.85 or 0.25))
	end

	local s = scene(a, arrival)
	local x = math.min(0,(t-arrival)*22)
	local f = a.Offer.CFrame * cf(x, 0.65 + .21*sin(t*3), 0) * rot(0,t*2,1.13)
	show(s,"offer",arrow(family),f,1.4,form)
end

local function slot(pad,t,origin,stationModel)
	local pos = origin:PointToObjectSpace(pad.StandAnchor.Position)
	local side = math.sign(pos.X)
	local facing = origin * cf(pos.X,pos.Y-.13,pos.Z) * rot(0,side*1.39,0)
	if not pad:GetAttribute("Bought") then
		-- Locked slots still show a faded blank user waiting for a buyer.
		local s = scene(pad,"Locked")
		if not s.ghost then
			local ghost = show(s,"ghost",models.Blank,facing)
			for _,part in ghost:GetDescendants() do
				if part:IsA("BasePart") then part.Transparency = math.max(part.Transparency,.6) end
			end
		end
		return
	end
	local start = pad:GetAttribute("Start")
	local family,form = pad:GetAttribute("Family"),pad:GetAttribute("Form")
	-- A Lab reroll changes the mutation without a new summon, so redraw on either.
	local s = scene(pad,tostring(start or "Blank").."/"..tostring(form))
	if not start or t < start or not family or not form or not models:FindFirstChild(pad:GetAttribute("StandId") or "") then
		show(s,"blank",models.Blank,facing)
		if start and family and form then
			local frac = math.clamp((start-t)/1.4,0,1)
			local height = 3+13*frac^2
			show(s,"fall",arrow(family),facing*cf(0,height,0)*rot(0,t*5,-pi/2),1.2,form)
			local ring = show(s,"summonRing",ringTemplate,facing*cf(0,-0.45,0)*rot(0,0,pi/2))
			ring.PrimaryPart.Color = Color3.fromHex(Atlas.forms[form][2])
			ring:ScaleTo(0.4 + frac * 1.1)
			local mutation = Atlas.forms[form]
			if mutation.tier=="Transcendent" or mutation.tier=="Divine" or mutation.tier=="Exclusive" or mutation.tier=="Fusion" then
				local collapse=mutation.effect=="singular"
				local u=collapse and frac or 1-frac
				local orbs=mutation.tier=="Transcendent" and 8 or 4
				for j=1,orbs do
					local theta=j*(2*pi/orbs)+u*6
					local spark=show(s,"star"..j,burstTemplate,facing*rot(0,theta,0)*cf(u*4,1+u*6,0))
					spark.PrimaryPart.Color=Color3.fromHex(mutation[2])
					spark:ScaleTo(.09+u*(mutation.tier=="Transcendent" and .18 or .11))
				end
				ring:ScaleTo(.25+u*(mutation.tier=="Transcendent" and 2 or 1.45))
			end
		end
		return
	end
	hide(s,"blank")
	hide(s,"fall")
	hide(s,"summonRing")
	if s.star1 then for j=1,8 do hide(s,"star"..j) end end
	local elapsed = t-start
	local phase = elapsed % Atlas.period
	local endTime = start+elapsed-phase+Atlas.period
	local dir = -side
	local pair = show(s,"pair",models[pad:GetAttribute("StandId")],facing,nil,form,pad)
	local stand=pair.Stand
	local hit = phase>.65 and phase<2.85
	local thrust = hit and math.sin((phase-.65)*11) or 0
	local advance = math.clamp(math.min(phase-.32,3.4-phase)*3,0,1)
	local pose = facing * cf(s.standX,.92+.15*sin(elapsed*3),.62-advance*2.3) * rot(0,-.055+thrust*(maxYaw-.055),0)
	stand:PivotTo(pose)
	for limb,base in s.limbs do
		local number=tonumber(limb.Name:match("%d+"))
		if number then
			limb:PivotTo(pose*base*cf(.16*sin(elapsed*4+number),.23*sin(elapsed*3+number),-advance*(1+.7*sin(number+elapsed*6))))
		else
			local sign=limb.Name=="Left" and 1 or -1
			local punch=math.max(0,thrust*sign)
			limb:PivotTo(pose*base*rot(1.37*punch,0,-sign*.17*punch))
		end
	end
	s.motion(t)
	s.rig(elapsed, thrust, advance)
	if phase < 6 then
		hide(s,"gem")
		hide(s,"ripple")
		local fall=math.clamp((phase-2.75)/.6,0,1)
		local glide=math.clamp((phase-3.36)/2.64,0,1)
		local x=(pos.X+dir*(4.7+fall*1.8))*(1-glide)+(side*1.55)*glide
		local y=(pad.Runner.Position.Y+.1)*(1-glide)+2.85*glide
		local bounce = math.max(0,1-phase*3)
		local body=origin*cf(x,y-4*bounce+.68*fall,pos.Z)*rot(0,-side*pi/2,0)
		local dissolve = math.clamp((phase-5.55)/.45,0,1)
		local foe = show(s,"foe",models.Criminal,body*rot(fall*pi/2+(hit and math.abs(thrust)*.21 or 0),0,0))
		if dissolve > 0 or s.shrinking then
			foe:ScaleTo(1-.96*dissolve)
			s.shrinking = dissolve > 0
		end
		if dissolve > 0 then
			local flash = show(s,"burst",burstTemplate,origin*cf(x,4,pos.Z))
			flash.PrimaryPart.Color = Color3.fromHex("FFD359")
			flash:ScaleTo(.25 + 1.38*sin(dissolve*pi))
		elseif hit and math.abs(thrust) > 0.72 then
			local b = show(s,"burst",burstTemplate,body*cf(0,2.2,-0.5))
			b.PrimaryPart.Color = Color3.fromHex(Atlas.forms[form][2])
			b:ScaleTo(0.75 + math.abs(thrust)*0.65)
		else
			hide(s,"burst")
		end
	elseif endTime > (pad:GetAttribute("Skipped") or 0)+.01 then
		hide(s,"foe")
		hide(s,"burst")
		local u=(phase-6)/(Atlas.period-6)
		local lift=math.clamp((u-.68)/.32,0,1)
		local top=2.84+(stationModel:GetAttribute("CrateHeight") or 2.3)
		local z=pos.Z+(-31-pos.Z)*u
		local y=4.05+(top-4.65)*lift+sin(pi*lift)*(3+top*.13)
		local frame=origin*cf(side*1.55,y,z)
		local gem=show(s,"gem",models.AjaStone,frame*rot(.18,u*5*pi,.35*sin(u*pi*6)))
		gem:ScaleTo(.85*math.clamp(math.min(u*14,(1-u)*18),.12,1))
		if u<.15 or u>.91 then
			local burst=u<.15 and u/.15 or (u-.91)/.09
			local ring=show(s,"ripple",ringTemplate,frame*rot(0,0,pi/2))
			ring.PrimaryPart.Color=Color3.fromHex(u<.15 and "FF4274" or "FFCE49")
			ring.PrimaryPart.Transparency=burst
			ring:ScaleTo(.12+.77*burst)
		else
			hide(s,"ripple")
		end
	else
		hide(s,"gem")
		hide(s,"ripple")
		hide(s,"foe")
		hide(s,"burst")
	end
end

local function carry(who,t)
	local family=who:GetAttribute("ArrowFamily")
	local char=who.Character
	local root=char and char:FindFirstChild("HumanoidRootPart")
	local tool=char and char:FindFirstChildOfClass("Tool")
	local crate=tool and tool:GetAttribute("FarmCrate")
	if not root or not (family or crate) then clear(who) return end
	local s=scene(who, tostring(family)..tostring(crate)..tostring(crate and tool:GetAttribute("Polished")))
	if family then
		show(s,"held",arrow(family),root.CFrame*cf(2,.52+.12*sin(t*4),-.82)*rot(.35,0,1.27),.49,who:GetAttribute("ArrowForm"))
	end
	if crate then
		local frame=root.CFrame*cf(0,-.65+.08*sin(t*4),-1.9)
		show(s,"cargo",models.CarryCrate,frame,nil,tool:GetAttribute("Polished") and 3 or nil)
	end
end

local function polish(a,t)
	local start=a:GetAttribute("PolishStarted")
	local key=a.HamonPolisher
	if not start then clear(key) return end
	local u=math.clamp((t-start)/Atlas.polishTime,0,1)
	local s=scene(key,start)
	local frame=key:GetPivot()*cf(0,5.27+.42*sin(pi*u),0)
	show(s,"cargo",models.CarryCrate,frame*rot(0,u*4*pi,0),.45)
	local ring=show(s,"wave",ringTemplate,frame*cf(0,.25,0)*rot(0,0,pi/2))
	ring.PrimaryPart.Color=Color3.fromHex("67FEFF")
	ring:ScaleTo(1+.18*sin(6*pi*u))
end

local last=0
local facingCharacter
game:GetService("RunService").PreRender:Connect(function()
	local t=workspace:GetServerTimeNow()
	if t-last < 1/40 then return end
	last=t
	for key in actors do
		if not key:IsDescendantOf(game) then clear(key) end
	end
	for _,who in game.Players:GetPlayers() do carry(who,t) end
	for _,plot in plots:GetChildren() do
		local a=plot:FindFirstChild("ArrowStation")
		if not a or not plot:FindFirstChild("StandPads") then continue end
		local own=plot:GetAttribute("OwnerUserId")==player.UserId
		a.Crown.Label.Enabled=own
		a.Crown.StationMark.Enabled=own
		local char=player.Character
		local root=char and char:FindFirstChild("HumanoidRootPart")
		if own and root and facingCharacter~=char and (root.Position-plot.PlotSpawn.Position).Magnitude<8 then
			facingCharacter=char
			local camera=workspace.CurrentCamera
			local view=plot.PlotSpawn.CFrame
			camera.CFrame=CFrame.lookAt(view:PointToWorldSpace(Vector3.new(0,11,8)),root.Position+Vector3.new(0,1.5,0))
		end
		if not own and (workspace.CurrentCamera.CFrame.Position-plot:GetPivot().Position).Magnitude>155 then
			clear(a)
			for _,pad in plot.StandPads:GetChildren() do clear(pad) end
			continue
		end
		station(a,t)
		polish(a,t)
		for _,pad in plot.StandPads:GetChildren() do slot(pad,t,a:GetPivot(),a) end
	end
end)
