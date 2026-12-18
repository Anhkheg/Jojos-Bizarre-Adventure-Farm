-- Integer tickets are the only probability inputs, shared by every Stand.
local Mutation = {}
Mutation.forms = {
	{"Normal", "CCD1E4", 1, weight=600000, effect="base", description="Original palette and signature aura."},
	{"Electric", "289CFF", 1.2, weight=150000, effect="bolt", description="Blue lightning jumps between armor plates."},
	{"Flaming", "FF7428", 1.45, weight=100000, effect="fire", description="Orange flames scatter rising embers."},
	{"Frozen", "8AECFF", 1.8, weight=60000, effect="ice", description="Frosted armor sheds a veil of icy mist."},
	{"Shadow", "564172", 2.4, weight=40000, effect="dark", description="Black smoke curls around a darkened body."},
	{"Golden", "FFC321", 3.3, weight=25000, effect="gold", description="Polished gold with a sparkling wake."},
	{"Corrupted", "CC43FF", 4.8, weight=14000, effect="glitch", description="Glitching fragments of black and violet energy."},
	{"Eclipse", "FFA727", 7, weight=7500, effect="eclipse", description="A black sun encircled by gold."},
	{"Celestial", "72AFFF", 11, weight=2500, effect="stars", description="Star charts glitter across cosmic armor."},
	{"Void", "7029CE", 18, weight=900, effect="hole", description="Miniature black holes draw light inward."},
	{"Singularity", "935CFF", 28, weight=100, effect="singular", description="Light curves toward a collapsing black hole."},
}

local total, weighted = 0, 0
local seen = {}
for rank, form in Mutation.forms do
	assert(not seen[form[1]] and form.weight > 0 and form.weight % 1 == 0 and form[3] > 0)
	seen[form[1]] = true
	local prev = Mutation.forms[rank-1]
	assert(not prev or (prev.weight > form.weight and prev[3] < form[3]))
	total += form.weight
	weighted += form.weight * form[3]
	form.upper = total
	form.rank = rank - 1
	-- Presentation category used by existing inventory highlights and chimes only.
	form.tier = ({"Normal","Uncommon","Uncommon","Rare","Rare","Epic","Legendary","Legendary","Mythical","Divine","Transcendent"})[rank]
end
assert(#Mutation.forms == 11 and total == 1000000 and Mutation.forms[1][1] == "Normal", "Invalid mutation distribution")
Mutation.total = total
Mutation.mean = weighted / total
for _, form in Mutation.forms do
	form.p = form.weight / total
	form.chance = 100 * form.p
	form.expected = 1 / form.p
	table.freeze(form)
end
table.freeze(Mutation.forms)

Mutation.TOTAL_WEIGHT = 1000000 -- required ticket pool; one ticket = 0.0001%
Mutation.normal = Mutation.forms[1]
Mutation.rarest = Mutation.forms[#Mutation.forms]
Mutation.anyMutation = (total - Mutation.forms[1].weight) / total

-- Average cash spent rolling at one tier before the first hit of a mutation: roll cost / p.
function Mutation.expectedSpend(index, rollCost)
	return rollCost * Mutation.forms[index].expected
end

-- Pearson chi-square of an observed count table against the configured weights.
function Mutation.chiSquare(counts, n)
	local sum = 0
	for i, form in Mutation.forms do
		local e = n * form.p
		sum += (counts[i] - e)^2 / e
	end
	return sum, #Mutation.forms - 1
end

function Mutation.pick(ticket)
	assert(ticket >= 1 and ticket <= total and ticket % 1 == 0)
	for i, form in Mutation.forms do
		if ticket <= form.upper then return i end
	end
	error("Unmapped ticket")
end

function Mutation.roll(rng, luckMult: number?)
	local best = Mutation.pick(rng:NextInteger(1, total))
	local mult = luckMult or 1
	if mult > 1 then
		local extra = math.floor(mult - 1)
		if rng:NextNumber() < ((mult - 1) - extra) then
			extra += 1
		end
		for _ = 1, extra do
			local candidate = Mutation.pick(rng:NextInteger(1, total))
			if candidate > best then
				best = candidate
			end
		end
	end
	return best
end

function Mutation.atLeastOne(index, rolls)
	return 1 - (1 - Mutation.forms[index].p)^rolls
end

return table.freeze(Mutation)