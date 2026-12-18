-- Speedwagon's guided chapter: each Rule teaches one part of the core loop.
-- Step kinds:
--   event = counted from the moment the Rule starts (Roll, Awaken, Collect, Polish,
--           Sell, SellCash, Upgrade, Gift, EquipBest)
--   stat  = read from the farm's current state (Slots, Stands, Tier), so a step
--           the player already satisfies completes at once.
-- target tells the client guide where to point its beam:
--   a station part name, "Slot" (pads), or "UI:<Panel>" for a HUD button.
local Quests = {}

Quests.NARRATOR = "Robert E.O. Speedwagon"
Quests.CHAPTER = "Chapter 1: Your Stand Farm"
Quests.FINALE = "Speedwagon Foundation auto-places your Arrows on an empty slot"

Quests.Rules = {
	{
		title = "An Arrow Pierces",
		line = "I am Speedwagon! Every Stand User starts with one slot and one Arrow. Buy a slot, roll an Arrow, then awaken it!",
		reward = 150,
		steps = {
			{ text = "Buy Slot 1 on your plot", stat = "Slots", goal = 1, target = "Slot" },
			{ text = "Roll an Arrow at the conveyor", event = "Roll", goal = 1, target = "Offer" },
			{ text = "Awaken a Stand on a slot", event = "Awaken", goal = 1, target = "Slot" },
		},
	},
	{
		title = "Gems Become Cash",
		line = "Your Stand drops gems into the crate every 10 seconds. Gems are only cash once Zia Mori buys them!",
		reward = 250,
		steps = {
			{ text = "Pick up your gem crate", event = "Collect", goal = 1, target = "Bank" },
			{ text = "Hamon-polish it for +30%", event = "Polish", goal = 1, target = "Enhance" },
			{ text = "Sell it to Zia Mori", event = "Sell", goal = 1, target = "Sell" },
		},
	},
	{
		title = "A Growing Farm",
		line = "One Stand is a start, but a true farm needs many! More slots and more Stands mean more gems.",
		reward = 500,
		steps = {
			{ text = "Own 3 slots", stat = "Slots", goal = 3, target = "Slot" },
			{ text = "Own 3 Stands", stat = "Stands", goal = 3, target = "Offer" },
			{ text = "Buy any upgrade", event = "Upgrade", goal = 1, target = "UI:Upgrades" },
		},
	},
	{
		title = "The Next Arc",
		line = "Stronger Stands wait in the next tier. Earn enough and the Foundation will place your Arrows for you!",
		reward = 1000,
		steps = {
			{ text = "Claim a playtime gift", event = "Gift", goal = 1, target = "UI:Rewards" },
			{ text = "Sell $1,000 of crates", event = "SellCash", goal = 1000, target = "Sell" },
			{ text = "Unlock the next tier", stat = "Tier", goal = 2, target = "Upgrade" },
		},
	},
}

Quests.MAX_STEPS = 3

function Quests.count(): number
	return #Quests.Rules
end

return Quests
