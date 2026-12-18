-- Shared configuration for player upgrades and session playtime rewards.
local Upgrades = {}

export type Track = {
	id: string,
	name: string,
	desc: string,
	icon: string,
	color: string,
	maxLevel: number,
	baseCost: number,
	growth: number,
}

Upgrades.Tracks = {
	{
		id = "Luck",
		name = "Stand Luck",
		desc = "+0.10x Mutation Luck per Lv",
		icon = "rbxassetid://115410948249385",
		color = "77EA60",
		maxLevel = 20,
		baseCost = 500,
		growth = 2.1,
	},
	{
		id = "Cash",
		name = "Hamon Efficiency",
		desc = "+10% Crate Sell Cash per Lv",
		icon = "rbxassetid://84697600263846",
		color = "F1C40F",
		maxLevel = 25,
		baseCost = 300,
		growth = 1.95,
	},
	{
		id = "RollSpeed",
		name = "Arrow Speed",
		desc = "-6% Roll Cooldown per Lv",
		icon = "rbxassetid://124300905660565",
		color = "00E5FF",
		maxLevel = 12,
		baseCost = 400,
		growth = 2.0,
	},
	{
		id = "WalkSpeed",
		name = "Stand Dash",
		desc = "+2 Walk Speed per Lv",
		icon = "rbxassetid://91519647625054",
		color = "FF7428",
		maxLevel = 15,
		baseCost = 250,
		growth = 1.8,
	},
	{
		id = "PolishSpeed",
		name = "Hamon Polish",
		desc = "-6% Polish Time per Lv",
		icon = "rbxassetid://112684829478873",
		color = "D682FF",
		maxLevel = 10,
		baseCost = 350,
		growth = 1.95,
	},
}

Upgrades.ById = {} :: { [string]: Track }
for _, track in Upgrades.Tracks do
	Upgrades.ById[track.id] = track
end

function Upgrades.cost(id: string, level: number): number?
	local track = Upgrades.ById[id]
	if not track or level >= track.maxLevel then
		return nil
	end
	local raw = track.baseCost * (track.growth ^ level)
	if raw >= 10000 then
		return math.round(raw / 500) * 500
	elseif raw >= 1000 then
		return math.round(raw / 50) * 50
	end
	return math.round(raw / 10) * 10
end

function Upgrades.luckMultiplier(level: number): number
	return 1 + math.max(0, level) * 0.10
end

function Upgrades.cashMultiplier(level: number): number
	return 1 + math.max(0, level) * 0.10
end

function Upgrades.rollMultiplier(level: number): number
	return math.max(0.28, 1 - math.max(0, level) * 0.06)
end

function Upgrades.walkSpeed(level: number): number
	return 16 + math.max(0, level) * 2
end

function Upgrades.polishMultiplier(level: number): number
	return math.max(0.35, 1 - math.max(0, level) * 0.06)
end

function Upgrades.formatCash(amount: number): string
	if amount >= 1e12 then
		return string.format("$%.2fT", amount / 1e12)
	elseif amount >= 1e9 then
		return string.format("$%.2fB", amount / 1e9)
	elseif amount >= 1e6 then
		return string.format("$%.2fM", amount / 1e6)
	elseif amount >= 1e3 then
		return string.format("$%.1fK", amount / 1e3)
	end
	return "$" .. tostring(math.floor(amount))
end

function Upgrades.formatTime(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	local rem = s % 60
	if h > 0 then
		return string.format("%dh %02dm", h, m)
	elseif m > 0 then
		return string.format("%dm %02ds", m, rem)
	end
	return string.format("%ds", rem)
end

Upgrades.Rewards = {
	{ id = 1, time = 30, title = "$250", kind = "Cash", amount = 250, icon = "rbxassetid://84697600263846", color = "F1C40F" },
	{ id = 2, time = 120, title = "$600", kind = "Cash", amount = 600, icon = "rbxassetid://84697600263846", color = "F1C40F" },
	{ id = 3, time = 300, title = "+0.5x Luck (5m)", kind = "LuckBoost", amount = 0.5, duration = 300, icon = "rbxassetid://115410948249385", color = "77EA60" },
	{ id = 4, time = 600, title = "$1.5K", kind = "Cash", amount = 1500, icon = "rbxassetid://84697600263846", color = "F1C40F" },
	{ id = 5, time = 900, title = "+0.5x Cash (5m)", kind = "CashBoost", amount = 0.5, duration = 300, icon = "rbxassetid://84697600263846", color = "FFBF39" },
	{ id = 6, time = 1320, title = "$4.0K", kind = "Cash", amount = 4000, icon = "rbxassetid://84697600263846", color = "F1C40F" },
	{ id = 7, time = 1800, title = "+1.0x Luck (6m)", kind = "LuckBoost", amount = 1.0, duration = 360, icon = "rbxassetid://115410948249385", color = "48D6EC" },
	{ id = 8, time = 2400, title = "$10K", kind = "Cash", amount = 10000, icon = "rbxassetid://84697600263846", color = "F1C40F" },
	{ id = 9, time = 3000, title = "+1.0x Cash (8m)", kind = "CashBoost", amount = 1.0, duration = 480, icon = "rbxassetid://84697600263846", color = "FF7428" },
	{ id = 10, time = 3900, title = "$25K", kind = "Cash", amount = 25000, icon = "rbxassetid://84697600263846", color = "F1C40F" },
	{ id = 11, time = 4800, title = "+1.5x Luck (10m)", kind = "LuckBoost", amount = 1.5, duration = 600, icon = "rbxassetid://115410948249385", color = "D682FF" },
	{ id = 12, time = 5700, title = "Requiem Gift", kind = "Requiem", amount = 100000, luck = 1.5, cash = 1.5, duration = 900, icon = "rbxassetid://112684829478873", color = "FF407C" },
}

return Upgrades
