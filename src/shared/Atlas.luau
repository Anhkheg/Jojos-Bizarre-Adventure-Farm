local Mutation = require(script.Parent:WaitForChild("Mutations"))
local Atlas = {}
Atlas.period = 10
Atlas.starter = 500
Atlas.previewInStudio = true -- Studio only grants the Normal roster for preview.
Atlas.polishPercent = 30
Atlas.polishTime = 1.6
Atlas.crateHeightLimit = 2048 -- Maximum Size.Y of each continuous wall.
Atlas.slotPrices = {50,100,150,200,300,400,500,650,800,1000}
Atlas.forms = Mutation.forms
Atlas.mutation = Mutation
-- Each row: name, palette, roster, required count, income/s and costs.
Atlas.parts = {
	{"Common", "48D6EC", {
		{"Hermit Purple", "Henry", "Divination • Thorny vines channel energy and reveal distant scenes."},
		{"Echoes ACT 1", "Ian", "Small green larval creature with a long segmented tail."},
		{"Harvest", "Mary", "Colony of tiny yellow beetle-like collectors."},
		{"Bad Company", "Kyle", "Miniature military-style colony; infantry and tracked vehicle props."},
		{"Moody Blues", "Miles", "Sleek purple replay humanoid with forehead timer."},
		{"Tusk ACT 1", "Paul", "Tiny pink floating creature with elongated ears and star motifs."},
		{"King Nothing", "Dean", "Puzzle-piece scent-tracking humanoid with pointed head."},
		{"Midnight Radio", "Aya Volt", "Picks up distant signals through its twin antennas."},
		{"Arcade Ghost", "Kai Fuse", "Leaves a flickering afterimage to distract opponents."},
		{"Sea Glass", "Mina Tide", "Refracts light into a shimmering coastal mirage."},
	}, count=10, base=2, unlock=0, roll=40},
	{"Uncommon", "77EA60", {
		{"STRONG PISTOLS", "Tom", "Swarm • Six numbered gold companions redirect shots in flight."},
		{"Aerosmith", "Will", "Reconnaissance • A blue radar field tracks motion from above."},
		{"The Fool", "Peter", "Sand construct, canine vehicle silhouette, wheels and feather crest."},
		{"Anubis", "Adam", "Bound sword with jackal spirit display."},
		{"Horus", "Grace", "Skeletal pterosaur-headed ice creature with multiple taloned limbs."},
		{"Echoes ACT 2", "Ruby", "Small armored creature with a detachable pointed tail."},
		{"Highway Star", "Josh", "Lean purple humanoid with segmented body and footprint effect pieces."},
		{"Spice Girl", "Lily", "Pink humanoid with cross and stud motifs."},
		{"Kiss", "Ella", "Gold and magenta humanoid with lip and sticker-inspired markings."},
		{"Foo Fighters", "Nina", "Green plankton colony humanoid with broad head and organic tendrils."},
		{"Tusk ACT 2", "Jess", "Bulbous mechanical head, tiny lower face, small limbs."},
		{"Dust Devil", "Bo Flint", "Whips loose grit into spiralling gusts."},
		{"Death Thirteen", "Louis", "Floating hooded jester skull and scythe."},
		{"Hanged Man", "Clark", "Bandaged humanoid, reflective metallic details and blade forearm."},
		{"Sheer Heart Attack", "Seth", "Tracked miniature tank with skull-cat face."},
	}, count=15, base=6, unlock=600, roll=150},
	{"Rare", "478DFF", {
		{"Hierophant Green", "Sam", "Long-range control • Emerald threads restrain targets and scatter gems."},
		{"Magician's Red", "Leo", "Flame manipulation • A blazing mantle feeds sweeping firestorms."},
		{"Silver Chariot", "Finn", "Speed • Silver trails follow a flurry of precise thrusts."},
		{"Echoes ACT 3", "Jim", "Resonance • Green sound waves pin targets with heavy echoes."},
		{"Stone Free", "Alice", "Unspools into cyan threads to bind and sense movement."},
		{"White Album", "Mike", "Wearable pale ice armor with rounded helmet, vents, and skates."},
		{"Diver Down", "Nate", "Green muscular humanoid with a diver helmet and D motif."},
		{"Under World", "Tim", "Angular tan humanoid with excavation-inspired markings."},
		{"Scary Monsters", "Kate", "Raptor transformation proxy with long tail and clawed limbs."},
		{"Metallica", "Jake", "Colony of tiny iron creatures with hollow mouths."},
		{"Green Green Grass of Home", "Logan", "Small green creature with leaf-like head protrusions."},
		{"Ball Breaker", "Harry", "Small green sphere-like spinning spirit with segmented shell."},
		{"The Hand", "Owen", "Space erasure • Blue arcs close the gap with a single sweep."},
		{"Red Hot Chili Pepper", "Noah", "Conduction • Yellow arcs flow through power lines at high speed."},
	}, count=14, base=18, unlock=6500, roll=600},
	{"Epic", "D682FF", {
		{"Heaven's Door", "Eli", "Information control • Floating pages reveal and rewrite memories."},
		{"Gold Experience", "Oliver", "Life creation • Golden sparks turn objects into living creatures."},
		{"Sticky Fingers", "Lucas", "Zippers • Blue seams open passages through solid surfaces."},
		{"Purple Haze", "Luke", "Virus • A violet haze spreads from shattered capsules."},
		{"Tusk ACT 3", "May", "Elongated mechanical pink creature with articulated arms."},
		{"Weather Report", "Ryan", "Clouds gather to shape storms and atmospheric pressure."},
		{"Whitesnake", "Matt", "Floating discs carry stolen memories and powers."},
		{"Cream", "Emma", "Dark hulking humanoid with skull-like mask and void mouth."},
	}, count=8, base=50, unlock=48000, roll=3000},
	{"Legendary", "FFBF39", {
		{"Star Platinum", "Steve", "Close-range power • Rapid, precise barrages in a violet impact aura."},
		{"The World", "Max", "Time stop • Golden light flickers as time stands still."},
		{"Crazy Diamond", "Ben", "Restoration • Pink shards reassemble broken objects on contact."},
		{"Killer Queen", "Alex", "Detonation • Violet sparks mark objects that erupt on command."},
		{"King Crimson", "Jack", "Time erasure • A second face sees ahead through crimson afterimages."},
		{"Soft & Wet", "Jay", "Translucent bubbles carry properties away from their source."},
	}, count=6, base=130, unlock=540000, roll=18000},
	{"Mythic", "FF407C", {
		{"C-Moon", "Chris", "A tilted gravity field turns the landscape inside out."},
		{"D4C", "Andy", "Stitched seams open passages between parallel worlds."},
		{"Chariot Requiem", "Zack", "Dark silhouette with broad brim hat, cloak and pointed boots."},
	}, count=3, base=320, unlock=4200000, roll=90000},
	{"Transcendent", "77F7EF", {
		{"Gold Experience Requiem", "Anna", "Gold organic armor, arrow-shaped crest, magenta details."},
		{"Wonder of U", "Dan", "An ominous shadow brings calamity to anyone in pursuit."},
		{"Made in Heaven", "Ava", "Centaur-like white horse lower body, human upper torso, clock detail."},
		{"Tusk ACT 4", "Rose", "Golden horseshoes trace the path of an infinite spin."},
	}, count=4, base=800, unlock=18000000, roll=400000},
}

local seen, count = {}, 0
Atlas.maxGroup = 0
for i, group in Atlas.parts do
	local prev = Atlas.parts[i-1]
	assert(#group[3] == group.count and group.roll > 0 and group.base > 0)
	assert(group.unlock % 1 == 0 and group.roll % 1 == 0)
	assert(if prev then group.unlock > prev.unlock and group.base > prev.base and group.roll > prev.roll else group.unlock == 0)
	Atlas.maxGroup = math.max(Atlas.maxGroup, #group[3])
	for _, stand in group[3] do
		assert(not seen[stand[1]], "Duplicate Stand: "..stand[1])
		seen[stand[1]] = true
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