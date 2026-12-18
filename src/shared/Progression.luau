-- Shared balance for the long-term Stand systems: levels, grades, traits, the daily
-- streak, the Arrow Wheel, Pucci's Black Market, DIO's Tower and server events.
-- Every number here is new (none replaces an existing price, odd or multiplier).
-- Final Stand income = base x mutation x grade x trait x level; boosts apply at the sale.
local Atlas = require(script.Parent:WaitForChild("Atlas"))

local P = {}

-- Stand levels -------------------------------------------------------------
P.MAX_LEVEL = 50
P.LEVEL_BONUS = 0.10 -- +10% income per level above 1
P.LEVEL_COST_SHARE = 0.5 -- level 1->2 costs half the tier's roll price
P.LEVEL_COST_GROWTH = 1.18

function P.levelMult(level: number): number
	return 1 + (math.clamp(level, 1, P.MAX_LEVEL) - 1) * P.LEVEL_BONUS
end

-- Cash to go from `level` to `level + 1` for a Stand of `family`.
function P.levelCost(family: number, level: number): number?
	if level >= P.MAX_LEVEL then return nil end
	local roll = Atlas.parts[family].roll
	return math.max(1, math.floor(roll * P.LEVEL_COST_SHARE * P.LEVEL_COST_GROWTH ^ (level - 1) + 0.5))
end

-- Levels bought and total cost for up to `want` levels with `cash`.
function P.bulkLevels(family: number, level: number, want: number, cash: number): (number, number)
	local n, total = 0, 0
	while n < want do
		local c = P.levelCost(family, level + n)
		if not c or total + c > cash then break end
		total += c
		n += 1
	end
	return n, total
end

