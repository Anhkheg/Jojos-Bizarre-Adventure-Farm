-- Each row defines a mutation tier, its probability in percent, payout, and size.
local Mutation = {}
Mutation.tiers = {
	{"Normal", 65, 1, 1},
	{"Uncommon", 20, 1.5, 8},
	{"Rare", 10, 2.5, 8},
	{"Epic", 4, 4, 8},
	{"Legendary", 0.8, 7, 6},
	{"Mythical", 0.18, 12, 5},
	{"Divine", 0.019, 22, 3},
	{"Transcendent", 0.001, 50, 2},
}

local universal = {
	{"Normal", "CCD1E4", "base", "Original palette and signature aura."},
	{"Electric", "289CFF", "bolt", "Blue lightning jumps between armor plates."},
	{"Flaming", "FF7428", "fire", "Orange flames scatter rising embers."},
	{"Frozen", "8AECFF", "ice", "Frosted armor sheds a veil of icy mist."},
	{"Toxic", "78EB31", "fog", "Green fumes and radioactive motes."},
	{"Shadow", "564172", "dark", "Black smoke curls around a darkened body."},
	{"Metallic", "B8C3D7", "metal", "Polished, reflective silver steel."},
	{"Crimson", "EF2647", "fire", "Blood-red armor pulses with scarlet energy."},
	{"Spectral", "7AEFDB", "ghost", "A translucent spirit surrounded by pale wisps."},
	{"Thunderstorm", "9254FF", "storm", "Purple arcs flash under small storm clouds."},
	{"Infernal", "FF461B", "lava", "Obsidian plates split along molten seams."},
	{"Glacial", "A3EBFF", "ice", "Crystal armor caught in a flurry of snow."},
	{"Venomous", "48FF42", "drip", "Neon venom drips from black armor."},
	{"Golden", "FFC321", "gold", "Polished gold with a sparkling wake."},
	{"Corrupted", "CC43FF", "glitch", "Glitching fragments of black and violet energy."},
	{"Phantom", "928FFF", "ghost", "Spectral afterimages trail a translucent figure."},
	{"Crystallized", "E5A2FF", "crystal", "Violet crystals grow from armor."},
	{"Blood Moon", "F32644", "moon", "A crimson moon circles the Stand."},
	{"Cybernetic", "00EFFF", "circuit", "Neon circuitry crosses mechanical limbs."},
	{"Abyssal", "304AFF", "dark", "Deep blue energy leaks from a pitch-black shell."},
	{"Solar", "FFCD43", "fire", "Yellow-white plasma erupts in flares."},
	{"Lunar", "CCD9FF", "crescent", "Silver armor and orbiting crescent moons."},
	{"Cursed", "9B34FF", "chain", "Dark sigils, chains and violet fire."},
	{"Prismatic", "FF80E0", "rainbow", "Ever-changing rainbow light."},
	{"Runic", "5AFFC3", "rune", "Glowing glyphs cover the body."},
	{"Celestial", "72AFFF", "stars", "Star charts glitter across cosmic armor."},
	{"Demonic", "ED153C", "demon", "Horns and dark wings framed in red fire."},
	{"Angelic", "FFE290", "angel", "White-gold wings rise beneath a halo."},
	{"Eclipse", "FFA727", "eclipse", "A black sun encircled by gold."},
	{"Nebula", "DB65FF", "galaxy", "A moving veil of galactic dust."},
	{"Dragonborn", "F76023", "dragon", "Horns, layered scales and elemental fire."},
	{"Void", "7029CE", "hole", "Miniature black holes draw light inward."},
	{"Chronos", "FFD659", "clock", "Floating clocks twist time in a golden haze."},
	{"Reality Breaker", "44FFFF", "glitch", "Glass shards drift through spatial tears."},
	{"Calamity", "AD163D", "storm", "Ominous clouds and red fractures warp the air."},
	{"Ascended", "FFFAC0", "plates", "Radiant plates hover around the body."},
	{"Omniversal", "44E9FF", "portals", "Galaxies spin within dimensional gates."},
	{"Fallen God", "DEDAFF", "fallen", "Black wings and white fire beneath a broken halo."},
	{"Genesis", "6CFFC4", "planets", "New planets orbit a cloud of cosmic dust."},
	{"Singularity", "935CFF", "singular", "Light curves toward a collapsing black hole."},
	{"Beyond Heaven", "FFF2A5", "heaven", "Divine symbols orbit white-gold cosmic armor."},
}

