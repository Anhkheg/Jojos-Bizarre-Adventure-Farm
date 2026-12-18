local Mutation = require(script.Parent:WaitForChild("Mutations"))
local Atlas = {}
Atlas.period = 10
Atlas.starter = 500
Atlas.previewInStudio = true -- Studio playtests discover every Stand and mutation and unlock every tier.
Atlas.polishPercent = 30
Atlas.polishTime = 1.6
Atlas.crateHeightLimit = 2048 -- Maximum Size.Y of each continuous wall.
Atlas.slotPrices = {50,100,150,200,300,400,500,650,800,1000}
Atlas.forms = Mutation.forms
Atlas.mutation = Mutation
-- Each row: name, partner, description, sid. Names, StandIds and tiers come from the
-- JC Studio Stand Collection V3 pack (StandId / DisplayName / StandTier on each model in StandModels).
-- Each tier: palette, roster, required count, income/s and costs.
Atlas.parts = {
	{"Common", "48D6EC", {
		{"Hermit Violet", "Henry", "Divination • Thorny vines channel energy and reveal distant scenes.", sid="S006"},
		{"Six Pistols", "Tom", "Swarm • Six numbered gold companions redirect shots in flight.", sid="S016"},
		{"Aero Ace", "Will", "Reconnaissance • A propeller fighter tracks motion from above.", sid="S017"},
		{"Matte Request", "Mina Tide", "Small winged creature with a long neck that keeps its secrets close.", sid="S030"},
		{"The Jester", "Peter", "Sand construct on four wheels with a feathered crest.", sid="S031"},
		{"Reverb ACT 1", "Ian", "Small green larval creature with a long segmented tail.", sid="S037"},
		{"Reaper Swarm", "Mary", "Colony of tiny yellow beetle-like collectors.", sid="S040"},
		{"Rogue Company", "Kyle", "Miniature squad of scouts riding a tracked vehicle.", sid="S041"},
		{"Foam Fighters", "Nina", "Green plankton colony humanoid with raised cells and bubbles.", sid="S052"},
		{"Fang ACT 1", "Paul", "Tiny pink floating creature with long ears and star motifs.", sid="S055"},
	}, count=10, base=2, unlock=0, roll=40},
	{"Uncommon", "77EA60", {
		{"Hierarch Emerald", "Sam", "Long-range control • Emerald lattice threads restrain targets.", sid="S003"},
		{"Sorcerer's Red", "Leo", "Flame manipulation • A feathered mantle feeds sweeping firestorms.", sid="S004"},
		{"Heaven's Gate", "Eli", "Information control • Sealed pages reveal and rewrite memories.", sid="S010"},
		{"Sticky Knuckles", "Lucas", "Zippers • Blue seams open passages through solid surfaces.", sid="S015"},
		{"Paisley Plaza", "Aya Volt", "Navigation • Paisley patterns chart the route through any city.", sid="S027"},
		{"The Hustler", "Kai Fuse", "Wearable overlay that clings to its user like a second skin.", sid="S029"},
		{"Anubian Blade", "Adam", "Bound sword that learns every blow it blocks.", sid="S033"},
		{"Horus Frost", "Grace", "Winged ice creature with taloned legs.", sid="S034"},
		{"Hanging Man", "Clark", "Bandaged humanoid that travels through reflections.", sid="S036"},
		{"Reverb ACT 2", "Ruby", "Small armored creature with a detachable pointed tail.", sid="S038"},
		{"Highway Nova", "Josh", "Lean humanoid with raised lattice lines and footprint emblems.", sid="S042"},
		{"Moody Indigo", "Miles", "Sleek replay humanoid with a 00:45 forehead timer.", sid="S045"},
		{"Spice Lady", "Lily", "Pink humanoid with cross emblems, cuffs and lacing.", sid="S046"},
		{"Blown Kiss", "Ella", "Gold and magenta humanoid with lip and sticker markings.", sid="S050"},
		{"King of Nothing", "Dean", "Puzzle-piece tracker with three floating pieces.", sid="S060"},
	}, count=15, base=6, unlock=600, roll=150},
	{"Rare", "478DFF", {
		{"Silver Cavalier", "Finn", "Speed • Silver trails follow a flurry of precise thrusts.", sid="S005"},
		{"The Palm", "Owen", "Space erasure • One sweep of the open glove closes any gap.", sid="S009"},
		{"Reverb ACT 3", "Jim", "Resonance • Sound waves pin targets with heavy echoes.", sid="S011"},
		{"White Hot Pepper", "Noah", "Conduction • Arcs of current race through power lines.", sid="S012"},
		{"Violet Haze", "Luke", "Virus • A violet haze spreads from shattered capsules.", sid="S018"},
		{"Stone Unbound", "Alice", "Unspools into threads to bind and sense movement.", sid="S019"},
		{"Death Fourteen", "Louis", "Hooded dream reaper with a staff and pleated cape.", sid="S035"},
		{"Sheer Heart Strike", "Seth", "Tracked miniature tank with a spinning beacon.", sid="S039"},
		{"Ivory Album", "Mike", "Pale ice armor with a rounded helmet that glides on skate runners.", sid="S047"},
		{"Metallic Choir", "Jake", "Choir of six iron figures with hollow mouths.", sid="S048"},
		{"Deep Diver", "Nate", "Muscular humanoid with a diver helmet and twin air reservoirs.", sid="S051"},
		{"Green Grass of Haven", "Logan", "Small green creature with a sprouting head.", sid="S053"},
		{"Under Realm", "Tim", "Angular humanoid with seam stitches, horns and shoulder spirals.", sid="S054"},
		{"Fang ACT 2", "Jess", "Bulbous mechanical head, star helmet and turning forearms.", sid="S056"},
	}, count=14, base=18, unlock=6500, roll=600},
	{"Epic", "D682FF", {
		{"Wild Diamond", "Ben", "Restoration • Shards reassemble broken objects on contact.", sid="S007"},
		{"Killer Empress", "Alex", "Detonation • Sparks mark objects that erupt on command.", sid="S008"},
		{"Golden Essence", "Oliver", "Life creation • Golden sparks turn objects into living creatures.", sid="S013"},
		{"Weather Forecast", "Ryan", "Clouds gather to shape storms and atmospheric pressure.", sid="S020"},
		{"White Serpent", "Matt", "Floating discs carry stolen memories and powers.", sid="S021"},
		{"Soft & Slick", "Jay", "Translucent bubbles carry properties away from their source.", sid="S025"},
		{"Ivory Void", "Emma", "Hooded humanoid whose mouth swallows everything it passes.", sid="S032"},
		{"Savage Monsters", "Kate", "Raptor transformation with a biting jaw and long tail.", sid="S059"},
	}, count=8, base=50, unlock=48000, roll=3000},
	{"Legendary", "FFBF39", {
		{"Star Palladium", "Steve", "Close-range power • Rapid, precise barrages in a violet impact aura.", sid="S001"},
		{"The Realm", "Max", "Time stop • Golden light flickers as time stands still.", sid="S002"},
		{"Crimson Monarch", "Jack", "Time erasure • A second face sees ahead through crimson afterimages.", sid="S014"},
		{"Crescent Moon", "Chris", "A tilted gravity field turns the landscape inside out.", sid="S022"},
		{"November Storm", "Bo Flint", "Four-legged storm canopy that brings a steady rain.", sid="S028"},
		{"Fang ACT 3", "May", "Elongated mechanical creature with articulated limbs and vanes.", sid="S057"},
	}, count=6, base=130, unlock=540000, roll=18000},
	{"Mythic", "FF407C", {
		{"Dirty Deals Done Cheap", "Andy", "Stitched seams open passages between parallel worlds.", sid="S024"},
		{"Cavalier Requiem", "Zack", "Dark silhouette with a broad hat, folded cape and pointed boots.", sid="S044"},
		{"Sphere Breaker", "Harry", "Green orb core wrapped in two floating rings.", sid="S058"},
	}, count=3, base=320, unlock=4200000, roll=90000},
	{"Transcendent", "77F7EF", {
		{"Fang ACT 4", "Rose", "Golden horseshoes trace the path of an infinite spin.", sid="S023"},
		{"Wonder of You", "Dan", "An ominous shadow brings calamity to anyone in pursuit.", sid="S026"},
		{"Golden Essence Requiem", "Anna", "Gold organic armor with ladybug shells and arrow inlays.", sid="S043"},
		{"Forged in Heaven", "Ava", "Winged horse body, rider torso and a ticking chest clock.", sid="S049"},
	}, count=4, base=800, unlock=18000000, roll=400000},
}

