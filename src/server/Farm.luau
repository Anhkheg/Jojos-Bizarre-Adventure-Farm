-- The server owns offers, discoveries, production clocks and the unclaimed bank.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Atlas = require(RS.Shared.Atlas)
local Upgrades = require(RS.Shared.Upgrades)
local Crates = require(script.Parent.Crates)
local PlayerData = require(script.Parent.PlayerData)
local QuestService = require(script.Parent.QuestService)
local Progression = require(RS.Shared.Progression)
local ProgressionService = require(script.Parent.ProgressionService)
do -- Configuration self-check: never rebalance, only report.
	local checks, failed = Atlas.validate(), 0
	for _, c in checks do
		if not c[2] then
			failed += 1
			warn("[Economy] FAILED: "..c[1].." ("..c[3]..")")
		end
	end
	print(string.format("[Economy] %d/%d probability & economy checks passed", #checks - failed, #checks))
end
-- Restore archived pairs on older local copies of the place. Never overwrite a custom model.
local bank = RS:WaitForChild("StandModels")
local archive = game.ServerStorage:FindFirstChild("RetiredPairs")
for family, tier in Atlas.parts do
	for _, row in tier[3] do
		local model = bank:FindFirstChild(row[1])
		if not model and archive then
			for _, candidate in archive:GetChildren() do
				if candidate:GetAttribute("Stand") == row[1] then
					model = candidate:Clone()
					model.Name = row[1]
					model:SetAttribute("Partner", row[2])
					model.Parent = bank
					break
				end
			end
		end
		-- A damaged cosmetic asset must not stop plot assignment or the Index.
		if not (model and model:FindFirstChild("Stand") and model:FindFirstChild("User")) then
			warn("Missing Stand pair: "..row[1])
			continue
		end
		model:SetAttribute("Tier", family)
		local stand = model.Stand
		if not stand:GetAttribute("Aura") then
			local visor = stand:FindFirstChild("Visor",true)
			stand:SetAttribute("Aura", visor and visor:IsA("BasePart") and visor.Color or Color3.fromHex(tier[2]))
		end
	end
end

local plaza = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Plaza")
local house = plaza and plaza:FindFirstChild("FusionHouse")
if house then
	for _, item in house:GetDescendants() do
		if item:IsA("TextLabel") and item.Name=="Title" then item.Text="MUTATION LAB"
		elseif item:IsA("TextLabel") and item.Name=="Subtitle" then item.Text="ODDS  •  INCOME  •  SIMULATOR"
		elseif item:IsA("ProximityPrompt") and item.Name=="OpenFusion" then
			item.ActionText="View statistics"
			item.ObjectText="Mutation Lab"
		end
	end
end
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

local function syncStats(s)
	local nowClock = os.clock()
	local luckBoost = if nowClock < (s.luckBoostUntil or 0) then (s.luckBoost or 0) else 0
	local cashBoost = if nowClock < (s.cashBoostUntil or 0) then (s.cashBoost or 0) else 0
	-- Passes, Server Luck and the ZA WARUDO window stack on top of upgrades and gifts.
	local extraLuck, eventCash = ProgressionService.boosts(s)
	s.luckMult = Upgrades.luckMultiplier(s.upgrades.Luck or 0) + luckBoost + extraLuck
	s.cashMult = (Upgrades.cashMultiplier(s.upgrades.Cash or 0) + cashBoost) * eventCash
	s.rollMult = Upgrades.rollMultiplier(s.upgrades.RollSpeed or 0)
	s.polishMult = Upgrades.polishMultiplier(s.upgrades.PolishSpeed or 0)
	local walkSpeed = Upgrades.walkSpeed(s.upgrades.WalkSpeed or 0)

	s.owner:SetAttribute("LuckMult", s.luckMult)
	s.owner:SetAttribute("CashMult", s.cashMult)
	s.owner:SetAttribute("RollMult", s.rollMult)
	s.owner:SetAttribute("PolishMult", s.polishMult)
	s.owner:SetAttribute("WalkSpeedVal", walkSpeed)
	for _, track in Upgrades.Tracks do
		s.owner:SetAttribute("Upgrade_" .. track.id, s.upgrades[track.id] or 0)
	end
	local char = s.owner.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = walkSpeed
	end
end

-- Highest tier the conveyor may roll. The Studio preview opens every tier for rolling
-- without touching s.level, so the real unlock (and the quest's Tier step) stays honest.
local function rollCap(s)
	return if s.previewTiers then #Atlas.parts else s.level
end

-- The conveyor displays the selected tier only. No random outcome exists before payment.
local function offer(s)
	s.ready = now() + 1.25 * (s.rollMult or 1)
	s.station:SetAttribute("Family", s.tier)
	s.station:SetAttribute("Form", nil)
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
		for _, k in {"StandId", "Form", "Family", "Variant", "Start", "Skipped", "Level", "Grade", "Trait"} do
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
	slot.pad:SetAttribute("Level", unit.level or 1)
	slot.pad:SetAttribute("Grade", unit.grade or 1)
	slot.pad:SetAttribute("Trait", unit.trait or 0)
	slot.nextBox = start + Atlas.period
end

-- base x mutation x grade x trait x level (cash boosts apply when the crate is sold).
local function value(s, unit)
	return Progression.unitRate(unit.family, unit.form, unit.level, unit.grade, unit.trait)
end

local function update(s)
	local a = s.station
	local held = s.held
	local t = now()
	local ready = t >= s.ready
	local tier = Atlas.parts[s.tier]
	local nextTier = Atlas.parts[s.level + 1]
	local canRoll = ready and not held
	local price = "$"..tier.roll
	a.Offer.Purchase.Enabled = canRoll
	a.Roll.Roll.Enabled = canRoll
	a.Recover.Recover.Enabled = false
	a.Recover.Label.Enabled = false
	a.Offer.Label.Enabled = canRoll
	a.Offer.Label.Line1.Text = tier[1]
	a.Offer.Label.Line1.TextColor3 = Color3.fromHex(tier[2])
	a.Offer.Label.Line2.Text = "Random mutation"
	a.Offer.Label.Line3.Text = price
	a.Offer.Purchase.ActionText = "Roll • "..price
	a.Roll.Roll.ActionText = "Roll • "..price
	a.Board.Face.Level.Text = tier[1].."  •  "..price.." / ROLL"
	a.Board.Face.Hint.Text = held and "TAKE YOUR ARROW TO A SLOT" or "SELECT A TIER  •  ROLL ONCE"
	a.Board.Face.Tag.Text = held and (Atlas.forms[held.form][1].."  •  "..Atlas.key(held.family,held.id)) or "OPEN INDEX FOR ODDS"
	a.Settings.Settings.ActionText = "View odds"
	a.Settings.Face:FindFirstChild("Name").Text = "Mutation\nLab"
	for key, step in {Double=-1, Quad=1} do
		local station = a[key]
		local label = step == -1 and "Previous tier" or "Next tier"
		station[key].ActionText = label
		station[key].Enabled = not held and rollCap(s) > 1
		station.Label.Line1.Text = label
		station.Label.Line2.Text = Atlas.parts[(s.tier-1+step)%rollCap(s)+1][1]
		station.Face.Factor.Text = step == -1 and "‹" or "›"
	end
	a.Upgrade.Upgrade.ActionText = nextTier and ("Unlock "..nextTier[1].." • $"..nextTier.unlock) or "All tiers unlocked"
	a.Upgrade.Label.Line1.Text = "Unlock tier"
	a.Upgrade.Label.Line2.Text = nextTier and nextTier[1] or "Complete"
	a.Upgrade.Label.Line3.Text = nextTier and ("$"..nextTier.unlock) or "MAX"
	a.Upgrade.Upgrade.Enabled = nextTier ~= nil and not held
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
			label.Line3.Text = family[1] .. "  •  Lv. " .. (unit.level or 1)
			label.Line4.Text = "Grade " .. Progression.Grades[unit.grade or 1].id .. "  •  $" .. string.format("%.2f", value(s, unit)) .. "/s"
		end
		label.Line3.Visible = unit ~= nil
		label.Line4.Visible = unit ~= nil
		label.Enabled = not unit or t >= slot.nextBox - Atlas.period
	end
	s.owner:SetAttribute("FarmIncome", rate)
	s.owner:SetAttribute("UnlockedTier", rollCap(s))
	s.owner:SetAttribute("MarketLevel", s.level)
	s.owner:SetAttribute("RollTier", s.tier)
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

local function addOwned(s, unit)
	unit.level = math.clamp(unit.level or 1, 1, Progression.MAX_LEVEL)
	unit.grade = math.clamp(unit.grade or 1, 1, #Progression.Grades)
	unit.trait = math.clamp(unit.trait or 0, 0, #Progression.Traits)
	table.insert(s.owned,unit)
	local node = Instance.new("Configuration")
	node.Name = tostring(#s.owned)
	node:SetAttribute("Family", unit.family)
	node:SetAttribute("Variant", unit.id)
	node:SetAttribute("Form", unit.form)
	node:SetAttribute("Slot", 0)
	node:SetAttribute("Level", unit.level)
	node:SetAttribute("Grade", unit.grade)
	node:SetAttribute("Trait", unit.trait)
	node.Parent = s.ownedFolder
	unit.node = node
end

local function announce(s,unit)
	local form = Atlas.forms[unit.form]
	local name = form[1].." "..Atlas.key(unit.family,unit.id)
	-- Announce the rarest rolls.
	local loud = {Mythical=true, Divine=true, Transcendent=true}
	if loud[form.tier] then
		local star = form.tier == "Transcendent" and "★★★ " or form.tier == "Divine" and "★★ " or "★ "
		remote:FireAllClients(star..s.owner.DisplayName.." summoned "..name.." ["..form.tier.."]!", unit.form)
	else
		tell(s, name.." awakened!")
	end
end

local function activate(s, action, index)
	local a = s.station
	local t = now()
	if action == "EquipUnit" then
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
	elseif action == "Roll" or action == "Purchase" then
		if s.held or t < s.ready or s.tier > rollCap(s) then return end
		local tier = Atlas.parts[s.tier]
		if not spend(s,tier.roll,"Arrow") then return end
		local id = rng:NextInteger(1,#tier[3])
		local form = Atlas.mutation.roll(rng, s.luckMult)
		s.held = {family=s.tier, id=id, form=form}
		s.owner:SetAttribute("ArrowForm",form)
		s.owner:SetAttribute("ArrowFamily",s.tier)
		a:SetAttribute("Held",true)
		tell(s, Atlas.forms[form][1].." "..tier[3][id][1].." • Bring to a slot")
		QuestService.progress(s, "Roll", 1)
		-- Chapter 1 finale: the Speedwagon Foundation places the Arrow on the first empty slot.
		if QuestService.autoPlace(s) then
			local held = s.held
			task.delay(0.8, function()
				if sessions[s.owner] ~= s or s.held ~= held then return end
				for _, slot in s.slots do
					if slot.bought and not slot.unit then
						activate(s, "Slot", slot.index)
						return
					end
				end
			end)
		end
	elseif action == "Slot" then
		local slot = s.slots[index]
		if not slot.bought then
			if not spend(s,Atlas.slotCost(index),"Slot") then return end
			slot.bought = true
			slot.pad:SetAttribute("Bought",true)
			QuestService.refresh(s)
			tell(s, s.held and "Slot ready • use it again to awaken" or "Slot ready • buy a conveyor arrow")
		elseif s.held then
			local unit = s.held
			s.held = nil
			s.owner:SetAttribute("ArrowFamily",nil)
			s.owner:SetAttribute("ArrowForm",nil)
			a:SetAttribute("Held",false)
			addOwned(s, unit)
			s.book:SetAttribute(Atlas.token(unit.family,unit.id,unit.form),true)
			setUnit(s,slot,unit,t+1.4)
			offer(s)
			QuestService.progress(s, "Awaken", 1)
			task.delay(1.4,function()
				if sessions[s.owner] == s then announce(s,unit) end
			end)
		end
	elseif action == "Collect" or action == "Sell" or action == "Enhance" then
		local cashBefore, rawBefore, busyBefore = s.cash.Value, s.raw, s.busy
		Crates.use(s, action, tell)
		if action == "Collect" and s.raw > rawBefore then
			QuestService.progress(s, "Collect", 1)
		elseif action == "Enhance" and s.busy and not busyBefore then
			QuestService.progress(s, "Polish", 1)
		elseif action == "Sell" and s.cash.Value > cashBefore then
			QuestService.progress(s, "SellCash", s.cash.Value - cashBefore)
			QuestService.progress(s, "Sell", 1)
		end
	elseif action == "Upgrade" then
		local tier = Atlas.parts[s.level+1]
		if not s.held and tier and spend(s,tier.unlock) then
			s.level += 1
			s.tier = s.level
			offer(s)
			QuestService.refresh(s)
			tell(s, tier[1].." unlocked • $"..tier.roll.." per roll")
		end
	elseif action == "Double" or action == "Quad" then
		if s.held then return end
		s.tier = (s.tier-1+(action=="Double" and -1 or 1))%rollCap(s)+1
		offer(s)
	elseif action == "Settings" then
		remote:FireClient(s.owner, "OpenLab")
	elseif action == "Equip" then
		equip(s)
		QuestService.progress(s, "EquipBest", 1)
	elseif action == "Skip" then
		local gain = 0
		for _,slot in s.slots do
			if slot.unit and slot.nextBox-t <= 4 then gain += math.round(value(s,slot.unit)*Atlas.period) end
		end
		local fee = if ProgressionService.ownsPass(s, "SkipTimers") then 0 else 199
		if gain <= fee then tell(s,"Wait for more than $"..fee.." of gems in transit") return end
		if fee == 0 or spend(s,fee) then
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

local function grantStudioPreview(s)
	if not RunService:IsStudio() or not Atlas.previewInStudio then
		return
	end
	-- Every tier can be rolled, but s.level stays real so unlocking a tier still counts.
	s.previewTiers = true
	s.tier = 1
	for family, tier in Atlas.parts do
		for id in tier[3] do
			for form in Atlas.forms do
				s.book:SetAttribute(Atlas.token(family, id, form), true)
				addOwned(s, {family = family, id = id, form = form, preview = true})
			end
		end
	end
	-- One working pad lets testers swap any variant straight from Inventory.
	-- preview flags keep these grants out of Speedwagon's quest steps.
	local first = s.slots[1]
	first.bought = true
	first.preview = true
	first.pad:SetAttribute("Bought", true)
	setUnit(s, first, s.owned[1], now())
	s.owner:SetAttribute("UnlockedTier", #Atlas.parts)
	s.owner:SetAttribute("RollTier", s.tier)
end

local function duration(seconds)
	if seconds >= 3600 then
		return string.format("%dh %dm", seconds // 3600, (seconds % 3600) // 60)
	end
	return string.format("%dm", math.max(1, seconds // 60))
end

-- Applies an unpacked save to a fresh session, then pays offline earnings into the crate.
local function restore(s, d)
	if d.fresh then return end
	s.cash.Value = d.cash
	s.level, s.tier = d.level, d.tier
	for i, bought in d.slots do
		local slot = s.slots[i]
		if slot and bought then
			slot.bought = true
			slot.pad:SetAttribute("Bought", true)
		end
	end
	for _, u in d.found do
		s.book:SetAttribute(Atlas.token(u.family, u.id, u.form), true)
	end
	local t = now()
	for _, u in d.owned do
		local unit = {family = u.family, id = u.id, form = u.form, level = u.level, grade = u.grade, trait = u.trait}
		addOwned(s, unit)
		local slot = s.slots[u.slot]
		if slot and slot.bought and not slot.unit then setUnit(s, slot, unit, t) end
	end
	if d.held then
		s.held = d.held
		s.owner:SetAttribute("ArrowForm", d.held.form)
		s.owner:SetAttribute("ArrowFamily", d.held.family)
		s.station:SetAttribute("Held", true)
	end
	if type(d.upgrades) == "table" then
		for k, v in d.upgrades do
			if Upgrades.ById[k] then
				s.upgrades[k] = math.clamp(v, 0, Upgrades.ById[k].maxLevel)
			end
		end
	end
	s.bank = d.bank
	local rate = 0
	for _, slot in s.slots do
		if slot.unit then rate += value(s, slot.unit) end
	end
	local earned, away = PlayerData.offlineEarnings(rate, d.seen)
	s.bank += earned
	if earned > 0 then ProgressionService.setOffline(s, earned) end
	if d.raw + d.polished > 0 then task.defer(Crates.restore, s, d.raw, d.polished) end
	if earned > 0 then
		s.owner:SetAttribute("OfflineCash", earned)
		s.owner:SetAttribute("OfflineAway", away)
		task.delay(4, function()
			if sessions[s.owner] ~= s then return end
			tell(s, string.format("Welcome back! Your Stands earned $%d in %s away • Double it in the Store", earned, duration(away)))
		end)
	end
end

local function persist(s, release)
	if s.saving then
		return PlayerData.save(s.owner.UserId, PlayerData.pack(s), release)
	end
	return false
end

ProgressionService.init({
	sessions = sessions, spend = spend, tell = tell, update = update, syncStats = syncStats,
	addOwned = addOwned, setUnit = setUnit, value = value, now = now,
	questRefresh = QuestService.refresh,
	persist = function(s) task.spawn(persist, s, false) end,
})

-- Studio-only test hook (nil on live servers) for driving a session from the command bar.
function Farm.session(player)
	if RunService:IsStudio() then return sessions[player] end
	return nil
end

function Farm.snapshot(player)
	local s = sessions[player]
	return s and PlayerData.pack(s)
end

function Farm.attach(player, plot)
	local book = player:FindFirstChild("Discoveries")
	if not book then
		book = Instance.new("Folder")
		book.Name = "Discoveries"
		book.Parent = player
	end
	local ownedFolder = player:FindFirstChild("OwnedStands")
	if not ownedFolder then
		ownedFolder = Instance.new("Folder")
		ownedFolder.Name = "OwnedStands"
		ownedFolder.Parent = player
	end
	local a = plot:FindFirstChild("ArrowStation")
	local pads = plot:FindFirstChild("StandPads")
	local missingPad = pads == nil
	if pads then
		for i = 1, 10 do
			if not pads:FindFirstChild("StandPad" .. i) then
				missingPad = true
				break
			end
		end
	end
	if not a or missingPad then
		if RunService:IsStudio() and Atlas.previewInStudio then
			for family, tier in Atlas.parts do
				for id in tier[3] do
					for form in Atlas.forms do
						book:SetAttribute(Atlas.token(family, id, form), true)
					end
				end
			end
			player:SetAttribute("UnlockedTier", #Atlas.parts)
			player:SetAttribute("RollTier", 1)
		end
		warn("[Farm] " .. plot.Name .. " is claimed, but it has no ArrowStation or a full set of StandPads, so farming did not start.")
		return
	end
	local record, reason = PlayerData.load(player)
	if player.Parent ~= Players then
		if record then PlayerData.release(player.UserId) end
		return
	end
	local s = {owner=player, cash=player.leaderstats.Cash, book=book, ownedFolder=ownedFolder, station=a, slots={}, owned={},
		upgrades={}, claimedRewards={}, sessionStart=now(), luckBoost=0, luckBoostUntil=0, cashBoost=0, cashBoostUntil=0,
		bank=0, level=1, tier=1, last=0, connections={}, saving=record ~= nil}
	sessions[player] = s
	player:SetAttribute("SessionStart", s.sessionStart)
	for _, reward in Upgrades.Rewards do
		player:SetAttribute("RewardClaimed_" .. reward.id, nil)
	end
	table.insert(s.connections, player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid", 10)
		if hum and hum:IsA("Humanoid") and sessions[player] == s then
			hum.WalkSpeed = Upgrades.walkSpeed(s.upgrades.WalkSpeed or 0)
		end
	end))
	Crates.attach(s)
	s.cash.Value = Atlas.starter
	for i=1,10 do
		local pad = pads["StandPad"..i]
		s.slots[i] = {pad=pad, index=i}
	end
	local saved = record and PlayerData.unpack(record)
	ProgressionService.attach(s, if saved and not saved.fresh then saved.prog else nil)
	if saved then
		restore(s, saved)
	elseif reason == "unavailable" then
		task.delay(4, function()
			if sessions[player] == s then tell(s, "Saving is unavailable right now • progress this session will not be saved") end
		end)
	end
	grantStudioPreview(s)
	syncStats(s)
	QuestService.attach(s, if saved and not saved.fresh then saved.quest else nil, tell)
	task.spawn(function()
		while sessions[player] == s do
			task.wait(PlayerData.AUTOSAVE)
			if sessions[player] == s then persist(s, false) end
		end
	end)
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
			local nowClock = os.clock()
			if (s.luckBoost > 0 and nowClock >= s.luckBoostUntil) or (s.cashBoost > 0 and nowClock >= s.cashBoostUntil) then
				if nowClock >= s.luckBoostUntil then s.luckBoost = 0 end
				if nowClock >= s.cashBoostUntil then s.cashBoost = 0 end
				syncStats(s)
			end
			local dirty = not s.held and not a.Offer.Purchase.Enabled and t >= s.ready
			for _,slot in s.slots do
				if slot.unit and not slot.pad.StandAnchor.Label.Enabled and t >= slot.nextBox - Atlas.period then dirty = true end
				if slot.unit and t >= slot.nextBox then
					s.bank += math.round(value(s,slot.unit)*Atlas.period)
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
	if action ~= "EquipUnit" then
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
	if s.saving then
		-- Pack before the wipe below; the save itself runs in the background.
		task.spawn(PlayerData.save, player.UserId, PlayerData.pack(s), true)
	end
	Crates.detach(s)
	ProgressionService.detach(s)
	for _,conn in s.connections do conn:Disconnect() end
	for _,slot in s.slots do
		for _,k in {"StandId","Form","Family","Start","Bought","Variant","Skipped","Level","Grade","Trait"} do slot.pad:SetAttribute(k,nil) end
		slot.unit = nil
		slot.bought = false
		local label = slot.pad.StandAnchor.Label
		label.Line1.TextColor3 = Color3.new(1,1,1)
		label.Line2.TextColor3 = Color3.fromHex("FFCA52")
	end
	s.bank, s.level, s.tier, s.held = 0,1,1,nil
	if s.ownedFolder then s.ownedFolder:Destroy() end
	if s.book then s.book:Destroy() end
	update(s)
	for _,k in {"Family","Form","Held","Arrival"} do s.station:SetAttribute(k,nil) end
	s.station.Offer.Label.Enabled = false
	for _,pr in s.station.Parent:GetDescendants() do
		if pr:IsA("ProximityPrompt") then pr.Enabled=false end
	end
end

-- Endless ladder: once all 12 gifts are claimed the ladder restarts from gift 1.
local function checkLadder(s)
	for _, reward in Upgrades.Rewards do
		if not s.claimedRewards[reward.id] then return end
	end
	s.claimedRewards = {}
	s.sessionStart = now()
	s.owner:SetAttribute("SessionStart", s.sessionStart)
	for _, reward in Upgrades.Rewards do
		s.owner:SetAttribute("RewardClaimed_" .. reward.id, nil)
	end
	task.delay(3.4, function()
		if sessions[s.owner] == s then tell(s, "New gift ladder started") end
	end)
end

local function grantReward(s, reward)
	s.claimedRewards[reward.id] = true
	s.owner:SetAttribute("RewardClaimed_" .. reward.id, true)
	local nowClock = os.clock()
	if reward.kind == "Cash" then
		s.cash.Value += reward.amount
	elseif reward.kind == "LuckBoost" then
		s.luckBoost = math.max(s.luckBoost or 0, reward.amount)
		s.luckBoostUntil = math.max(s.luckBoostUntil or 0, nowClock) + reward.duration
	elseif reward.kind == "CashBoost" then
		s.cashBoost = math.max(s.cashBoost or 0, reward.amount)
		s.cashBoostUntil = math.max(s.cashBoostUntil or 0, nowClock) + reward.duration
	elseif reward.kind == "Requiem" then
		s.cash.Value += reward.amount
		s.luckBoost = math.max(s.luckBoost or 0, reward.luck)
		s.luckBoostUntil = math.max(s.luckBoostUntil or 0, nowClock) + reward.duration
		s.cashBoost = math.max(s.cashBoost or 0, reward.cash)
		s.cashBoostUntil = math.max(s.cashBoostUntil or 0, nowClock) + reward.duration
	end
end

remote.OnServerEvent:Connect(function(player, action, index)
	if action == "EquipUnit" and typeof(index) == "number" and index % 1 == 0 then
		Farm.use(player, action, index)
		return
	end
	local s = sessions[player]
	if not s then return end
	if action == "BuyUpgrade" and typeof(index) == "string" then
		local track = Upgrades.ById[index]
		if not track then return end
		local lvl = s.upgrades[index] or 0
		local cost = Upgrades.cost(index, lvl)
		if not cost then
			tell(s, track.name .. " is already MAX level")
			return
		end
		if not spend(s, cost, "Upgrade") then return end
		s.upgrades[index] = lvl + 1
		syncStats(s)
		update(s)
		tell(s, "UPGRADED " .. track.name .. " Lv. " .. (lvl + 1))
		QuestService.progress(s, "Upgrade", 1)
	elseif action == "ClaimReward" and typeof(index) == "number" and index % 1 == 0 then
		local reward = Upgrades.Rewards[index]
		if not reward or s.claimedRewards[reward.id] then return end
		if now() - s.sessionStart < reward.time then
			tell(s, "Playtime gift not ready yet")
			return
		end
		grantReward(s, reward)
		syncStats(s)
		update(s)
		tell(s, "CLAIMED Gift #" .. reward.id .. ": " .. reward.title)
		QuestService.progress(s, "Gift", 1)
		checkLadder(s)
	elseif action == "ClaimAllRewards" then
		local claimed = 0
		local elapsed = now() - s.sessionStart
		for _, reward in Upgrades.Rewards do
			if not s.claimedRewards[reward.id] and elapsed >= reward.time then
				grantReward(s, reward)
				claimed += 1
			end
		end
		if claimed > 0 then
			syncStats(s)
			update(s)
			tell(s, string.format("CLAIMED %d Playtime %s!", claimed, claimed == 1 and "Gift" or "Gifts"))
			QuestService.progress(s, "Gift", claimed)
			checkLadder(s)
		else
			tell(s, "No playtime gifts ready yet")
		end
	end
end)
Players.PlayerRemoving:Connect(Farm.detach)
game:BindToClose(function()
	for player, s in sessions do
		if s.saving then task.spawn(persist, s, true) end
	end
	PlayerData.waitForPending(25)
end)
return Farm