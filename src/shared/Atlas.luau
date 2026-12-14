-- The seven arrow families share one payout. A variant changes the whole pair.
local Atlas = {}
Atlas.base = 5
Atlas.period = 10
Atlas.price = 50
Atlas.starter = 500
Atlas.previewInStudio = true
Atlas.polishPercent = 30
Atlas.polishTime = 1.6
Atlas.crateHeightLimit = 2048 -- Maximum Size.Y of each continuous wall.
Atlas.slotPrices = {50,100,150,200,300,400,500,650,800,1000}
Atlas.odds = {30,25,18,13,9,5}
-- Name, swatch, income factor, unboosted weight (out of 1000).
Atlas.forms = {
	{"Normal","CCD1E4",1,550},
	{"Hamon","FFE14B",1.25,150},
	{"Ripple","6AF4C5",1.5,100},
	{"Stardust","57BEFF",2,70},
	{"Diamond","5A88FF",2.5,45},
	{"Golden Wind","FFA53B",3,32},
	{"Stone Ocean","1ED1CE",4,22},
	{"Spin","91EF36",5,15},
	{"Crimson","FF4569",7,9},
	{"Requiem","C16BFF",10,5},
	{"Heaven","FFEDAA",15,2},
}
-- Family, color, Stand / partner pairs. The model key is stable across filters.
Atlas.parts = {
	{"Astral Court","49D9FF",{
		{"Midnight Radio","Aya Volt"},{"Glass Comet","Rui Lux"},{"Cosmic Velvet","Jin Arco"},
		{"Deep Signal","Nell Vox"},{"Blue Meridian","Téo Ora"},{"Polaris Beat","Eve Sol"},
	}},
	{"Neon Borough","FF70B7",{
		{"Sugar Rush","Yuna Kei"},{"Arcade Ghost","Kai Fuse"},{"Pink Static","Zia Mori"},
		{"City Echo","Emi Cruz"},{"Flash Fiction","Toni Vale"},{"After Hours","Jun Cass"},
	}},
	{"Gilded Opera","FFBF43",{
		{"Brass Halo","Elio Forte"},{"Gold Dust","Gia Riva"},{"Lemon Drop","Luca Mare"},
		{"High Society","Lina Doro"},{"Wild Honey","Nico Tre"},{"Final Chord","Ciro Bell"},
	}},
	{"Tidal Prison","49E4C1",{
		{"Lost Lagoon","Kira Rae"},{"Sea Glass","Mina Tide"},{"Paper Boat","Noa Gill"},
		{"Riptide","Bea Cove"},{"Silent Harbor","Arlo Reef"},{"Black Current","Ola Jet"},
	}},
	{"Gyro Circuit","A1E961",{
		{"Spin Doctor","Jade Park"},{"Lime Light","Leo Mars"},{"Relay Racer","Tess Pace"},
		{"Dust Devil","Bo Flint"},{"Turbo Bloom","Mira Ray"},{"Velocity King","Zed North"},
	}},
	{"Violet Orchard","B589FF",{
		{"Night Blossom","Ren Lune"},{"Fig Parade","Yuri Bloom"},{"Plum Storm","Sora Vine"},
		{"Sour Cherry","Io Hale"},{"Garden State","Dev Sage"},{"Eden Machine","Lou Nova"},
	}},
	{"Crimson Isles","FF546A",{
		{"Cherry Bomb","Ana Vela"},{"Fire Coral","Ivo Shore"},{"Magma Funk","Sam Alba"},
		{"Lava Lamp","Kim Red"},{"Red Horizon","Kit Peak"},{"Sun Eclipse","Ro Dawn"},
	}},
}

function Atlas.key(family, id)
	return string.format("Pair%02d", (family-1)*6 + id)
end

function Atlas.token(family, id, form)
	return Atlas.key(family,id) .. "_" .. form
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

function Atlas.formWeights(level, boost)
	local weights = {}
	for i, form in Atlas.forms do
		weights[i] = form[4] * (if i == 1 then 1 else (1 + (level-1)*0.1) * boost)
	end
	return weights
end

return Atlas
