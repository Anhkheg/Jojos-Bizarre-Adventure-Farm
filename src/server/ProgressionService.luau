-- Server side of the long-term systems. The server owns every roll, price and
-- reward; clients only send intents over ReplicatedStorage.Features and read the
-- attributes published on their Player and on Workspace.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local Atlas = require(RS.Shared.Atlas)
local P = require(RS.Shared.Progression)
local Products = require(RS.Shared.Products)

local ProgressionService = {}
local api -- functions handed over by Farm.init
local rng = Random.new()
local remote = Instance.new("RemoteEvent")
remote.Name = "Features"
remote.Parent = RS

local ITEM_IDS = { "Corpse", "Rokakaka", "Fragment", "Wheel" }
local function serverNow() return workspace:GetServerTimeNow() end

-- Save data ------------------------------------------------------------------
local function blank()
	return {
		items = { Corpse = 0, Rokakaka = 0, Fragment = 0, Wheel = 0 },
		pity = { Grade = { 0, 0 }, Trait = { 0, 0 }, Mutation = { 0, 0 } },
		streak = { day = 0, last = 0, claimed = 0 },
		market = { rot = 0, bought = {} },
		tower = { best = 0 },
		receipts = {},
	}
end

local function count(v, cap)
	v = tonumber(v)
	if not v or v ~= v or v < 0 then return 0 end
	return math.min(math.floor(v), cap or 1e12)
end

