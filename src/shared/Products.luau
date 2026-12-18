-- Robux items. Every purchase goes preview dialog -> MarketplaceService prompt; there
-- are no touch-to-buy pads. An id of 0 means the product has not been created on
-- the Creator Dashboard yet: the preview still opens, but BUY explains that.
-- Fill in the ids after publishing (Creator Dashboard > Monetization).
local Products = {}

Products.Passes = {
	{ key = "DoubleCash", name = "2x Cash", match = "2x Cash", robux = 129, id = 0,
		desc = "Every crate you sell to Zia pays double, forever." },
	{ key = "DoubleLuck", name = "2x Luck", match = "2x Luck", robux = 199, id = 0,
		desc = "+1.00x Mutation Luck on every Arrow you roll, forever." },
	{ key = "VIP", name = "VIP", match = "VIP", robux = 299, id = 0,
		desc = "+10% crate cash and a VIP tag. Permanent." },
	{ key = "SkipTimers", name = "Skip Timers", match = "Skip Timers", robux = 49, id = 0,
		desc = "The Skip pad on your plot is free to use." },
}

Products.Dev = {
	{ key = "DoubleOffline", name = "Double Offline Cash", robux = 49, id = 0,
		desc = "Doubles the cash your Stands earned while you were away. Only while a welcome-back payout is waiting." },
	{ key = "ServerLuck", name = "Server Luck x2", robux = 199, id = 0,
		desc = "Everyone in this server rolls with +1.00x Luck for 15 minutes." },
	{ key = "ForceZaWarudo", name = "ZA WARUDO Now", robux = 149, id = 0,
		desc = "Stops time for the whole server right away: 90 seconds of 2x crate cash." },
	{ key = "CorpsePack", name = "5 Saint's Corpse Parts", robux = 99, id = 0,
		desc = "Five Grade rerolls for the Stand Lab." },
	{ key = "RokakakaPack", name = "5 Rokakaka Fruits", robux = 99, id = 0,
		desc = "Five Trait rerolls for the Stand Lab." },
	{ key = "WheelPack", name = "3 Arrow Wheel Tokens", robux = 129, id = 0,
		desc = "Three Arrow Wheel spins, each from the tier above your unlock." },
}

Products.SERVER_LUCK_SECS = 15 * 60
Products.SERVER_LUCK_BONUS = 1

Products.ByKey = {}
for _, list in { Products.Passes, Products.Dev } do
	for _, p in list do
		p.kind = if list == Products.Passes then "Pass" else "Dev"
		Products.ByKey[p.key] = p
	end
end

function Products.byName(text: string)
	for _, p in Products.Passes do
		if string.find(string.lower(text), string.lower(p.match), 1, true) then return p end
	end
	return nil
end

return Products
