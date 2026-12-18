-- Tracks Speedwagon's guided chapter for one farm session. The server owns all
-- progress and pays every reward; the client only reads the published attributes.
local RS = game:GetService("ReplicatedStorage")
local Quests = require(RS.Shared.Quests)

local QuestService = {}

-- Stat steps read the farm, but never count what the Studio preview granted
-- (slot.preview / unit.preview); the preview also leaves s.level at the real unlock.
local function statValue(s, stat: string): number
	if stat == "Slots" then
		local n = 0
		for _, slot in s.slots do
			if slot.bought and not slot.preview then n += 1 end
		end
		return n
	elseif stat == "Stands" then
		local n = 0
		for _, unit in s.owned do
			if not unit.preview then n += 1 end
		end
		return n
	elseif stat == "Tier" then
		return s.level or 1
	end
	return 0
end

local function publish(s)
	local q = s.quest
	s.owner:SetAttribute("QuestRule", q.rule)
	for i = 1, Quests.MAX_STEPS do
		s.owner:SetAttribute("QuestP" .. i, q.p[i] or 0)
	end
	s.owner:SetAttribute("QuestAuto", q.auto)
end

-- Re-reads stat steps, pays every finished Rule and moves to the next one.
local function advance(s)
	local q = s.quest
	if not q then return end
	while true do
		local rule = Quests.Rules[q.rule]
		if not rule then break end
		local finished = true
		for i, step in rule.steps do
			if step.stat then
				q.p[i] = math.min(step.goal, statValue(s, step.stat))
			end
			if (q.p[i] or 0) < step.goal then finished = false end
		end
		if not finished then break end
		s.cash.Value += rule.reward
		local index = q.rule
		q.rule += 1
		q.p = {}
		if q.rule > #Quests.Rules then q.auto = true end
		local finale = q.auto
		task.delay(1.2, function()
			if not s.closed and s.tellQuest then
				s.tellQuest(s, string.format("RULE %d COMPLETE: %s  •  +$%d", index, rule.title, rule.reward))
				if finale and index == #Quests.Rules then
					task.wait(3.4)
					if not s.closed then s.tellQuest(s, "CHAPTER COMPLETE! " .. Quests.FINALE) end
				end
			end
		end)
	end
	publish(s)
end

-- saved: a validated table from PlayerData.unpack, or nil for a new player.
function QuestService.attach(s, saved, tell)
	local q = { rule = 1, p = {}, auto = false }
	if type(saved) == "table" then
		q.rule = saved.rule
		q.auto = saved.auto
		for i = 1, Quests.MAX_STEPS do
			q.p[i] = saved.p[i] or 0
		end
	end
	s.quest = q
	s.tellQuest = tell
	advance(s)
end

-- Counts an event toward the current Rule's matching steps.
function QuestService.progress(s, event: string, amount: number?)
	local q = s.quest
	local rule = q and Quests.Rules[q.rule]
	if rule then
		for i, step in rule.steps do
			if step.event == event then
				q.p[i] = math.min(step.goal, (q.p[i] or 0) + (amount or 1))
			end
		end
	end
	advance(s)
end

-- Call after a stat changes (slot bought, tier unlocked).
function QuestService.refresh(s)
	advance(s)
end

function QuestService.autoPlace(s): boolean
	return s.quest ~= nil and s.quest.auto == true
end

function QuestService.pack(s)
	local q = s.quest
	if not q then return nil end
	-- Objectives can finish out of order. Keep a dense array through serialization.
	local progress = table.create(Quests.MAX_STEPS, 0)
	for i = 1, Quests.MAX_STEPS do
		progress[i] = q.p[i] or 0
	end
	return { rule = q.rule, p = progress, auto = q.auto }
end

-- DataStore value -> validated table (or nil).
function QuestService.unpack(raw)
	if type(raw) ~= "table" then return nil end
	local rule = tonumber(raw.rule)
	if not rule or rule ~= rule then return nil end
	local out = { rule = math.clamp(math.floor(rule), 1, #Quests.Rules + 1), p = {}, auto = raw.auto == true }
	local current = Quests.Rules[out.rule]
	for i = 1, Quests.MAX_STEPS do
		local v = type(raw.p) == "table" and tonumber(raw.p[i] or raw.p[tostring(i)]) or 0
		if not v or v ~= v or v < 0 then v = 0 end
		local goal = current and current.steps[i] and current.steps[i].goal or 0
		out.p[i] = math.min(math.floor(v), goal)
	end
	if out.rule > #Quests.Rules then out.auto = true end
	return out
end

return QuestService
