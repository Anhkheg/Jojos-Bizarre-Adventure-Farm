-- The server owns offers, discoveries, production clocks and the unclaimed bank.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Atlas = require(RS.Shared.Atlas)
local Crates = require(script.Parent.Crates)
local preview = game:GetService("RunService"):IsStudio() and Atlas.previewInStudio
local rng = Random.new()
local Farm = {}
local sessions = {}
local remote = Instance.new("RemoteEvent")
remote.Name = "Farm"
remote.Parent = RS
local function now() return workspace:GetServerTimeNow() end

local function tell(s, message)
	remote:FireClient(s.owner, message)
end

local function spend(s, cost, buying)
	if #s.owned == 0 then
		local reserve = (s.held or buying == "Arrow") and 0 or Atlas.price
		local minimum = math.huge
		for i, slot in s.slots do
			minimum = math.min(minimum, slot.bought and 0 or Atlas.slotCost(i))
		end
		if buying ~= "Slot" then reserve += minimum end
		if s.cash.Value >= cost and s.cash.Value-cost < reserve then
			tell(s,"Keep $"..reserve.." for your first slot and arrow")
			return false
		end
	end
	if s.cash.Value < cost then
		tell(s, "Need $" .. (cost - s.cash.Value) .. " more")
		return false
	end
	s.cash.Value -= cost
	return true
end

local function offer(s, saved)
		local boost = if now() < s.untilTime then s.boost else 1
	local family = saved and saved.family or Atlas.roll(Atlas.tierWeights(s.level, boost), rng)
	local form = saved and saved.form or Atlas.roll(Atlas.formWeights, rng)
	s.offer = {family=family, form=form}
	s.ready = now() + 1.25
	s.station:SetAttribute("Family", family)
	s.station:SetAttribute("Form", form)
	s.station:SetAttribute("Arrival", s.ready)
end

local function syncOwnedNode(unit)
	if unit and unit.node then
		unit.node:SetAttribute("Slot", unit.slotIndex or 0)
	end
end

local function setUnit(s, slot, unit, start)
	if slot.unit and slot.unit ~= unit then
		slot.unit.slotIndex = 0
		syncOwnedNode(slot.unit)
	end
	if unit.slotIndex and unit.slotIndex > 0 and s.slots[unit.slotIndex] and s.slots[unit.slotIndex] ~= slot then
		local prevSlot = s.slots[unit.slotIndex]
		prevSlot.unit = nil
		for _, k in {"StandId", "Form", "Family", "Variant", "Start", "Skipped"} do
			prevSlot.pad:SetAttribute(k, nil)
		end
	end
	slot.unit = unit
	unit.slotIndex = slot.index
	syncOwnedNode(unit)
	slot.pad:SetAttribute("StandId", Atlas.key(unit.family,unit.id))
	slot.pad:SetAttribute("Form", unit.form)
	slot.pad:SetAttribute("Family", unit.family)
	slot.pad:SetAttribute("Variant", unit.id)
	slot.pad:SetAttribute("Start", start)
	slot.nextBox = start + Atlas.period
end

local function value(s, unit)
	return Atlas.rate(unit.family, unit.form, s.claims)
end

