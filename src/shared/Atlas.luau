local Mutation = require(script.Parent:WaitForChild("Mutations"))
local Atlas = {}
Atlas.income = {5, 8, 13, 22, 40, 80}
Atlas.period = 10
Atlas.price = 50
Atlas.starter = 500
Atlas.previewInStudio = true -- Studio only grants the Normal roster for preview.
Atlas.polishPercent = 30
Atlas.polishTime = 1.6
Atlas.crateHeightLimit = 2048 -- Maximum Size.Y of each continuous wall.
Atlas.slotPrices = {50,100,150,200,300,400,500,650,800,1000}
Atlas.forms = Mutation.forms
Atlas.formWeights = Mutation.weights
Atlas.parts = {
	{"Common", "48D6EC", {
		{"Hermit Purple", "Henry", "Divination • Thorny vines channel energy and reveal distant scenes."},
		{"Echoes ACT 1", "Ian", "Small green larval creature with a long segmented tail."},
		{"Harvest", "Mary", "Colony of tiny yellow beetle-like collectors."},
		{"Bad Company", "Kyle", "Miniature military-style colony; infantry and tracked vehicle props."},
		{"Moody Blues", "Miles", "Sleek purple replay humanoid with forehead timer."},
		{"Tusk ACT 1", "Paul", "Tiny pink floating creature with elongated ears and star motifs."},
		{"King Nothing", "Dean", "Puzzle-piece scent-tracking humanoid with pointed head."},
	}},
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
	}},
	{"Rare", "478DFF", {
		{"Hierophant Green", "Sam", "Long-range control • Emerald threads restrain targets and scatter gems."},
		{"Magician's Red", "Leo", "Flame manipulation • A blazing mantle feeds sweeping firestorms."},
		{"Silver Chariot", "Finn", "Speed • Silver trails follow a flurry of precise thrusts."},
		{"Echoes ACT 3", "Jim", "Resonance • Green sound waves pin targets with heavy echoes."},
		{"Stone Free", "Alice", "Unspools into cyan threads to bind and sense movement."},
		{"Death Thirteen", "Louis", "Floating hooded jester skull and scythe."},
		{"Hanged Man", "Clark", "Bandaged humanoid, reflective metallic details and blade forearm."},
		{"Sheer Heart Attack", "Seth", "Tracked miniature tank with skull-cat face."},
		{"White Album", "Mike", "Wearable pale ice armor with rounded helmet, vents, and skates."},
		{"Diver Down", "Nate", "Green muscular humanoid with a diver helmet and D motif."},
		{"Under World", "Tim", "Angular tan humanoid with excavation-inspired markings."},
		{"Scary Monsters", "Kate", "Raptor transformation proxy with long tail and clawed limbs."},
	}},
	{"Epic", "D682FF", {
		{"The Hand", "Owen", "Space erasure • Blue arcs close the gap with a single sweep."},
		{"Heaven's Door", "Eli", "Information control • Floating pages reveal and rewrite memories."},
		{"Red Hot Chili Pepper", "Noah", "Conduction • Yellow arcs flow through power lines at high speed."},
		{"Gold Experience", "Oliver", "Life creation • Golden sparks turn objects into living creatures."},
		{"Sticky Fingers", "Lucas", "Zippers • Blue seams open passages through solid surfaces."},
		{"Purple Haze", "Luke", "Virus • A violet haze spreads from shattered capsules."},
		{"Metallica", "Jake", "Colony of tiny iron creatures with hollow mouths."},
		{"Green Green Grass of Home", "Logan", "Small green creature with leaf-like head protrusions."},
		{"Tusk ACT 3", "May", "Elongated mechanical pink creature with articulated arms."},
		{"Ball Breaker", "Harry", "Small green sphere-like spinning spirit with segmented shell."},
	}},
	{"Legendary", "FFBF39", {
		{"Star Platinum", "Steve", "Close-range power • Rapid, precise barrages in a violet impact aura."},
		{"The World", "Max", "Time stop • Golden light flickers as time stands still."},
		{"Crazy Diamond", "Ben", "Restoration • Pink shards reassemble broken objects on contact."},
		{"Killer Queen", "Alex", "Detonation • Violet sparks mark objects that erupt on command."},
		{"King Crimson", "Jack", "Time erasure • A second face sees ahead through crimson afterimages."},
		{"Weather Report", "Ryan", "Clouds gather to shape storms and atmospheric pressure."},
		{"Whitesnake", "Matt", "Floating discs carry stolen memories and powers."},
		{"Soft & Wet", "Jay", "Translucent bubbles carry properties away from their source."},
		{"Cream", "Emma", "Dark hulking humanoid with skull-like mask and void mouth."},
	}},
	{"Ultra", "FF407C", {
		{"C-Moon", "Chris", "A tilted gravity field turns the landscape inside out."},
		{"Tusk ACT 4", "Rose", "Golden horseshoes trace the path of an infinite spin."},
		{"D4C", "Andy", "Stitched seams open passages between parallel worlds."},
		{"Wonder of U", "Dan", "An ominous shadow brings calamity to anyone in pursuit."},
		{"Gold Experience Requiem", "Anna", "Gold organic armor, arrow-shaped crest, magenta details."},
		{"Chariot Requiem", "Zack", "Dark silhouette with broad brim hat, cloak and pointed boots."},
		{"Made in Heaven", "Ava", "Centaur-like white horse lower body, human upper torso, clock detail."},
	}},
}

function Atlas.key(family, id)
	return Atlas.parts[family][3][id][1]
end

function Atlas.token(family, id, form)
	return string.format("S%d_%d_%d",family,id,form)
end

function Atlas.allowed(family, id, form)
	local only = Atlas.forms[form].only
	return not only or only == Atlas.key(family,id)
end

function Atlas.rate(family, form, claims)
	return Atlas.income[family] * Atlas.forms[form][3] * (1 + .02*(claims or 0))
end

-- Luck adjusts the Stand tier only. Independent mutation odds never drift.
function Atlas.tierWeights(level, boost)
	local luck = (1 + .1*(level-1)) * boost
	return {45, 28, 16*luck, 8*luck, 2.7*luck, .3*luck}
end

function Atlas.canEvolve(book, family, id, index)
	local form = Atlas.forms[index]
	if not form.cost or not Atlas.allowed(family,id,index) then return false end
	local function found(j) return book:GetAttribute(Atlas.token(family,id,j)) == true end
	if found(index) then return false end
	if form.recipe then return found(form.recipe[1]) and found(form.recipe[2]) end
	local n = 0
	for j=2,#Atlas.formWeights do
		if found(j) then n+=1 end
	end
	return n>=3
end

function Atlas.slotCost(i)
	return Atlas.slotPrices[i]
end

function Atlas.roll(weights, rng)
	local sum = 0
	for _, w in weights do sum += w end
	local draw = rng:NextNumber() * sum
	for i, w in weights do
		draw -= w
		if draw <= 0 then return i end
	end
	return #weights
end

return Atlas
