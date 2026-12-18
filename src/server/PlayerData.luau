-- Saves each player's farm in one DataStore key guarded by a session lock.
-- Stands are stored by StandId (S001..S060) + mutation index, so the save
-- survives roster reordering. Nothing here changes prices, odds or income.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Atlas = require(game:GetService("ReplicatedStorage").Shared.Atlas)
local QuestService = require(script.Parent.QuestService)
local ProgressionService = require(script.Parent.ProgressionService)
local Progression = require(game:GetService("ReplicatedStorage").Shared.Progression)

local PlayerData = {}
PlayerData.VERSION = 1
PlayerData.AUTOSAVE = 60 -- seconds between autosaves
PlayerData.OFFLINE_CAP = 2 * 3600 -- offline earnings stop accruing after 2 hours away
local LOCK_EXPIRY = 180 -- a crashed server's lock lapses after this many seconds

local jobId = if game.JobId ~= "" then game.JobId else "studio-" .. HttpService:GenerateGUID(false)
local store
do
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore("JJBAF_PlayerData_v1")
	end)
	if not ok then warn("[PlayerData] DataStore unavailable: " .. tostring(err)) end
end

local bySid = {}
for family, tier in Atlas.parts do
	for id, row in tier[3] do
		bySid[row.sid] = {family, id}
	end
end

local pending = 0

-- Studio preview grants all 660 variants; that state must never reach a real save.
function PlayerData.enabled(): boolean
	if not store then return false end
	if RunService:IsStudio() and Atlas.previewInStudio then return false end
	return true
end

local function keyFor(userId: number): string
	return "u_" .. userId
end

-- Returns the stored record (or a fresh one) once this server holds the lock.
-- Returns nil, reason when saving must stay off for this session.
function PlayerData.load(player: Player)
	if not PlayerData.enabled() then return nil, "disabled" end
	for attempt = 1, 5 do
		local busy = false
		local ok, result = pcall(function()
			return store:UpdateAsync(keyFor(player.UserId), function(old)
				old = if type(old) == "table" then old else {v = PlayerData.VERSION, fresh = true}
				local lock = old.lock
				if type(lock) == "table" and lock.job ~= jobId and os.time() - (tonumber(lock.t) or 0) < LOCK_EXPIRY then
					busy = true
					return nil
				end
				old.lock = {job = jobId, t = os.time()}
				return old
			end)
		end)
		if ok and not busy and result then return result end
		if not ok then warn("[PlayerData] load attempt " .. attempt .. " failed: " .. tostring(result)) end
		if player.Parent ~= Players then return nil, "left" end
		task.wait(if busy then 6 else attempt * 2)
	end
	return nil, "unavailable"
end

-- Writes a packed record. release=true drops the lock (player left / server closing).
function PlayerData.save(userId: number, record, release: boolean?): boolean
	if not PlayerData.enabled() then return false end
	pending += 1
	local saved = false
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			store:UpdateAsync(keyFor(userId), function(old)
				-- Another server took over after our lock expired: never overwrite it.
				if type(old) == "table" and type(old.lock) == "table" and old.lock.job ~= jobId then return nil end
				local out = table.clone(record)
				out.v = PlayerData.VERSION
				out.lock = if release then nil else {job = jobId, t = os.time()}
				return out
			end)
		end)
		if ok then saved = true break end
		warn("[PlayerData] save attempt " .. attempt .. " failed: " .. tostring(err))
		task.wait(attempt)
	end
	pending -= 1
	return saved
end

-- Drops the lock without writing a farm (player left before loading finished).
function PlayerData.release(userId: number)
	if not PlayerData.enabled() then return end
	pcall(function()
		store:UpdateAsync(keyFor(userId), function(old)
			if type(old) ~= "table" or type(old.lock) ~= "table" or old.lock.job ~= jobId then return nil end
			old.lock = nil
			return old
		end)
	end)
end