function ProgressionService.unpack(raw)
	local out = blank()
	if type(raw) ~= "table" then return out end
	if type(raw.items) == "table" then
		for _, id in ITEM_IDS do out.items[id] = count(raw.items[id], 1e6) end
	end
	if type(raw.pity) == "table" then
		for _, kind in { "Grade", "Trait", "Mutation" } do
			local row = raw.pity[kind]
			if type(row) == "table" then out.pity[kind] = { count(row[1], 1e5), count(row[2], 1e5) } end
		end
	end
	if type(raw.streak) == "table" then
		out.streak = { day = math.clamp(count(raw.streak.day), 0, #P.Streak), last = count(raw.streak.last), claimed = count(raw.streak.claimed) }
	end
	if type(raw.market) == "table" then
		out.market.rot = count(raw.market.rot)
		if type(raw.market.bought) == "table" then
			for i = 1, 3 do out.market.bought[i] = raw.market.bought[i] == true or raw.market.bought[tostring(i)] == true end
		end
	end
	if type(raw.tower) == "table" then out.tower.best = count(raw.tower.best, 1e5) end
	if type(raw.receipts) == "table" then
		for _, id in raw.receipts do
			if type(id) == "string" and #out.receipts < 30 then table.insert(out.receipts, id) end
		end
	end
	return out
end

function ProgressionService.pack(s)
	local p = s.prog
	if not p then return nil end
	return {
		items = table.clone(p.items),
		pity = { Grade = table.clone(p.pity.Grade), Trait = table.clone(p.pity.Trait), Mutation = table.clone(p.pity.Mutation) },
		streak = table.clone(p.streak),
		-- Keep all three indices dense, including when only offer 3 sold.
		market = { rot = p.market.rot, bought = {
			p.market.bought[1] == true, p.market.bought[2] == true, p.market.bought[3] == true,
		} },
		tower = { best = p.tower.best },
		receipts = table.clone(p.receipts),
	}
end

-- Publishing -----------------------------------------------------------------
local function income(s): number
	return s.owner:GetAttribute("FarmIncome") or 0
end

local function publish(s)
	local p, o = s.prog, s.owner
	for _, id in ITEM_IDS do o:SetAttribute("Item_" .. id, p.items[id]) end
	o:SetAttribute("PityGrade1", p.pity.Grade[1])
	o:SetAttribute("PityGrade2", p.pity.Grade[2])
	o:SetAttribute("PityTrait1", p.pity.Trait[1])
	o:SetAttribute("PityTrait2", p.pity.Trait[2])
	o:SetAttribute("PityMutation1", p.pity.Mutation[1])
	o:SetAttribute("PityMutation2", p.pity.Mutation[2])
	o:SetAttribute("StreakDay", p.streak.day)
	o:SetAttribute("StreakClaimed", p.streak.claimed == P.today())
	local rot = P.marketRotation()
	if p.market.rot ~= rot then
		p.market.rot = rot
		p.market.bought = {}
	end
	local bought = {}
	for i = 1, 3 do bought[i] = p.market.bought[i] and "1" or "0" end
	o:SetAttribute("MarketBought", table.concat(bought, ","))
	o:SetAttribute("MarketLevel", s.level)
	o:SetAttribute("TowerBest", p.tower.best)
	o:SetAttribute("OfflinePending", p.offlinePending or 0)
	o:SetAttribute("CorpseCost", P.itemCost("Corpse", income(s)))
	o:SetAttribute("RokakakaCost", P.itemCost("Rokakaka", income(s)))
	o:SetAttribute("FragmentCost", P.itemCost("Fragment", income(s)))
end
ProgressionService.publish = publish

-- Unit helpers ---------------------------------------------------------------
function ProgressionService.syncUnit(s, unit)
	local node = unit.node
	if node then
		node:SetAttribute("Level", unit.level or 1)
		node:SetAttribute("Grade", unit.grade or 1)
		node:SetAttribute("Trait", unit.trait or 0)
		node:SetAttribute("Form", unit.form)
	end
	local slot = unit.slotIndex and s.slots[unit.slotIndex]
	if slot and slot.unit == unit then
		slot.pad:SetAttribute("Level", unit.level or 1)
		slot.pad:SetAttribute("Grade", unit.grade or 1)
		slot.pad:SetAttribute("Trait", unit.trait or 0)
		slot.pad:SetAttribute("Form", unit.form)
	end
end

-- Adds a won/bought Stand, records it in the Index and places it on an empty slot.
local function grantStand(s, family, id, form)
	local unit = { family = family, id = id, form = form, level = 1, grade = 1, trait = 0 }
	api.addOwned(s, unit)
	s.book:SetAttribute(Atlas.token(family, id, form), true)
	local placed
	for _, slot in s.slots do
		if slot.bought and not slot.unit then
			api.setUnit(s, slot, unit, api.now())
			placed = slot.index
			break
		end
	end
	api.questRefresh(s)
	api.update(s)
	return unit, placed
end

local function standName(family, id, form)
	return Atlas.forms[form][1] .. " " .. Atlas.key(family, id)
end

-- Passes and boosts ------------------------------------------------------------
local function checkPasses(s)
	s.passes = s.passes or {}
	for _, pass in Products.Passes do
		if pass.id > 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, s.owner.UserId, pass.id)
			if ok and owns then s.passes[pass.key] = true end
		end
	end
end

function ProgressionService.ownsPass(s, key: string): boolean
	return s.passes ~= nil and s.passes[key] == true
end

-- Extra luck (added) and cash (multiplied) from passes and server-wide events.
function ProgressionService.boosts(s): (number, number)
	local t = serverNow()
	local luck, cash = 0, 1
	if ProgressionService.ownsPass(s, "DoubleLuck") then luck += 1 end
	if ProgressionService.ownsPass(s, "DoubleCash") then cash *= 2 end
	if ProgressionService.ownsPass(s, "VIP") then cash *= 1.1 end
	if t < (workspace:GetAttribute("ServerLuckUntil") or 0) then luck += Products.SERVER_LUCK_BONUS end
	local start = workspace:GetAttribute("ZaWarudoStart") or 0
	if t >= start + P.Events.cinematic and t < (workspace:GetAttribute("ZaWarudoUntil") or 0) then cash *= P.Events.cash end
	if t < (workspace:GetAttribute("WeatherUntil") or 0) then luck += P.Weather.luck end
	return luck, cash
end

local function syncAll()
	for _, s in api.sessions do
		api.syncStats(s)
		api.update(s)
	end
end

-- Lab rerolls --------------------------------------------------------------------
local LAB = {
	Grade = { item = "Corpse", list = P.Grades, pity = P.GradePity, field = "grade", default = 1 },
	Trait = { item = "Rokakaka", list = P.Traits, pity = P.TraitPity, field = "trait", default = 0 },
	Mutation = { item = "Fragment", list = P.Mutations, pity = P.MutationPity, field = "form", default = 1 },
}

local function labRoll(s, kind, slotIndex, stops)
	local lab = LAB[kind]
	local slot = lab and typeof(slotIndex) == "number" and s.slots[slotIndex]
	local unit = slot and slot.unit
	if not unit then
		api.tell(s, "Put a Stand on that slot first")
		return
	end
	local current = unit[lab.field] or lab.default
	-- Auto Roll guard: never roll past a result the player asked to keep.
	if type(stops) == "table" then
		for _, rank in stops do
			if rank == current then
				remote:FireClient(s.owner, "LabStop", { kind = kind, slot = slotIndex, rank = current })
				return
			end
		end
	end
	local p = s.prog
	if p.items[lab.item] < 1 then
		api.tell(s, "No " .. P.Items[lab.item].name .. " left • buy more at the Lab")
		remote:FireClient(s.owner, "LabStop", { kind = kind, slot = slotIndex, rank = current, empty = true })
		return
	end
	p.items[lab.item] -= 1
	local counters = p.pity[kind]
	counters[1] += 1
	counters[2] += 1
	local minRank = 1
	if counters[2] >= lab.pity[2].goal then
		minRank = lab.pity[2].rank
	elseif counters[1] >= lab.pity[1].goal then
		minRank = lab.pity[1].rank
	end
	local rank
	if kind == "Mutation" then
		-- Same luck as rolling an Arrow (upgrades, passes, Server Luck, rain).
		rank = Atlas.mutation.roll(rng, s.luckMult)
		if rank < minRank then rank = P.pick(lab.list, rng, minRank) end
	else
		rank = P.pick(lab.list, rng, minRank)
	end
	if rank >= lab.pity[1].rank then counters[1] = 0 end
	if rank >= lab.pity[2].rank then counters[2] = 0 end
	unit[lab.field] = rank
	if kind == "Mutation" then s.book:SetAttribute(Atlas.token(unit.family, unit.id, rank), true) end
	ProgressionService.syncUnit(s, unit)
	api.update(s)
	publish(s)
	remote:FireClient(s.owner, "LabResult", { kind = kind, slot = slotIndex, rank = rank })
	if rank >= lab.pity[1].rank then
		remote:FireAllClients("Banner", string.format("%s rolled %s %s on %s!", s.owner.DisplayName, kind, lab.list[rank].id, Atlas.key(unit.family, unit.id)))
	end
end

local function buyItem(s, id, n)
	n = if n == 10 then 10 else 1
	local cost = P.itemCost(id, income(s))
	if not cost then return end
	if not api.spend(s, cost * n, "Item") then return end
	s.prog.items[id] += n
	publish(s)
	api.tell(s, string.format("Bought %d %s", n, P.Items[id].name))
end

-- Stand levels ---------------------------------------------------------------------
local function levelUp(s, slotIndex, want)
	local slot = typeof(slotIndex) == "number" and s.slots[slotIndex]
	local unit = slot and slot.unit
	if not unit then return end
	want = if want == 10 then 10 elseif want == "max" then P.MAX_LEVEL else 1
	local level = unit.level or 1
	if level >= P.MAX_LEVEL then
		api.tell(s, "Already MAX level")
		return
	end
	local n, total = P.bulkLevels(unit.family, level, want, s.cash.Value)
	if n == 0 then
		api.tell(s, "Need " .. P.formatCash(P.levelCost(unit.family, level) - s.cash.Value) .. " more")
		return
	end
	if not api.spend(s, total, "Level") then return end
	unit.level = level + n
	ProgressionService.syncUnit(s, unit)
	api.update(s)
	publish(s)
	api.tell(s, string.format("%s reached Lv. %d", Atlas.key(unit.family, unit.id), unit.level))
end

-- Daily streak -------------------------------------------------------------------
local function rollStreak(s)
	local st = s.prog.streak
	local today = P.today()
	if st.last == today and st.day > 0 then return end
	if st.last == today - 1 and st.day > 0 then
		st.day = st.day % #P.Streak + 1
	else
		st.day = 1
	end
	st.last = today
end

local function grantItems(s, items)
	for id, n in items do s.prog.items[id] += n end
end

local function claimStreak(s)
	local st = s.prog.streak
	if st.claimed == P.today() then
		api.tell(s, "Come back tomorrow for Day " .. (st.day % #P.Streak + 1))
		return
	end
	local reward = P.Streak[st.day]
	if not reward then return end
	st.claimed = P.today()
	local cash = P.streakCash(st.day, income(s))
	if cash > 0 then s.cash.Value += cash end
	if reward.items then grantItems(s, reward.items) end
	publish(s)
	api.tell(s, string.format("DAY %d CLAIMED: %s%s", st.day, reward.title, if cash > 0 then " " .. P.formatCash(cash) else ""))
end

-- Arrow Wheel ---------------------------------------------------------------------
local function spinWheel(s)
	if s.prog.items.Wheel < 1 then
		api.tell(s, "No Arrow Wheel Tokens • earn them from the daily streak or DIO's Tower")
		return
	end
	s.prog.items.Wheel -= 1
	local tier = P.wheelTier(s.level)
	local id = rng:NextInteger(1, #Atlas.parts[tier][3])
	local form = Atlas.mutation.roll(rng, s.luckMult)
	local _, placed = grantStand(s, tier, id, form)
	publish(s)
	remote:FireClient(s.owner, "WheelResult", { tier = tier, id = id, form = form, slot = placed })
	task.delay(4.6, function()
		if api.sessions[s.owner] == s then
			api.tell(s, standName(tier, id, form) .. (if placed then " placed on Slot " .. placed else " added to your Inventory"))
		end
	end)
end

-- Pucci's Black Market -----------------------------------------------------------
local function marketBuy(s, index)
	if typeof(index) ~= "number" or index < 1 or index > 3 or index % 1 ~= 0 then return end
	publish(s) -- rolls the rotation over if it changed
	local p = s.prog
	if p.market.bought[index] then
		api.tell(s, "Sold out until the next restock")
		return
	end
	local offer = P.marketOffers(p.market.rot, s.level)[index]
	if not api.spend(s, offer.price, "Market") then return end
	p.market.bought[index] = true
	local _, placed = grantStand(s, offer.tier, offer.id, offer.form)
	publish(s)
	api.tell(s, "Pucci sold you " .. standName(offer.tier, offer.id, offer.form) .. (if placed then " • Slot " .. placed else " • in Inventory"))
end

-- DIO's Tower ---------------------------------------------------------------------
local function towerTeam(s)
	local team = {}
	for _, slot in s.slots do
		if slot.unit then table.insert(team, slot.unit) end
	end
	table.sort(team, function(a, b) return api.value(s, a) > api.value(s, b) end)
	local power, names = 0, {}
	for i = 1, math.min(P.Tower.TEAM, #team) do
		power += api.value(s, team[i])
		table.insert(names, Atlas.sid(team[i].family, team[i].id) .. ":" .. team[i].form)
	end
	return power, names
end

local function towerEnd(s, run, floor)
	local o = s.owner
	s.towerRun = nil
	o:SetAttribute("TowerState", "ended")
	o:SetAttribute("TowerBest", s.prog.tower.best)
	remote:FireClient(o, "TowerEnd", { floor = floor, cleared = floor - 1, best = s.prog.tower.best, earned = run.earned })
end

local function towerStart(s, auto)
	if s.towerRun then return end
	local power, names = towerTeam(s)
	if power <= 0 then
		api.tell(s, "Put Stands on your slots first • your best 4 fight")
		return
	end
	local run = { auto = auto == true, earned = 0, go = false }
	s.towerRun = run
	local o = s.owner
	o:SetAttribute("TowerTeam", power)
	o:SetAttribute("TowerTeamIds", table.concat(names, ","))
	o:SetAttribute("TowerAuto", run.auto)
	task.spawn(function()
		local floor = 1
		while api.sessions[o] == s and s.towerRun == run and floor <= 999 do
			local enemy = P.enemyPower(floor)
			o:SetAttribute("TowerFloor", floor)
			o:SetAttribute("TowerEnemy", enemy)
			o:SetAttribute("TowerState", "fighting")
			o:SetAttribute("TowerFightAt", serverNow())
			task.wait(P.Tower.floorTime)
			if api.sessions[o] ~= s or s.towerRun ~= run then return end
			local roll = power * (1 + rng:NextNumber(-P.Tower.swing, P.Tower.swing))
			if roll < enemy then
				towerEnd(s, run, floor)
				return
			end
			local reward = P.floorReward(floor, income(s))
			s.cash.Value += reward
			run.earned += reward
			local bonus = nil
			if floor % 10 == 0 then
				s.prog.items.Wheel += 1
				bonus = "+1 Wheel Token"
			elseif floor % 5 == 0 then
				s.prog.items.Corpse += 1
				bonus = "+1 Corpse Part"
			end
			if floor > s.prog.tower.best then s.prog.tower.best = floor end
			publish(s)
			remote:FireClient(o, "TowerFloor", { floor = floor, reward = reward, bonus = bonus })
			floor += 1
			if not run.auto then
				o:SetAttribute("TowerState", "paused")
				o:SetAttribute("TowerFloor", floor)
				o:SetAttribute("TowerEnemy", P.enemyPower(floor))
				run.go = false
				while not run.go and not run.auto do
					task.wait(0.2)
					if api.sessions[o] ~= s or s.towerRun ~= run then return end
				end
			end
		end
	end)
end

-- Server events ---------------------------------------------------------------------
function ProgressionService.zaWarudo()
	local t = serverNow()
	workspace:SetAttribute("ZaWarudoStart", t)
	workspace:SetAttribute("ZaWarudoUntil", t + P.Events.cinematic + P.Events.window)
	remote:FireAllClients("ZaWarudo", { start = t, cinematic = P.Events.cinematic, window = P.Events.window })
	task.delay(P.Events.cinematic + 0.05, syncAll)
	task.delay(P.Events.cinematic + P.Events.window + 0.1, syncAll)
end

-- Weather Report's rain. Exported so tests can start it without waiting for the clock.
function ProgressionService.weather()
	local t = serverNow()
	local untilAt = math.max(workspace:GetAttribute("WeatherUntil") or 0, t) + P.Weather.duration
	workspace:SetAttribute("WeatherUntil", untilAt)
	syncAll()
	remote:FireAllClients("Banner", string.format("%s! Luck +%gx for %d minutes", P.Weather.name, P.Weather.luck, P.Weather.duration // 60))
	task.delay(untilAt - t + 0.1, syncAll)
end

local function serverLuck()
	local t = serverNow()
	local untilAt = math.max(workspace:GetAttribute("ServerLuckUntil") or 0, t) + Products.SERVER_LUCK_SECS
	workspace:SetAttribute("ServerLuckUntil", untilAt)
	syncAll()
	task.delay(untilAt - t + 0.1, syncAll)
end

-- Robux receipts ----------------------------------------------------------------------
local function grantProduct(s, key)
	if key == "DoubleOffline" then
		local pending = s.prog.offlinePending or 0
		s.bank += pending
		s.prog.offlinePending = 0
		api.tell(s, "Offline cash doubled: +" .. P.formatCash(pending) .. " in your crate")
	elseif key == "ServerLuck" then
		serverLuck()
		remote:FireAllClients("Banner", s.owner.DisplayName .. " boosted Server Luck x2 for 15 minutes!")
	elseif key == "ForceZaWarudo" then
		ProgressionService.zaWarudo()
	elseif key == "CorpsePack" then
		s.prog.items.Corpse += 5
	elseif key == "RokakakaPack" then
		s.prog.items.Rokakaka += 5
	elseif key == "WheelPack" then
		s.prog.items.Wheel += 3
	else
		return false
	end
	publish(s)
	api.update(s)
	return true
end

-- Exported for testing in Studio. A product with id 0 never reaches
-- ProcessReceipt, and Roblox never lets a script read a callback back, so
-- tests call these instead. Server-only: clients cannot require this module.
function ProgressionService.grantProduct(player: Player, key: string): boolean
	local s = api and api.sessions[player]
	if not s or not s.prog then return false end
	return grantProduct(s, key)
end

local byId = {}
for _, p in Products.Dev do
	if p.id > 0 then byId[p.id] = p end
end

local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local s = player and api and api.sessions[player]
	local product = byId[info.ProductId]
	if not s or not s.prog or not product then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if table.find(s.prog.receipts, info.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	if not grantProduct(s, product.key) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	table.insert(s.prog.receipts, info.PurchaseId)
	while #s.prog.receipts > 30 do table.remove(s.prog.receipts, 1) end
	api.persist(s)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

MarketplaceService.ProcessReceipt = processReceipt
ProgressionService.processReceipt = processReceipt

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
	local s = bought and api and api.sessions[player]
	if not s then return end
	for _, pass in Products.Passes do
		if pass.id == passId then
			s.passes = s.passes or {}
			s.passes[pass.key] = true
			api.syncStats(s)
			api.update(s)
			api.tell(s, pass.name .. " unlocked!")
		end
	end
end)

-- Global leaderboard (OrderedDataStore; falls back to this server when unavailable) --
local topStore
do
	local ok = pcall(function()
		topStore = DataStoreService:GetOrderedDataStore("JJBAF_TopCash_v1")
	end)
	if not ok then topStore = nil end
end
local globalTop = nil
local nameCache = {}
ProgressionService.onTopChanged = nil

function ProgressionService.globalTop()
	return globalTop
end

local function leaderboardEnabled()
	return topStore ~= nil and not (RunService:IsStudio() and Atlas.previewInStudio)
end

local function refreshGlobal()
	if not leaderboardEnabled() then return end
	for player, s in api.sessions do
		pcall(function() topStore:SetAsync("u_" .. player.UserId, math.floor(s.cash.Value)) end)
	end
	local ok, pages = pcall(function() return topStore:GetSortedAsync(false, 5) end)
	if not ok or not pages then return end
	local entries = {}
	for _, row in pages:GetCurrentPage() do
		local userId = tonumber(string.match(row.key, "^u_(%d+)$"))
		if userId then
			if not nameCache[userId] then
				local okName, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
				nameCache[userId] = if okName then name else ("Player " .. userId)
			end
			table.insert(entries, { name = nameCache[userId], cash = row.value })
		end
	end
	globalTop = entries
	if ProgressionService.onTopChanged then ProgressionService.onTopChanged() end
end

-- Session lifecycle -----------------------------------------------------------------
function ProgressionService.attach(s, saved)
	s.prog = ProgressionService.unpack(saved)
	rollStreak(s)
	task.spawn(function()
		checkPasses(s)
		if api.sessions[s.owner] == s then
			api.syncStats(s)
		end
	end)
	publish(s)
end

function ProgressionService.setOffline(s, amount)
	s.prog.offlinePending = amount
	publish(s)
end

function ProgressionService.detach(s)
	s.towerRun = nil
end

-- Client intents ------------------------------------------------------------------------
local last = {}
remote.OnServerEvent:Connect(function(player, action, a, b)
	local s = api and api.sessions[player]
	if not s or not s.prog or typeof(action) ~= "string" then return end
	local t = os.clock()
	if last[player] and t - last[player] < 0.12 then return end
	last[player] = t
	if action == "LabRoll" and LAB[a] ~= nil and type(b) == "table" then
		local stops = {}
		if type(b.stops) == "table" then
			for _, r in b.stops do
				if typeof(r) == "number" and #stops < 12 then table.insert(stops, r) end
			end
		end
		labRoll(s, a, b.slot, if b.auto then stops else nil)
	elseif action == "BuyItem" and (a == "Corpse" or a == "Rokakaka" or a == "Fragment") then
		buyItem(s, a, b)
	elseif action == "LevelUp" then
		levelUp(s, a, b)
	elseif action == "ClaimStreak" then
		claimStreak(s)
	elseif action == "SpinWheel" then
		spinWheel(s)
	elseif action == "MarketBuy" then
		marketBuy(s, a)
	elseif action == "TowerStart" then
		towerStart(s, a == true)
	elseif action == "TowerAuto" and s.towerRun then
		s.towerRun.auto = a == true
		player:SetAttribute("TowerAuto", s.towerRun.auto)
	elseif action == "TowerNext" and s.towerRun then
		s.towerRun.go = true
	elseif action == "TowerStop" and s.towerRun then
		towerEnd(s, s.towerRun, player:GetAttribute("TowerFloor") or 1)
	end
end)
Players.PlayerRemoving:Connect(function(player) last[player] = nil end)

-- Farm hands over its session helpers once, then the background clocks start.
function ProgressionService.init(farmApi)
	api = farmApi
	workspace:SetAttribute("UpdateAt", P.UPDATE_AT)
	workspace:SetAttribute("UpdateName", P.UPDATE_NAME)
	local nextEvent = serverNow() + P.Events.first
	workspace:SetAttribute("NextEventAt", nextEvent)
	local nextWeather = serverNow() + P.Weather.first
	workspace:SetAttribute("NextWeatherAt", nextWeather)
	local rotation = P.marketRotation()
	workspace:SetAttribute("MarketRotation", rotation)
	workspace:SetAttribute("MarketNextAt", (rotation + 1) * P.MARKET_PERIOD)
	task.spawn(function()
		local nextBoard = os.clock() + 15
		while true do
			task.wait(1)
			if serverNow() >= nextEvent then
				ProgressionService.zaWarudo()
				nextEvent = serverNow() + P.Events.interval
				workspace:SetAttribute("NextEventAt", nextEvent)
			end
			if serverNow() >= nextWeather then
				ProgressionService.weather()
				nextWeather = serverNow() + P.Weather.interval
				workspace:SetAttribute("NextWeatherAt", nextWeather)
			end
			local rot = P.marketRotation()
			if rot ~= rotation then
				rotation = rot
				workspace:SetAttribute("MarketRotation", rot)
				workspace:SetAttribute("MarketNextAt", (rot + 1) * P.MARKET_PERIOD)
				for _, s in api.sessions do
					if s.prog then publish(s) end
				end
				remote:FireAllClients("Banner", "Black Market restocked!")
			end
			if os.clock() >= nextBoard then
				nextBoard = os.clock() + 90
				task.spawn(refreshGlobal)
			end
		end
	end)
end

return ProgressionService