local seen, seenId, count = {}, {}, 0
Atlas.maxGroup = 0
for i, group in Atlas.parts do
	local prev = Atlas.parts[i-1]
	assert(#group[3] == group.count and group.roll > 0 and group.base > 0)
	assert(group.unlock % 1 == 0 and group.roll % 1 == 0)
	assert(if prev then group.unlock > prev.unlock and group.base > prev.base and group.roll > prev.roll else group.unlock == 0)
	Atlas.maxGroup = math.max(Atlas.maxGroup, #group[3])
	for _, stand in group[3] do
		assert(not seen[stand[1]], "Duplicate Stand: "..stand[1])
		assert(stand.sid and not seenId[stand.sid], "Missing or duplicate StandId: "..stand[1])
		seen[stand[1]] = true
		seenId[stand.sid] = true
		count += 1
		table.freeze(stand)
	end
	table.freeze(group[3])
	table.freeze(group)
end
assert(count == 60 and #Atlas.parts == 7, "Invalid tier roster")
table.freeze(Atlas.parts)
Atlas.count = count
Atlas.variants = count * #Atlas.forms
Atlas.price = Atlas.parts[1].roll

function Atlas.key(family, id)
	return Atlas.parts[family][3][id][1]
end

function Atlas.sid(family, id)
	return Atlas.parts[family][3][id].sid
end

function Atlas.token(family, id, form)
	return string.format("S%d_%d_%d",family,id,form)
end

function Atlas.rate(family, form)
	local cents = math.round(Atlas.parts[family].base * Atlas.forms[form][3] * 100)
	return cents / 100
end

function Atlas.slotCost(i)
	return Atlas.slotPrices[i]
end

-- Figures from the design sheet ("Important System Statistics"). Used only to cross-check
-- the values derived from the configuration above; nothing in the game reads them.
Atlas.published = {
	stands = 60, tiers = 7, mutations = 10, variants = 11, combos = 660,
	anyMutation = 0.40, normal = 0.60, mean = 1.3777, rarest = "Singularity", maxIncome = 22400,
}

-- Every rule of the probability/economy spec, evaluated from live config. Returns {label, ok, detail}.
function Atlas.validate()
	local M, forms, tiers, pub = Atlas.mutation, Atlas.forms, Atlas.parts, Atlas.published
	local checks = {}
	local function check(label, ok, detail) table.insert(checks, {label, ok == true, detail}) end
	local weightSum, contiguous, lower = 0, true, 1
	for _, form in forms do
		weightSum += form.weight
		contiguous = contiguous and form.upper - form.weight + 1 == lower
		lower = form.upper + 1
	end
	check("Weights total 1,000,000", weightSum == M.TOTAL_WEIGHT and M.total == M.TOTAL_WEIGHT, string.format("%d tickets", weightSum))
	check("Probabilities total 100%", weightSum == M.TOTAL_WEIGHT, string.format("%.4f%% (integer-exact)", 100 * weightSum / M.TOTAL_WEIGHT))
	check("One outcome per roll, no stacking", contiguous and lower == M.TOTAL_WEIGHT + 1, "tickets 1–"..(lower - 1).." map to exactly one variant")
	check("Normal + 10 mutations", #forms == pub.variants and forms[1][1] == "Normal" and #forms - 1 == pub.mutations, (#forms - 1).." mutations + Normal")
	local ranked = true
	for j = 2, #forms do ranked = ranked and forms[j].weight < forms[j-1].weight and forms[j][3] > forms[j-1][3] end
	check("Rarer mutation, higher multiplier", ranked, "strictly ordered by rank")
	local universal, worst = true, 0
	for i, tier in tiers do
		for j, form in forms do
			local err = math.abs(Atlas.rate(i, j) - tier.base * form[3])
			worst = math.max(worst, err)
			universal = universal and err < 0.005
		end
	end
	check("Income = base × multiplier, all tiers", universal, (#tiers * #forms).." combos, max error $"..string.format("%.4f", worst))
	local rosterOk, stands = true, 0
	for _, tier in tiers do
		rosterOk = rosterOk and #tier[3] == tier.count
		stands += #tier[3]
	end
	check("Roster: 60 Stands in 7 tiers", rosterOk and stands == pub.stands and #tiers == pub.tiers, stands.." Stands / "..#tiers.." tiers")
	local ladder = tiers[1].unlock == 0
	for i = 2, #tiers do
		local a, b = tiers[i-1], tiers[i]
		ladder = ladder and b.base > a.base and b.unlock > a.unlock and b.roll > a.roll
	end
	check("Tier prices & income ascend", ladder, "Common unlock $0, each tier costs and earns more")
	check("Total Stand variants", Atlas.variants == pub.combos, Atlas.variants.." = "..stands.." × "..#forms)
	check("Normal / any mutation", math.abs(forms[1].p - pub.normal) < 1e-12 and math.abs(M.anyMutation - pub.anyMutation) < 1e-12,
		string.format("%.2f%% / %.2f%%", 100 * forms[1].p, 100 * M.anyMutation))
	check("Expected income multiplier", math.abs(M.mean - pub.mean) < 5e-5, string.format("%.4f× (+%.2f%%)", M.mean, 100 * (M.mean - 1)))
	check("Rarest mutation", M.rarest[1] == pub.rarest, M.rarest[1]..string.format(" • 1 in %s", tostring(math.round(M.rarest.expected))))
	local maxIncome = Atlas.rate(#tiers, #forms)
	check("Max individual income", maxIncome == pub.maxIncome, string.format("$%s/s", tostring(maxIncome)))
	return checks
end

return table.freeze(Atlas)