-- Grades (Saint's Corpse Part) ----------------------------------------------
P.Grades = {
	{ id = "F", mult = 1.0, weight = 3500, color = "A6A6B8" },
	{ id = "E", mult = 1.1, weight = 2500, color = "CCD1E4" },
	{ id = "D", mult = 1.25, weight = 1700, color = "77EA60" },
	{ id = "C", mult = 1.45, weight = 1100, color = "48D6EC" },
	{ id = "B", mult = 1.75, weight = 650, color = "478DFF" },
	{ id = "A", mult = 2.2, weight = 340, color = "D682FF" },
	{ id = "S", mult = 3.0, weight = 150, color = "FFBF39" },
	{ id = "SS", mult = 4.5, weight = 50, color = "FF407C" },
	{ id = "∞", mult = 8.0, weight = 10, color = "77F7EF" },
}
-- Pity: after `goal` rolls without reaching `rank` or better, the next roll is at least `rank`.
P.GradePity = { { rank = 8, goal = 300, label = "SS" }, { rank = 9, goal = 1000, label = "∞" } }

-- Traits (Rokakaka Fruit). Rank 0 = no trait yet. ---------------------------
P.Traits = {
	{ id = "Hamon Adept", mult = 1.15, weight = 4000, color = "FFCA52" },
	{ id = "Ripple Born", mult = 1.3, weight = 2600, color = "48D6EC" },
	{ id = "Vampire", mult = 1.5, weight = 1700, color = "FF5A5A" },
	{ id = "Pillar Man", mult = 1.8, weight = 1000, color = "77EA60" },
	{ id = "Golden Spirit", mult = 2.3, weight = 500, color = "FFC321" },
	{ id = "Over Heaven", mult = 3.2, weight = 180, color = "D682FF" },
	{ id = "Requiem", mult = 5.0, weight = 20, color = "77F7EF" },
}
P.TraitPity = { { rank = 6, goal = 400, label = "Over Heaven" }, { rank = 7, goal = 1500, label = "Requiem" } }

-- Mutations (Arrow Fragment). The same odds and multipliers an Arrow rolls with
-- (Mutations.luau), so a reroll can never beat or undercut a fresh Arrow.
P.Mutations = {}
for rank, form in Atlas.forms do
	P.Mutations[rank] = { id = form[1], mult = form[3], weight = form.weight, color = form[2], chance = form.chance, rank = rank }
end
P.MutationPity = { { rank = 9, goal = 500, label = "Celestial" }, { rank = 10, goal = 1500, label = "Void" } }

local function finish(list)
	local total = 0
	for rank, row in list do
		total += row.weight
		row.rank = rank
	end
	for _, row in list do
		row.chance = 100 * row.weight / total
	end
	return total
end
P.GRADE_TOTAL = finish(P.Grades)
P.TRAIT_TOTAL = finish(P.Traits)
assert(P.GRADE_TOTAL == 10000 and P.TRAIT_TOTAL == 10000, "Grade/trait weights must total 10,000")

function P.gradeMult(rank: number?): number
	local g = P.Grades[rank or 1]
	return g and g.mult or 1
end

function P.traitMult(rank: number?): number
	local t = P.Traits[rank or 0]
	return t and t.mult or 1
end

-- Weighted pick restricted to ranks >= minRank.
function P.pick(list, rng: Random, minRank: number?): number
	local floor = minRank or 1
	local total = 0
	for rank, row in list do
		if rank >= floor then total += row.weight end
	end
	local ticket = rng:NextInteger(1, total)
	for rank, row in list do
		if rank >= floor then
			ticket -= row.weight
			if ticket <= 0 then return rank end
		end
	end
	return #list
end

-- Income of one Stand per second, rounded to cents.
function P.unitRate(family: number, form: number, level: number?, grade: number?, trait: number?): number
	local raw = Atlas.parts[family].base * Atlas.forms[form][3] * P.levelMult(level or 1) * P.gradeMult(grade) * P.traitMult(trait)
	return math.round(raw * 100) / 100
end

-- Reroll items ---------------------------------------------------------------
-- Cash price scales with the farm's income so they stay a sink late game.
P.Items = {
	Corpse = { name = "Saint's Corpse Part", short = "Corpse Part", desc = "Rerolls one Stand's Grade", base = 250, incomeSecs = 45, color = "FFBF39" },
	Rokakaka = { name = "Rokakaka Fruit", short = "Rokakaka", desc = "Rerolls one Stand's Trait", base = 400, incomeSecs = 75, color = "FF407C" },
	Fragment = { name = "Arrow Fragment", short = "Fragment", desc = "Rerolls one Stand's Mutation", base = 500, incomeSecs = 90, color = "C77DFF" },
	Wheel = { name = "Arrow Wheel Token", short = "Wheel Token", desc = "Spins the Arrow Wheel once", base = nil, color = "48D6EC" },
}

function P.itemCost(id: string, income: number): number?
	local item = P.Items[id]
	if not item or not item.base then return nil end
	return math.max(item.base, math.floor(income * item.incomeSecs))
end

-- Daily streak ---------------------------------------------------------------
-- Day N of 7; claiming once per UTC day. Missing a day restarts at Day 1, Day 7 loops to Day 1.
P.Streak = {
	{ title = "Cash", cashSecs = 120, cashMin = 300 },
	{ title = "1 Corpse Part", items = { Corpse = 1 } },
	{ title = "1 Rokakaka", items = { Rokakaka = 1 } },
	{ title = "Cash", cashSecs = 300, cashMin = 800 },
	{ title = "1 Wheel Token", items = { Wheel = 1 } },
	{ title = "2 Corpse + 2 Roka", items = { Corpse = 2, Rokakaka = 2 } },
	{ title = "2 Tokens + Cash", items = { Wheel = 2 }, cashSecs = 600, cashMin = 2500 },
}

function P.streakCash(day: number, income: number): number
	local r = P.Streak[day]
	if not r or not r.cashSecs then return 0 end
	return math.max(r.cashMin, math.floor(income * r.cashSecs))
end

function P.today(): number
	return os.time() // 86400
end

-- Arrow Wheel: one Stand from the tier ABOVE the player's unlock (top tier stays top).
function P.wheelTier(level: number): number
	return math.min(level + 1, #Atlas.parts)
end

-- Pucci's Black Market --------------------------------------------------------
P.MARKET_PERIOD = 20 * 60
P.MARKET_PRICE_FACTOR = 6 -- price = tier roll x mutation multiplier x 6

function P.marketRotation(): number
	return os.time() // P.MARKET_PERIOD
end

-- The same rotation and unlock level always produce the same three offers.
function P.marketOffers(rotation: number, level: number)
	local offers = {}
	for i = 1, 3 do
		local r = Random.new(rotation * 1009 + i * 7919)
		local tier = math.clamp(level - 2 + i, 1, #Atlas.parts)
		local id = r:NextInteger(1, #Atlas.parts[tier][3])
		local form = 3 + math.floor(r:NextNumber() ^ 2 * 7) -- Flaming .. Celestial, rarer ones less often
		local price = math.floor(Atlas.parts[tier].roll * Atlas.forms[form][3] * P.MARKET_PRICE_FACTOR + 0.5)
		offers[i] = { tier = tier, id = id, form = form, price = price }
	end
	return offers
end

-- DIO's Tower -----------------------------------------------------------------
P.Tower = {
	TEAM = 4,
	enemyBase = 6, -- floor 1 enemy: four Normal Common Stands ($8/s) clear it reliably
	growth = 1.35,
	floorTime = 1.6,
	rewardSecs = 15,
	swing = 0.15, -- team power rolls within +/-15% each floor
}

function P.enemyPower(floor: number): number
	return P.Tower.enemyBase * P.Tower.growth ^ (floor - 1)
end

function P.floorReward(floor: number, income: number): number
	return math.max(25 * floor, math.floor(income * P.Tower.rewardSecs * (1 + 0.1 * floor)))
end

-- Server events ---------------------------------------------------------------
P.Events = {
	first = 5 * 60, -- first ZA WARUDO after the server starts
	interval = 20 * 60,
	window = 90, -- seconds of stopped time
	cash = 2, -- crate sale multiplier while time is stopped
	cinematic = 4.5,
}

-- Weather Report's rain: a server-wide luck boost on its own clock, separate from ZA WARUDO.
P.Weather = {
	first = 10 * 60, -- first rain after the server starts
	interval = 30 * 60, -- from one rain's start to the next
	duration = 10 * 60,
	luck = 0.5, -- added to the luck multiplier while it rains
	name = "Weather Report's Rain",
}
-- Countdown target for the hub board (UTC).
P.UPDATE_NAME = "Christmas Crusaders Update"
P.UPDATE_AT = DateTime.fromUniversalTime(2026, 12, 25, 17, 0, 0).UnixTimestamp

function P.formatCash(amount: number): string
	if amount >= 1e12 then
		return string.format("$%.2fT", amount / 1e12)
	elseif amount >= 1e9 then
		return string.format("$%.2fB", amount / 1e9)
	elseif amount >= 1e6 then
		return string.format("$%.2fM", amount / 1e6)
	elseif amount >= 1e4 then
		return string.format("$%.1fK", amount / 1e3)
	end
	return "$" .. tostring(math.floor(amount))
end

return P