-- Session -> plain DataStore record.
function PlayerData.pack(s)
	local owned = {}
	for _, unit in s.owned do
		table.insert(owned, {Atlas.sid(unit.family, unit.id), unit.form, unit.slotIndex or 0, unit.level or 1, unit.grade or 1, unit.trait or 0})
	end
	local slots = {}
	for i, slot in s.slots do
		slots[i] = slot.bought == true
	end
	local found = {}
	for name in s.book:GetAttributes() do
		local f, i, m = string.match(name, "^S(%d+)_(%d+)_(%d+)$")
		local family, id = tonumber(f), tonumber(i)
		local tier = family and Atlas.parts[family]
		if tier and tier[3][id] then
			table.insert(found, Atlas.sid(family, id) .. "_" .. m)
		end
	end
	local rate = 0
	for _, slot in s.slots do
		local u = slot.unit
		if u then rate += Progression.unitRate(u.family, u.form, u.level, u.grade, u.trait) end
	end
	return {
		cash = s.cash.Value,
		level = s.level,
		tier = s.tier,
		slots = slots,
		owned = owned,
		found = found,
		bank = math.floor(s.bank),
		raw = s.raw or 0,
		polished = s.polished or 0,
		held = s.held and {Atlas.sid(s.held.family, s.held.id), s.held.form} or nil,
		upgrades = s.upgrades or {},
		quest = QuestService.pack(s),
		prog = ProgressionService.pack(s),
		rate = rate,
		seen = os.time(),
	}
end

local function count(n, default)
	n = tonumber(n)
	if not n or n ~= n or n < 0 then return default end
	return math.floor(n)
end

local function unit(sid, form)
	local at = type(sid) == "string" and bySid[sid]
	form = tonumber(form)
	if not at or not form or not Atlas.forms[form] then return nil end
	return {family = at[1], id = at[2], form = form}
end

-- DataStore record -> validated plain table. Unknown Stands or mutations are dropped.
function PlayerData.unpack(record)
	local tiers = #Atlas.parts
	local level = math.clamp(count(record.level, 1), 1, tiers)
	local out = {
		fresh = record.fresh == true or record.cash == nil,
		cash = count(record.cash, Atlas.starter),
		level = level,
		tier = math.clamp(count(record.tier, 1), 1, level),
		slots = {},
		owned = {},
		found = {},
		bank = count(record.bank, 0),
		raw = count(record.raw, 0),
		polished = count(record.polished, 0),
		upgrades = {},
		quest = QuestService.unpack(record.quest),
		prog = record.prog, -- validated by ProgressionService.attach
		seen = tonumber(record.seen),
	}
	if type(record.upgrades) == "table" then
		for k, v in record.upgrades do
			if type(k) == "string" then
				out.upgrades[k] = math.clamp(count(v, 0), 0, 50)
			end
		end
	end
	if type(record.slots) == "table" then
		for i = 1, #Atlas.slotPrices do
			out.slots[i] = record.slots[i] == true
		end
	end
	if type(record.owned) == "table" then
		for _, row in record.owned do
			local u = type(row) == "table" and unit(row[1], row[2])
			if u then
				u.slot = count(row[3], 0)
				u.level = math.clamp(count(row[4], 1), 1, Progression.MAX_LEVEL)
				u.grade = math.clamp(count(row[5], 1), 1, #Progression.Grades)
				u.trait = math.clamp(count(row[6], 0), 0, #Progression.Traits)
				table.insert(out.owned, u)
			end
		end
	end
	if type(record.found) == "table" then
		for _, token in record.found do
			local sid, m = string.match(tostring(token), "^(S%d+)_(%d+)$")
			local u = unit(sid, m)
			if u then table.insert(out.found, u) end
		end
	end
	if type(record.held) == "table" then
		out.held = unit(record.held[1], record.held[2])
	end
	return out
end

-- Offline cash = income of the Stands that were on slots at save time, capped at OFFLINE_CAP.
function PlayerData.offlineEarnings(rate: number, seen: number?): (number, number)
	if not seen or rate <= 0 then return 0, 0 end
	local away = math.clamp(os.time() - seen, 0, PlayerData.OFFLINE_CAP)
	return math.floor(rate * away), away
end

function PlayerData.waitForPending(limit: number)
	local deadline = os.clock() + limit
	while pending > 0 and os.clock() < deadline do
		task.wait(0.25)
	end
end

return PlayerData