local function update(s)
	local a = s.station
	local held = s.held
	local t = now()
	local ready = t >= s.ready
	local offerData = s.offer
	local form = Atlas.forms[offerData.form]
	a.Offer.Purchase.Enabled = ready and not held
	a.Roll.Roll.Enabled = ready and not held
	a.Recover.Recover.Enabled = ready and not held and s.previous ~= nil
	a.Offer.Label.Enabled = ready and not held
	a.Offer.Label.Line1.Text = form[1] .. "  ×" .. form[3]
	a.Offer.Label.Line1.TextColor3 = Color3.fromHex(form[2])
	a.Offer.Label.Line2.Text = Atlas.parts[offerData.family][1] .. " Arrow"
	a.Offer.Label.Line3.Text = "$" .. Atlas.price
	a.Offer.Purchase.ActionText = "Purchase • $" .. Atlas.price
	a.Board.Face.Level.Text = "CONVEYOR LEVEL " .. s.level .. " / 20"
	a.Board.Face.Hint.Text = held and "TAKE YOUR ARROW TO A SLOT" or 'COMPLETE A SET FOR <font color="#8AFF66">+2% CASH</font>'
	a.Board.Face.Tag.Text = s.auto and "AUTO • SKIPPING NORMAL ARROWS" or "ROLL TO FIND A NEW ARROW"
	if a:FindFirstChild("Settings") and a.Settings:FindFirstChild("Face") then
		local settingsLabel = a.Settings.Face:FindFirstChild("Name")
		if settingsLabel and settingsLabel:IsA("TextLabel") then
			settingsLabel.Text = s.auto and "Auto Roll:\nON" or "Conveyor\nSettings"
		end
		a.Settings.Color = Color3.fromHex(s.auto and "4CE8FF" or "8EE03A")
	end
	local luckLeft = s.untilTime > t and math.ceil(s.untilTime - t) or 0
	if a:FindFirstChild("Double") and a.Double:FindFirstChild("Label") then
		a.Double.Label.Line2.Text = (luckLeft > 0 and s.boost == 2) and ("ACTIVE • " .. luckLeft .. "s") or "$199"
	end
	if a:FindFirstChild("Quad") and a.Quad:FindFirstChild("Label") then
		a.Quad.Label.Line2.Text = (luckLeft > 0 and s.boost == 4) and ("ACTIVE • " .. luckLeft .. "s") or "$399"
	end
	a.Upgrade.Label.Line3.Text = s.level >= 20 and "MAX" or ("$" .. s.level .. "K")
	a.Recover.Label.Line1.Text = s.previous and Atlas.parts[s.previous.family][1] or "None"
	a.Upgrade.Upgrade.Enabled = s.level < 20
	Crates.refresh(s)
	local rate = 0
	for i,slot in s.slots do
		local anchor = slot.pad.StandAnchor
		local label = anchor.Label
		local unit = slot.unit
		local price = Atlas.slotCost(i)
		local canUse = not slot.bought or held ~= nil
		anchor.Slot.Enabled = canUse
		anchor.Slot.ActionText = if not slot.bought then "Buy • $" .. price elseif unit then "Replace" else "Awaken"
		label.Line1.Text = "SLOT " .. i
		label.Line2.Text = if slot.bought then "Bring an arrow" else "$"..price
		if unit then
			rate += value(s, unit)
			local family = Atlas.parts[unit.family]
			label.Line1.Text = Atlas.forms[unit.form][1]
			label.Line1.TextColor3 = Color3.fromHex(Atlas.forms[unit.form][2])
			label.Line2.Text = family[3][unit.id][1]
			label.Line2.TextColor3 = Color3.new(1,1,1)
			label.Line3.Text = family[1] .. "  •  Lv. 1"
			label.Line4.Text = "×" .. Atlas.forms[unit.form][3] .. " Cash"
		end
		label.Line3.Visible = unit ~= nil
		label.Line4.Visible = unit ~= nil
		label.Enabled = not unit or t >= slot.nextBox - Atlas.period
	end
	a.Rate.Face.Amount.Text = string.format("$%.2f/s", rate)
end

local function equip(s)
	local units = table.clone(s.owned)
	table.sort(units,function(a,b) return value(s,a) > value(s,b) end)
	local used = {}
	for _,slot in s.slots do
		if slot.unit then used[slot.unit] = true end
	end
	for _,unit in units do
		if used[unit] then continue end
		local worst
		for _,slot in s.slots do
			if slot.bought and (not worst or not slot.unit or (worst.unit and value(s,slot.unit) < value(s,worst.unit))) then
				worst = slot
			end
		end
		if worst and (not worst.unit or value(s,worst.unit) < value(s,unit)) then
			setUnit(s, worst, unit, now())
			used[unit] = true
		end
	end
	tell(s, "Highest earners equipped on purchased slots")
end