local exclusive = {
	{"Star Platinum", "Stellar Overdrive", "B378FF", "stars"},
	{"The World", "Heavenbreaker", "FFCC48", "heaven"},
	{"King Crimson", "Emperor of Time", "FF4269", "clock"},
	{"Killer Queen", "Nuclear Catastrophe", "F36AD3", "fire"},
	{"Crazy Diamond", "Fractured Divinity", "FFA3DE", "glitch"},
	{"Gold Experience Requiem", "Infinite Genesis", "FFE975", "planets"},
	{"Made in Heaven", "Universal Reset", "BEFFFF", "galaxy"},
	{"C-Moon", "Gravity Collapse", "BCFF55", "hole"},
	{"Tusk ACT 4", "Infinite Spiral", "FF97C7", "galaxy"},
	{"D4C", "Multiversal Paradox", "75E4FF", "portals"},
	{"Wonder of U", "Absolute Calamity", "F03752", "storm"},
	{"Soft & Wet", "Beyond Reality", "91ECFF", "portals"},
	{"Silver Chariot", "Black Knight", "809DEF", "dark"},
	{"Magician's Red", "Eternal Phoenix", "FF6E25", "angel"},
	{"Hierophant Green", "Emerald Sovereign", "2DFF83", "rune"},
	{"Stone Free", "String Theory", "2AC5FF", "circuit"},
	{"Purple Haze", "Biohazard", "B83EFF", "drip"},
	{"Weather Report", "Apocalypse Storm", "B2CCFF", "storm"},
	{"The Hand", "Total Erasure", "3887FF", "hole"},
	{"Whitesnake", "Soul Collector", "D1AFFE", "ghost"},
}

local recipes = {
	{"Electric", "Shadow", "Dark Lightning"},
	{"Flaming", "Frozen", "Frostfire"},
	{"Golden", "Solar", "Golden Sun"},
	{"Shadow", "Angelic", "Fallen Angel"},
	{"Infernal", "Demonic", "Hellborn"},
	{"Celestial", "Void", "Dark Cosmos"},
	{"Lunar", "Solar", "Total Eclipse"},
	{"Chronos", "Reality Breaker", "Space-Time Fracture"},
	{"Corrupted", "Cybernetic", "System Failure"},
	{"Genesis", "Singularity", "Primordial Chaos"},
}

-- Keep the positional fields consumed by the existing conveyor, inventory and pads.
local forms, byName, weights = {}, {}, {}
local function add(name, color, factor, tier, effect, description)
	local form = {name, color, factor, tier=tier, effect=effect, description=description}
	table.insert(forms, form)
	byName[name] = #forms
	return form
end

for _, tier in Mutation.tiers do
	for _ = 1, tier[4] do
		local row = universal[#forms+1]
		local f = add(row[1], row[2], tier[3], tier[1], row[3], row[4])
		f.chance = tier[2]/tier[4]
		table.insert(weights, f.chance)
	end
end
assert(#forms == #universal)
for _, row in exclusive do
	local f = add(row[2], row[3], 16, "Exclusive", row[4], "Discover 3 different non-Normal rolls on "..row[1]..".")
	f.only = row[1]
	f.cost = 25000
end
for _, row in recipes do
	local a, b = byName[row[1]], byName[row[2]]
	local factor = forms[a][3] + forms[b][3] + 2
	local f = add(row[3], forms[a][2], factor, "Fusion", forms[a].effect, row[1].." + "..row[2].." on the same Stand.")
	f.recipe = {a,b}
	f.cost = 10000 * math.ceil(factor/5)
end
Mutation.forms = forms
Mutation.weights = weights
return Mutation