local function claim(s)
	local count = 0
	for i,part in Atlas.parts do
		for j in Atlas.forms do
			local key = "Set"..i.."_"..j
			if s.book:GetAttribute(key) then continue end
			local complete = false
			for k in part[3] do
				if not Atlas.allowed(i,k,j) then continue end
				complete = true
				if not s.book:GetAttribute(Atlas.token(i,k,j)) then complete=false break end
			end
			if complete then
				s.book:SetAttribute(key,true)
				count += 1
			end
		end
	end
	s.claims += count
	s.book:SetAttribute("Claims",s.claims)
	tell(s, count > 0 and ("Cash bonus +" .. (count*2) .. "%") or "Finish a set to claim its bonus")
end

local function addOwned(s, unit)
	table.insert(s.owned,unit)
	local node = Instance.new("Configuration")
	node.Name = tostring(#s.owned)
	node:SetAttribute("Family", unit.family)
	node:SetAttribute("Variant", unit.id)
	node:SetAttribute("Form", unit.form)
	node:SetAttribute("Slot", 0)
	node.Parent = s.ownedFolder
	unit.node = node
end

local function announce(s,unit)
	local form = Atlas.forms[unit.form]
	local name = form[1].." "..Atlas.key(unit.family,unit.id)
	-- Mythical and rarer rolls, Stand-exclusive evolutions and fusions are announced to the whole server.
	local loud = {Mythical=true, Divine=true, Transcendent=true, Exclusive=true, Fusion=true}
	if loud[form.tier] then
		local star = form.tier == "Transcendent" and "★★★ " or form.tier == "Divine" and "★★ " or "★ "
		remote:FireAllClients(star..s.owner.DisplayName.." summoned "..name.." ["..form.tier.."]!", unit.form)
	else
		tell(s, name.." awakened!")
	end
end

local function evolve(s, request)
	local forge = workspace.Map.Plaza:FindFirstChild("FusionHouse")
	local core = forge and forge:FindFirstChild("Core")
	local character = s.owner.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not core or not root or not hum or hum.Health<=0 or (root.Position-core.Position).Magnitude > 14 then
		tell(s,"Visit Mutation Fusion in the plaza")
		return
	end
	if type(request) ~= "table" then return end
	local family,id,index = request[1],request[2],request[3]
	if type(family)~="number" or type(id)~="number" or type(index)~="number" then return end
	if not Atlas.parts[family] or not Atlas.parts[family][3][id] or not Atlas.forms[index] then return end
	for _,slot in s.slots do
		if not slot.bought then tell(s,"Unlock all 10 slots to evolve") return end
	end
	if not Atlas.canEvolve(s.book,family,id,index) then tell(s,"Check the recipe in the Index") return end
	if not spend(s, Atlas.forms[index].cost) then return end
	local unit = {family=family,id=id,form=index}
	s.book:SetAttribute(Atlas.token(family,id,index),true)
	addOwned(s,unit)
	announce(s,unit)
end

local function activate(s, action, index)
	local a = s.station
	local t = now()
	local actionName = action
	if actionName == "Evolve" then
		evolve(s,index)
	elseif actionName == "Claim" then
		claim(s)
	elseif actionName == "EquipUnit" then
		local unit = typeof(index) == "number" and s.owned[index]
		if not unit then return end
		if unit.slotIndex and unit.slotIndex > 0 then
			tell(s, Atlas.parts[unit.family][3][unit.id][1] .. " is already on Slot " .. unit.slotIndex)
			return
		end
		local targetSlot
		for _, slot in s.slots do
			if slot.bought and not slot.unit then
				targetSlot = slot
				break
			end
		end
		if not targetSlot then
			for _, slot in s.slots do
				if slot.bought and (not targetSlot or (slot.unit and targetSlot.unit and value(s,slot.unit) < value(s,targetSlot.unit))) then
					targetSlot = slot
				end
			end
		end
		if not targetSlot then
			tell(s, "Buy a numbered slot first to equip Stands")
			return
		end
		setUnit(s, targetSlot, unit, t)
		tell(s, "Equipped " .. Atlas.parts[unit.family][3][unit.id][1] .. " on Slot " .. targetSlot.index)
	elseif action == "Roll" or action == "Recover" or action == "Purchase" then
		if s.held or t < s.ready then return end
		if action == "Roll" then
			s.previous = s.offer
			offer(s)
		elseif action == "Recover" then
			if not s.previous or not spend(s,24) then return end
			offer(s,s.previous)
			s.previous = nil
			s.auto = false
		else
			if not spend(s,Atlas.price,"Arrow") then return end
			s.held = s.offer
			s.owner:SetAttribute("ArrowForm",s.held.form)
			s.owner:SetAttribute("ArrowFamily",s.held.family)
			a:SetAttribute("Held",true)
			tell(s,"Bring your arrow to a numbered slot behind the box")
		end
	elseif action == "Slot" then
		local slot = s.slots[index]
		if not slot.bought then
			if not spend(s,Atlas.slotCost(index),"Slot") then return end
			slot.bought = true
			slot.pad:SetAttribute("Bought",true)
			tell(s, s.held and "Slot ready • use it again to awaken" or "Slot ready • buy a conveyor arrow")
		elseif s.held then
			local unit = s.held
			unit.id = rng:NextInteger(1, #Atlas.parts[unit.family][3])
			s.held = nil
			s.owner:SetAttribute("ArrowFamily",nil)
			s.owner:SetAttribute("ArrowForm",nil)
			a:SetAttribute("Held",false)
			addOwned(s, unit)
			s.book:SetAttribute(Atlas.token(unit.family,unit.id,unit.form),true)
			setUnit(s,slot,unit,t+1.4)
			offer(s)
			task.delay(1.4,function()
				if sessions[s.owner] == s then announce(s,unit) end
			end)
		end
	elseif action == "Collect" or action == "Sell" or action == "Enhance" then
		Crates.use(s, action, tell)
	elseif action == "Upgrade" then
		if s.level < 20 and spend(s,s.level*1000) then
			s.level += 1
			tell(s,"Rare+ Stand weight +" .. (s.level-1)*10 .. "%")
		end
	elseif action == "Double" or action == "Quad" then
		if t < s.untilTime then tell(s,"Luck active for "..math.ceil(s.untilTime-t).."s") return end
		if not spend(s,action=="Double" and 199 or 399) then return end
		s.boost = action=="Double" and 2 or 4
		s.untilTime = t+120
		tell(s,s.boost.."× Rare+ Stand luck for the next 2 minutes")
	elseif action == "Settings" then
		s.auto = not s.auto
		tell(s,s.auto and "Auto roll • skips Normal every 4s" or "Manual roll")
	elseif action == "Equip" then
		equip(s)
	elseif action == "Skip" then
		local gain = 0
		for _,slot in s.slots do
			if slot.unit and slot.nextBox-t <= 4 then gain += value(s,slot.unit)*Atlas.period end
		end
		if gain <= 199 then tell(s,"Wait for more than $199 of gems in transit") return end
		if spend(s,199) then
			for _,slot in s.slots do
				if slot.unit and slot.nextBox-t <= 4 then
					slot.pad:SetAttribute("Skipped",slot.nextBox)
					slot.nextBox += Atlas.period
				end
			end
			s.bank += gain
		end
	end
	update(s)
end

function Farm.attach(player, plot)
	local a = plot:FindFirstChild("ArrowStation")
	if not a then return end
	local book = Instance.new("Folder")
	book.Name = "Discoveries"
	book.Parent = player
	local ownedFolder = Instance.new("Folder")
	ownedFolder.Name = "OwnedStands"
	ownedFolder.Parent = player
	local s = {owner=player, cash=player.leaderstats.Cash, book=book, ownedFolder=ownedFolder, station=a, slots={}, owned={},
		bank=0, claims=0, level=1, auto=false, boost=1, untilTime=0, lastLuckSec=0, last=0, connections={}}
	sessions[player] = s
	Crates.attach(s)
	s.cash.Value = Atlas.starter
	for i=1,10 do
		local pad = plot.StandPads["StandPad"..i]
		s.slots[i] = {pad=pad, index=i}
	end
	if preview then
		for family, group in Atlas.parts do
			for id in group[3] do
				book:SetAttribute(Atlas.token(family, id, 1), true)
				addOwned(s, {family=family, id=id, form=1})
			end
		end
		-- One running slot makes the full production cycle visible on spawn.
		local first = s.slots[1]
		first.bought = true
		first.pad:SetAttribute("Bought",true)
		setUnit(s, first, s.owned[1], now())
	end
	for _,pr in plot:GetDescendants() do
		if not pr:IsA("ProximityPrompt") then continue end
		local pad = pr:FindFirstAncestorWhichIsA("Model")
		if pad ~= a and not pad:GetAttribute("PadIndex") then continue end
		pr.Enabled = true
		table.insert(s.connections,pr.Triggered:Connect(function(who)
			Farm.use(who,pr.Name,pad:GetAttribute("PadIndex"),pr)
		end))
	end
	offer(s)
	update(s)
	task.spawn(function()
		while sessions[player] == s do
			task.wait(.2)
			if sessions[player] ~= s then break end
			local t = now()
			local dirty = not s.held and not a.Offer.Purchase.Enabled and t >= s.ready
			if s.auto and not s.held and s.offer.form==1 and t >= s.ready+4 then
				s.previous = s.offer
				offer(s)
				dirty = true
			end
			local luckSec = s.untilTime > t and math.ceil(s.untilTime - t) or 0
			if luckSec ~= s.lastLuckSec then
				s.lastLuckSec = luckSec
				dirty = true
			end
			for _,slot in s.slots do
				if slot.unit and not slot.pad.StandAnchor.Label.Enabled and t >= slot.nextBox - Atlas.period then dirty = true end
				if slot.unit and t >= slot.nextBox then
					s.bank += value(s,slot.unit)*Atlas.period
					slot.nextBox += Atlas.period
					dirty = true
				end
			end
			if dirty then update(s) end
		end
	end)
end

function Farm.use(player, action, index, from)
	local s = sessions[player]
	if not s or now()-s.last < .32 then return end
	if action ~= "Evolve" and action ~= "Claim" and action ~= "EquipUnit" then
		local target = if action == "Slot" and s.slots[index] then s.slots[index].pad.StandAnchor else s.station:FindFirstChild(({Purchase="Offer",Collect="Bank"})[action] or action)
		local prompt = target and target:FindFirstChild(action)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Enabled or (from and from ~= prompt)
			or not root or not hum or hum.Health<=0 or (root.Position-target.Position).Magnitude > prompt.MaxActivationDistance+1.5 then return end
	end
	s.last = now()
	activate(s,action,index)
end

function Farm.detach(player)
	local s = sessions[player]
	if not s then return end
	sessions[player] = nil
	Crates.detach(s)
	for _,conn in s.connections do conn:Disconnect() end
	for _,slot in s.slots do
		for _,k in {"StandId","Form","Family","Start","Bought","Variant","Skipped"} do slot.pad:SetAttribute(k,nil) end
		slot.unit = nil
		slot.bought = false
		local label = slot.pad.StandAnchor.Label
		label.Line1.TextColor3 = Color3.new(1,1,1)
		label.Line2.TextColor3 = Color3.fromHex("FFCA52")
	end
	s.bank, s.level, s.previous, s.auto, s.held, s.untilTime, s.boost, s.lastLuckSec = 0,1,nil,false,nil,0,1,0
	if s.ownedFolder then s.ownedFolder:Destroy() end
	if s.book then s.book:Destroy() end
	update(s)
	for _,k in {"Family","Form","Held","Arrival"} do s.station:SetAttribute(k,nil) end
	s.station.Offer.Label.Enabled = false
	for _,pr in s.station.Parent:GetDescendants() do
		if pr:IsA("ProximityPrompt") then pr.Enabled=false end
	end
end

remote.OnServerEvent:Connect(function(player, action, index)
	if action == "Evolve" or action == "Claim" or action == "EquipUnit" then Farm.use(player, action, index) end
end)
Players.PlayerRemoving:Connect(Farm.detach)
return Farm
